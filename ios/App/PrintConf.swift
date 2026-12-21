import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import UIKit
import PhotosUI
import VisionKit
import ImageIO

#if !PRINT_SHARE
@main
struct PrintConfApp: App {
    var body: some Scene { WindowGroup { PrintDesk() } }
}

#endif

struct PrintDesk: View {
    var sharedFile: Data? = nil
    var sharedName = ""
    var finish: (() -> Void)? = nil
    @AppStorage("host") private var host = ""
    @AppStorage("port") private var port = "631"
    @AppStorage("queue") private var path = "/ipp/print"
    @AppStorage("protocol") private var transport = PrinterProtocol.ipps
    @AppStorage("authentication") private var auth = Authentication.challenge
    @AppStorage("format") private var format = PrintFormat.octet
    @State private var username = ""
    @State private var password = ""
    @State private var pin = ""
    @State private var allowPlain = false
    @State private var dpi = 300
    @State private var sheet = Sheet()
    @State private var scanning = false
    @State private var retry: PrintRecord?
    @State private var sides = "Default"
    @State private var colour = "Default"
    @AppStorage("preferredProfile") private var preferred = ""
    @State private var restored = false
    @State private var trackedRecord: UUID?
    @State private var trackedQueue: PrinterQueueIdentity?
    @State private var lastOutcomeUnknown = false
    @Environment(\.scenePhase) private var phase
    @State private var economy = false
    @State private var picking = false
    @State private var document: Data?
    @State private var filename = ""
    @State private var pdfPages: Int? = nil

    @State private var job: Int?
    @State private var busy = false
    @State private var confirm = false
    @State private var testPagePrepared = false
    @State private var detail = ""
    @State private var status = "Ready to configure"
    @State private var failed = false
    @AppStorage("appearanceMode") private var appearanceMode = "System"
    @AppStorage("largerPrintText") private var largerPrintText = false
    @State private var tab = 0
    @State private var reveal = false
    @State private var copies = 1
    @State private var selectedPages: Set<Int> = [1]
    @State private var previewPage = 1
    @State private var preview = false
    @State private var photo: PhotosPickerItem?
    @State private var driver = "Choose driver"
    @State private var suggestedDriver: String?
    @State private var wire = "IPP / IPPS"
    @State private var profileName = ""
    @State private var profiles: [SavedPrinter] = LocalStore.read("profiles", fallback: [])
    @State private var history: [PrintRecord] = LocalStore.read("history", fallback: [])
    #if !PRINT_SHARE
    private enum Tool: Hashable { case scan }
    @State private var activeTool: Tool?
    #endif
    @StateObject private var discovery = PrinterDiscovery()
    @State private var queueLookupMessage = ""
    @State private var queueResults: [String] = []
    @State private var showDiscovery = false
    @State private var credentialEndpoint = ""
    @State private var remembered = false
    @State private var showEditor = false
    @State private var editingProfileID: UUID?
    @State private var deletingProfile: SavedPrinter?
    @State private var showDiagnostics = false


    var body: some View {
        VStack(spacing:0) {
            if let finish {
                HStack {
                    Text("Share uses its own saved printers.").font(.caption)
                    Spacer()
                    Button("Done",action:finish).disabled(busy)
                }.padding(.horizontal)
            }
            tabs.tint(PastelTheme.accent)
        }
    }
    private var tabs: some View {
        TabView(selection: $tab) {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing:14) {
                        Image(systemName:"printer.fill").font(.title).foregroundStyle(PastelTheme.accent)
                        VStack(alignment:.leading,spacing:5) {
                            Text(profileName.isEmpty ? (host.isEmpty ? "No printer configured" : host) : profileName).font(.headline)
                            Text(status).font(.subheadline).foregroundStyle(failed ? Color.red : Color.secondary)
                        }
                        Spacer()
                        if busy { ProgressView() }
                    }

                    if job != nil && trackedQueue == self.config().queueIdentity {
                        Button("Refresh job status") { send(.getJobAttributes) }.disabled(busy)
                    }
                    if lastOutcomeUnknown || history.first?.status.hasPrefix("Unknown outcome") == true {
                        Text("Check your printer and its queue before sending another job. No automatic retry was attempted.").font(.caption)
                        Button("Printer queue and controls") { tab = 1 }.disabled(busy)
                    }
                }
                Section {
                    Button(host.isEmpty ? "Add Printer" : "My Printers") { tab = 1 }
                    Button { picking = true } label: {
                        Label("Print Documents", systemImage: "doc.fill")
                    }.listRowBackground(PastelTheme.blue)
                    #if !PRINT_SHARE
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label("Print Photos", systemImage: "photo")
                    }.listRowBackground(PastelTheme.peach)
                    Button { activeTool = .scan } label: {
                        Label("Scan", systemImage: "doc.viewfinder")
                    }.listRowBackground(PastelTheme.mint)
                    if VNDocumentCameraViewController.isSupported {
                        Button { scanning = true } label: { Label("Scan with camera",systemImage:"camera") }
                    }
                    #endif
                }.disabled(busy)
                Section {
                    if document != nil {
                        Text(filename).font(.headline)
                        Text(pdfPages.map { $0 == 1 ? "1 page" : "\($0) pages" } ?? "1 image")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if pdfPages != nil {
                            Toggle("Enlarge PDF content", isOn: $sheet.enlarge)
                            Text("Fits visible content to paper by removing excess blank margins. Turn off to preserve the original PDF layout.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Button("Preview") { preview = true }
                        if let count = pdfPages, count > 1 {
                            DisclosureGroup("Pages: \(selectedPages.count) of \(count)") {
                                Button("Select all") { selectedPages = Set(1...count) }
                                ForEach(1...count, id: \.self) { n in
                                    Toggle("Page \(n)", isOn: Binding(get: { selectedPages.contains(n) }, set: { on in
                                        if on { selectedPages.insert(n) } else { selectedPages.remove(n) }
                                    }))
                                }
                            }
                        }
                        Button("Use test page instead") { prepareTestPage() }
                    }
                    if document != nil { layoutControls }
                }.disabled(busy)
                if document != nil || testPagePrepared {
                Section {
                    Button {
                        if document != nil && (pdfPages ?? 1) == 1 && copies == 1 &&
                            wire == "IPP / IPPS" && transport != .ipp &&
                            !lastOutcomeUnknown && history.first?.status.hasPrefix("Unknown outcome") != true &&
                            history.first?.status.contains("outcome unknown") != true {
                            send(.printJob)
                        } else {
                            confirm = true
                        }
                    } label: {
                        Label(document == nil ? "Print test page" : "Print",systemImage:"printer")
                            .frame(maxWidth:.infinity).padding(.vertical,5)
                    }.buttonStyle(.borderedProminent).disabled(busy || selectedPages.isEmpty || host.isEmpty)
                } footer: { Text("Rendered on this device. Direct PDF preserves colour. Raster drivers print in black and white.") }
                }
            }
            .scrollContentBackground(.hidden).background(PastelTheme.background)
            #if !PRINT_SHARE
            .navigationDestination(item: $activeTool) { tool in
                switch tool {
                case .scan: ScanLibraryView()

                }
            }
            #endif
            .navigationTitle("WiFi Printer").navigationBarTitleDisplayMode(.inline).tint(PastelTheme.accent)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: photo) { _, item in
                Task {
                    do {
                        guard let data = try await item?.loadTransferable(type: Data.self), data.count <= 32*1024*1024 else { throw PrintError.message("Choose a photo up to 32 MB.") }
                        try accept(data, name:"Photo")
                    } catch { showError(error) }
                }
            }
            .sheet(isPresented: $preview) {
                NavigationStack {
                    VStack {
                        if let document {
                            RasterPreview(data: document, page: previewPage, sheet: sheet)
                            Stepper("Page \(previewPage) of \(pdfPages ?? 1)", value: $previewPage, in: 1...(pdfPages ?? 1)).padding()
                        }
                    }.navigationTitle("Print preview").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { preview = false } } }
                }
            }
            .fileImporter(isPresented:$picking,allowedContentTypes:[.pdf,.image]) { result in
                if case .success(let url) = result { open(url) }
                retry = nil
            }
            #if !PRINT_SHARE
            .fullScreenCover(isPresented:$scanning) {
                DocumentScanner { result in
                    scanning = false
                    do {
                        if let result { try accept(result.get(),name:"Camera scan.pdf") }
                    } catch { showError(error) }
                }.ignoresSafeArea()
            }
            #endif
            .sheet(isPresented: $confirm) {
                PrintConfirmationSheet(printer: profileName.isEmpty ? host : profileName,
                    document: document == nil ? "Test page" : filename, paper: sheet.paper.title,
                    copies: document == nil ? 1 : copies, pages: document == nil ? 1 : selectedPages.count * copies,
                    unencrypted: wire != "IPP / IPPS" || transport == .ipp,
                    driver: driver,
                    uncertainPreviousJob: lastOutcomeUnknown || history.first?.status.contains("outcome unknown") == true || history.first?.status.hasPrefix("Unknown outcome") == true,
                    submit: { confirm = false; send(.printJob) }, cancel: { confirm = false })
            }
        }.tabItem { Label("Home", systemImage: "house") }.tag(0)
        NavigationStack {
            Form {
                Section("Saved printers") {
                    if profiles.isEmpty { Text("No saved printers. Add or discover one below.").font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(profiles) { p in
                        HStack {
                            Button {
                                load(p); editingProfileID = nil; showEditor = false
                            } label: {
                                HStack {
                                    Image(systemName: preferred == p.id.uuidString ? "checkmark.circle.fill" : "printer")
                                    VStack(alignment: .leading) {
                                        Text(p.name).font(.headline)
                                        Text(p.host + ":" + p.port).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }.buttonStyle(.borderless)
                            Spacer()
                            Menu {
                                Button("Edit") { load(p); editingProfileID = p.id; showEditor = true }
                                Button("Select as default") { load(p); editingProfileID = nil; showEditor = false }
                                Button("Remove", role: .destructive) { deletingProfile = p }
                            } label: { Image(systemName: "ellipsis.circle").accessibilityLabel("Manage " + p.name) }
                        }
                    }
                    Button { resetPrinter(); editingProfileID = nil; showEditor = true } label: { Label("Add printer", systemImage: "plus.circle") }
                    Button { discovery.start(); showDiscovery = true } label: { Label("Discover printers", systemImage: "wifi") }
                }.disabled(busy)
                if showEditor {
                    Section(editingProfileID == nil ? "Add printer" : "Edit printer") {
                        TextField("Printer name", text: $profileName)
                        connection
                        Toggle("Remember password on this device", isOn: $remembered)
                        Button("Find shared CUPS queues") { findQueues() }.disabled(host.isEmpty || busy || wire != "IPP / IPPS")
                        if !queueLookupMessage.isEmpty { Text(queueLookupMessage).font(.footnote) }
                        ForEach(queueResults, id: \.self) { value in Button(value) { path = value; credentialEndpoint = endpoint; queueResults = [] } }
                        Button("Save printer profile") { saveProfile() }
                        Button("Close editor") { showEditor = false; editingProfileID = nil }
                    }.disabled(busy)
                }
                if !host.isEmpty {
                    Section("Selected printer") {
                        Text(profileName.isEmpty ? host : profileName).font(.headline)
                        if wire != "IPP / IPPS" || transport == .ipp {
                            Text(allowPlain ? "Unencrypted connection approved for this session" : "Legacy connection: approval required").font(.caption)
                            Toggle("Allow unencrypted connection", isOn: $allowPlain)
                        }
                        #if !PRINT_SHARE
                        if wire == "IPP / IPPS" && (credentialEndpoint.isEmpty || credentialEndpoint == endpoint) {
                            NavigationLink("Live print queue") { LivePrinterQueue(config: config()).id(config().queueIdentity) }
                        }
                        #endif
                        DisclosureGroup("Advanced diagnostics", isExpanded: $showDiagnostics) {
                            Button("Check connection") { send(.getPrinterAttributes) }
                            if wire == "IPP / IPPS" && transport == .ipp { Button("Probe encrypted IPPS") { probeIPPS() } }
                            if let suggestedDriver {
                                Button("Use suggested driver: \(suggestedDriver)") { driver = suggestedDriver }
                            }
                            Button("Validate print settings") { send(.validateJob) }.disabled(wire != "IPP / IPPS")
                            Button("Prepare test page") { prepareTestPage(); tab = 0 }
                            Text(status)
                            if !detail.isEmpty { Text(detail).font(.caption).textSelection(.enabled) }
                        }
                    }.disabled(busy)
                }
            }.scrollContentBackground(.hidden).background(PastelTheme.background).navigationTitle("Printers").navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Remove saved printer?", isPresented: Binding(get: { deletingProfile != nil }, set: { if !$0 { deletingProfile = nil } }), presenting: deletingProfile) { p in
                Button("Remove printer and password", role: .destructive) {
                    LocalStore.removePassword(p.id.uuidString)
                    profiles.removeAll { $0.id == p.id }; LocalStore.write(profiles, "profiles")
                    if preferred == p.id.uuidString { resetPrinter() }
                    showEditor = false; editingProfileID = nil
                }
            } message: { p in Text(p.name) }
            .sheet(isPresented: $showDiscovery, onDismiss: { discovery.stop() }) {
                NavigationStack {
                    List {
                        Text("Bonjour finds advertised printers. Some USB print servers only list queues on the router.").font(.caption)
                        Text(discovery.message).font(.footnote)
                        Button("Refresh discovery") { discovery.start() }
                        Button("Manual setup") { resetPrinter(); editingProfileID = nil; showEditor = true; showDiscovery = false }
                        if let router = discovery.router {
                            Section("Wi-Fi router") {
                                Text("Only on trusted Wi-Fi. This sends an unencrypted IPP query to "+router+":631 without credentials or documents.").font(.caption)
                                Button("Allow unencrypted queue lookup") { discovery.lookupApprovedRouter(router) }
                                    .disabled(discovery.lookingUp)
                                if !discovery.routerStatus.isEmpty { Text(discovery.routerStatus).font(.footnote) }
                            }
                        }
                        ForEach(nearbyPrinters) { result in
                            Button {
                                resetPrinter()
                                host = result.host; port = String(result.port); path = result.path; profileName = result.name
                                transport = result.secure ? .ipps : .ipp
                                wire = result.wire
                                auth = .none; password = ""; username = ""; pin = ""; allowPlain = false; remembered = false
                                driver = "Choose driver"; showDiscovery = false; editingProfileID = nil; showEditor = true
                                status = result.suggestedDriver.map { "Suggested language: " + $0 + ". Confirm compatibility before selecting." } ?? "Select a verified printer language."
                            } label: { VStack(alignment: .leading) { Text(result.name); Text("\(result.host):\(result.port) \(result.path)").font(.caption); Text(result.suggestedDriver.map { "Suggested: "+$0 } ?? "Select a compatible driver manually").font(.caption) } }
                        }
                    }.navigationTitle("Nearby printers").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showDiscovery = false } } }
                }
            }
        }.tabItem { Label("Printers", systemImage: "printer") }.tag(1)
        NavigationStack {
            List {
                ForEach(history) { record in
                    VStack(alignment: .leading) { Text(record.name).font(.headline); Text("\(record.pages) pages • \(record.status)").font(.subheadline); Text(record.date.formatted()).font(.caption)
                        if let printer = record.printer { Text(printer).font(.caption) }
                        Button(record.test == true ? "Prepare another test" : "Choose file to reprint") {
                            tab = 0
                            if record.test == true {
                                prepareTestPage()
                            } else { retry = record; picking = true }
                        }.buttonStyle(.borderless).disabled(busy)
                    }
                }.onDelete { offsets in if !busy { history.remove(atOffsets: offsets); LocalStore.write(history, "history") } }
                Button("Clear history", role: .destructive) { history = []; LocalStore.write(history, "history") }.disabled(busy)
                Section("About") {
                    let info = Bundle.main.infoDictionary
                    let version = info?["CFBundleShortVersionString"] as? String ?? ""
                    let number = info?["CFBundleVersion"] as? String ?? ""
                    Text("WiFi Printer \(version) (\(number))")
                }
            }.scrollContentBackground(.hidden).background(PastelTheme.background).navigationTitle("History").navigationBarTitleDisplayMode(.inline)
        }.tabItem { Label("History", systemImage: "clock") }.tag(2)
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $appearanceMode) {
                        ForEach(["System", "Light", "Dark"], id: \.self) { Text($0) }
                    }
                    Toggle("Larger text", isOn: $largerPrintText)
                }
                if !detail.isEmpty {
                    DisclosureGroup("Diagnostics") {
                        Text(detail).font(.system(.caption,design:.monospaced)).textSelection(.enabled)
                    }
                }
                Section("Privacy") {
                    Text("Documents are processed on this device. Encrypted IPPS is preferred; legacy connections require explicit approval.")
                }
                #if !PRINT_SHARE
                Section("Advanced") {
                    Button("System AirPrint fallback") { nativePrint() }.disabled(busy || document == nil || selectedPages.isEmpty)
                }
                #endif
                Section("About") {
                    Text("WiFi Printer · local printing and document tools")
                }
            }.scrollContentBackground(.hidden).background(PastelTheme.background).navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
        }.tabItem { Label("Settings", systemImage: "gearshape") }.tag(3)
        }.tint(PastelTheme.accent)
        .onAppear {
            guard !restored else { return }
            restored = true
            // A persisted in-flight submission surviving a restart is not safe to retry.
            var repairedHistory = false
            for i in history.indices where history[i].status == "Sending" {
                history[i].status = "Unknown outcome • app closed during delivery"; repairedHistory = true
            }
            if repairedHistory { LocalStore.write(history,"history") }
            lastOutcomeUnknown = history.first?.status.hasPrefix("Unknown outcome") == true || history.first?.status.contains("outcome unknown") == true
            if let sharedFile {
                do { try accept(sharedFile,name:sharedName) }
                catch { showError(error) }
            }
            if let p = profiles.first(where:{ $0.id.uuidString == preferred }) ?? profiles.first { load(p) }
            credentialEndpoint = endpoint
        }
        .onOpenURL { url in
            guard !busy, url.isFileURL else { return }
            #if !PRINT_SHARE
            activeTool = nil
            #endif
            tab = 0; preview = false; confirm = false; retry = nil; open(url)
        }
        .onChange(of: document != nil) { _, loaded in
            if loaded { testPagePrepared = false }
        }
        .onChange(of: phase) { _, state in if state != .active { reveal = false } }
        .onChange(of: endpoint) { _, new in
            job = nil; suggestedDriver = nil; queueResults = []; queueLookupMessage = ""; detail = ""; reveal = false
            if credentialEndpoint != new {
                password = ""; pin = ""; remembered = false; allowPlain = false; credentialEndpoint = new
            }
        }
        .onChange(of: config().queueIdentity) { _, current in
            if trackedQueue != current { job = nil; trackedRecord = nil; trackedQueue = nil }
        }
        .preferredColorScheme(appearanceMode == "System" ? nil : (appearanceMode == "Dark" ? .dark : .light))
        .dynamicTypeSize((largerPrintText ? DynamicTypeSize.xxLarge : DynamicTypeSize.xSmall)...)
        .onChange(of: tab) { _, destination in
            reveal = false
            #if !PRINT_SHARE
            if destination != 0 { activeTool = nil }
            #endif
        }
    }

    @ViewBuilder private var layoutControls: some View {
        Picker("Paper",selection:$sheet.paper) {
            ForEach(Paper.allCases,id: \.self) { Text($0.title).tag($0) }
        }
        if driver != "Direct PDF" {
            Picker("Resolution",selection:$dpi) {
                Text("300 dpi").tag(300)
                Text("600 dpi").tag(600)
            }
        }
        if document == nil { Text("Copies: 1 (test page)") }
        else { Stepper("Copies: \(copies)",value:$copies,in:1...10) }
        Stepper("Scale: \(sheet.percent)%",value:$sheet.percent,in:25...100,step:5)
        Toggle("Rotate content 90°",isOn:$sheet.rotate)
        if driver == "Brother raster" { Toggle("Save toner",isOn:$economy) }
        if driver == "Direct PDF" && wire == "IPP / IPPS" {
            Picker("Sides",selection:$sides) {
                ForEach(["Default","One side","Long edge","Short edge"],id: \.self) { Text($0) }
            }
            Picker("Colour",selection:$colour) {
                ForEach(["Default","Colour","Monochrome"],id: \.self) { Text($0) }
            }
            Text("Use Check connection to see what the printer supports. Some servers ignore options. For duplex copies with odd page counts, send one copy at a time.").font(.caption)
        }
    }
    private func open(_ url: URL) {
        do {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize,
                  size > 0, size <= 32*1024*1024 else { throw PrintError.message("Choose a file up to 32 MB.") }
            try accept(Data(contentsOf:url),name:url.lastPathComponent)
        } catch { showError(error) }
    }
    private func accept(_ data: Data, name: String) throws {
        guard !data.isEmpty, data.count <= 32*1024*1024 else { throw PrintError.message("Use a file up to 32 MB.") }
        let count = try Raster.pdfPageCount(data)
        if count == nil {
            guard let source = CGImageSourceCreateWithData(data as CFData,nil), CGImageSourceGetCount(source)>0 else {
                throw PrintError.message("Choose a valid PDF or photo.")
            }
        }
        document = data; filename = name; pdfPages = count; previewPage = 1
        selectedPages = Set(1...(count ?? 1)); copies = 1
        if let retry, retry.name == name, let selection = retry.selection, !selection.isEmpty,
           Set(selection).isSubset(of:selectedPages) {
            selectedPages = Set(selection); copies = retry.copies ?? 1
        }
        retry = nil; failed = false; detail = ""; status = "Ready for review"
    }
    private var nearbyPrinters: [DiscoveredPrinter] {
        var seen = Set<String>()
        return (discovery.results + discovery.routerResults).filter { seen.insert($0.id).inserted }
    }
    private func resetPrinter() {
        preferred = ""; profileName = ""; host = ""; path = "/ipp/print"; port = "631"
        password = ""; username = ""; pin = ""; allowPlain = false; remembered = false
        driver = "Choose driver"; suggestedDriver = nil; wire = "IPP / IPPS"; transport = .ipps
        auth = .none; format = .octet; job = nil; trackedQueue = nil; trackedRecord = nil; queueResults = []; reveal = false
        sides = "Default"; colour = "Default"; credentialEndpoint = endpoint
    }
    private func prepareTestPage() {
        testPagePrepared = true
        document = nil; filename = ""; pdfPages = nil; selectedPages = [1]; copies = 1
    }
    private var confirmationTitle: String {
        guard document != nil else { return "Print one test sheet?" }
        let count = selectedPages.count * copies
        return count == 1 ? "Print 1 page?" : "Print \(count) pages?"
    }

    @ViewBuilder private var connection: some View {
        Group {
            Picker("Connection", selection: Binding(get: { wire }, set: { next in
                guard next != wire else { return }
                wire = next; port = next == "RAW 9100" ? "9100" : next == "LPR / LPD" ? "515" : "631"
                path = next == "LPR / LPD" ? "lp" : "/ipp/print"; auth = .none; username = ""
            })) {
                ForEach(["IPP / IPPS", "RAW 9100", "LPR / LPD"], id: \.self) { Text($0) }
            }
            Text("Typical ports: IPP 631, RAW 9100, LPD 515.").font(.caption)
            if wire == "IPP / IPPS" {
                Picker("Protocol",selection:$transport) {
                    ForEach(PrinterProtocol.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            TextField("Printer / server address",text:$host).keyboardType(.URL)
            TextField("Port",text:$port).keyboardType(.numberPad)
            if wire != "RAW 9100" { TextField("Queue path / name",text:$path,axis:.vertical) }
            if wire != "IPP / IPPS" || transport == .ipp {
                Toggle("Allow unencrypted connection",isOn:$allowPlain)
                Text("Only use on trusted Wi-Fi. Others could read your document and Basic password. Use a unique printer password.").font(.caption)
            } else {
                TextField("Verified SHA-256 pin (optional)",text:$pin,axis:.vertical)
                Text("Leave blank for system trust. Enter a fingerprint only after verifying it independently.").font(.caption)
            }
            if wire == "IPP / IPPS" {
            Picker("Login",selection:$auth) {
                ForEach(Authentication.allCases) { Text($0.rawValue).tag($0) }
            }
            if auth != .none {
                TextField("Printer username",text:$username)
                HStack {
                    if reveal { TextField("Printer password",text:$password) } else { SecureField("Printer password",text:$password) }
                    Button { reveal.toggle() } label: { Image(systemName: reveal ? "eye.slash" : "eye") }.buttonStyle(.borderless).accessibilityLabel(reveal ? "Hide password" : "Show password")
                }
            }
            }
            Picker("Driver / print language", selection: $driver) {
                ForEach(["Choose driver", "Brother raster", "Direct PDF", "PCL 5 monochrome", "PostScript", "PWG Raster", "Apple Raster (URF)"], id: \.self) { Text($0) }
            }
            if driver == "Brother raster" && wire == "IPP / IPPS" {
                Picker("Job format",selection:$format) {
                    Text("Binary (octet-stream)").tag(PrintFormat.octet)
                    Text("CUPS raw").tag(PrintFormat.raw)
                }
            }
            Text("Select a print language explicitly supported by your printer. Raw ports cannot identify the driver reliably.").font(.caption)
        }.textInputAutocapitalization(.never).autocorrectionDisabled()
    }

    private var endpoint: String { [host,port,path,wire,transport.rawValue,username].joined(separator:"|") }
    private func config(_ queue: String? = nil, format chosen: PrintFormat? = nil) -> PrinterConfiguration {
        PrinterConfiguration(host:host,port:Int(port) ?? 0,path:queue ?? path,transport:transport,
            auth:auth,username:auth == .none ? "" : username,password:password,allowPlain:allowPlain,
            fingerprint:pin,format:chosen ?? format)
    }
    private func saveProfile() {
        do {
            guard !host.isEmpty, let p = Int(port), (1...65535).contains(p) else { throw PrintError.message("Enter a valid address and port.") }
            let name = profileName.isEmpty ? host : profileName
            let old = profiles.first { $0.id == editingProfileID } ?? profiles.first { $0.name == name && $0.host == host && $0.path == path && $0.port == port && $0.wire == wire && $0.transport == transport.rawValue && $0.username == username }
            let profile = SavedPrinter(id: old?.id ?? UUID(), paper:sheet.paper, resolution:dpi, name:name, host:host, port:port, path:path, transport:transport.rawValue, auth:auth.rawValue, username:username, fingerprint:pin, format:format.rawValue, driver:driver, wire:wire)
            if remembered && auth != .none && !password.isEmpty { try LocalStore.savePassword(password, profile.id.uuidString) } else { LocalStore.removePassword(profile.id.uuidString) }
            profiles.removeAll { $0.id == profile.id }; profiles.insert(profile, at:0); LocalStore.write(profiles, "profiles")
            preferred = profile.id.uuidString; profileName = name; status = "Printer saved"; failed = false; showEditor = false; editingProfileID = nil
        } catch { showError(error) }
    }
    private func load(_ p: SavedPrinter) {
        preferred = p.id.uuidString; sheet.paper = p.paper ?? .a4; dpi = p.resolution ?? 300
        sides = "Default"; colour = "Default"; reveal = false
        wire = p.wire; host = p.host; port = p.port; path = p.path; profileName = p.name
        transport = PrinterProtocol(rawValue:p.transport) ?? .ipps; auth = Authentication(rawValue:p.auth) ?? .none
        format = PrintFormat(rawValue:p.format) ?? .octet; driver = p.driver; username = p.username; pin = p.fingerprint
        let saved = LocalStore.password(p.id.uuidString); password = saved ?? ""; remembered = saved != nil; credentialEndpoint = endpoint
        allowPlain = false; job = nil; trackedQueue = nil; trackedRecord = nil; status = "Printer selected"; failed = false
    }
    private func probeIPPS() {
        guard !busy, wire == "IPP / IPPS", transport == .ipp, credentialEndpoint.isEmpty || credentialEndpoint == endpoint else { return }
        // Read-only probe, without credentials or a TLS trust bypass. Does not edit the profile.
        let probe = PrinterConfiguration(host: host, port: Int(port) ?? 0, path: path, transport: .ipps,
            auth: .none, username: "", password: "", allowPlain: false, fingerprint: "", format: format)
        busy = true; failed = false; status = "Checking encrypted IPPS…"; detail = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let response = try await IPPClient.send(probe, operation: .getPrinterAttributes)
                detail = response.explanation
                status = response.accepted ? "Encrypted queue responded. Edit printer to select IPPS if appropriate." : "Encrypted queue rejected the anonymous query. Check server configuration."
            } catch { showError(error) }
        }
    }
    private func findQueues() {
        guard credentialEndpoint.isEmpty || credentialEndpoint == endpoint else { showError(PrintError.message("Clear or re-enter credentials for this endpoint.")); return }
        let c = config("/")
        let originalEndpoint = endpoint
        queueLookupMessage = "Looking for shared queues…"
        busy = true; queueResults = []
        Task { @MainActor in
            defer { busy = false }
            do {
                let r = try await IPPClient.send(c,operation:.getPrinters)
                guard originalEndpoint == endpoint else { return }
                guard r.accepted else { throw PrintError.message(r.explanation) }
                queueResults = Array(Set(r.values("printer-uri-supported").compactMap { URLComponents(string:$0)?.path }.filter { !$0.isEmpty && $0 != "/" })).sorted()
                status = queueResults.isEmpty ? "No advertised queues; enter path manually" : "Found \(queueResults.count) queues"
                queueLookupMessage = status
            } catch {
                guard originalEndpoint == endpoint else { return }
                queueLookupMessage = error.localizedDescription
                showError(error)
            }
        }
    }
    #if !PRINT_SHARE
    private func nativePrint() {
        guard let document else { return }
        let pages = selectedPages.sorted(), layout = sheet
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                let pdf = try await Task.detached {
                    try Raster.directPDF(document,pages:pages,copies:1,sheet:layout)
                }.value
                let controller = UIPrintInteractionController.shared
                let info = UIPrintInfo(dictionary:nil); info.jobName = filename
                controller.printInfo = info; controller.printingItem = pdf
                controller.present(animated:true,completionHandler:nil)
            } catch { showError(error) }
        }
    }
    #endif
    @discardableResult private func record(_ state: String, name: String, pages: Int) -> UUID {
        let entry = PrintRecord(name:name,pages:pages,status:state,printer:profileName.isEmpty ? host : profileName,
                                selection:selectedPages.sorted(),copies:copies,test:document == nil)
        trackedRecord = entry.id
        history.insert(entry,at:0)
        history = Array(history.prefix(100)); LocalStore.write(history,"history")
        return entry.id
    }
    private func recordResult(_ state: String, id: UUID?, name: String, pages: Int) {
        if let id, let index = history.firstIndex(where: { $0.id == id }) {
            history[index].status = state; LocalStore.write(history,"history")
        } else { record(state,name:name,pages:pages) }
    }
    private func showError(_ error: Error) {
        failed = true
        status = "Action failed"
        detail = error.localizedDescription
    }

    private func send(_ operation: IPPOperation) {
        guard !busy else { return }
        if operation == .cancelJob {
            // Cancel only a freshly disambiguated, printer-scoped queue entry.
            showError(PrintError.message("Use the Live print queue to cancel a verified job.")); return
        }
        if operation == .getJobAttributes {
            guard job != nil, trackedQueue == self.config().queueIdentity else { showError(PrintError.message("Printer configuration changed. Refresh the live queue.")); return }
        }
        if operation == .printJob || operation == .validateJob {
            guard ["Direct PDF","Brother raster","PCL 5 monochrome","PostScript","PWG Raster","Apple Raster (URF)"].contains(driver) else { showError(PrintError.message("Select a compatible driver or use system AirPrint.")); return }
            guard driver != "Brother raster" || format == .octet || format == .raw else { showError(PrintError.message("Brother raster requires CUPS raw or binary MIME. Verify your printer language.")); return }
        }
        if operation == .printJob && document == nil { selectedPages = [1]; copies = 1 }
        guard credentialEndpoint.isEmpty || credentialEndpoint == endpoint else { showError(PrintError.message("Clear or re-enter credentials for this endpoint.")); return }
        let formats: [String:PrintFormat] = ["Direct PDF":.pdf,"PostScript":.postscript,"PCL 5 monochrome":.pcl,"PWG Raster":.pwg,"Apple Raster (URF)":.urf]
        let selectedFormat = formats[driver] ?? format
        var request = self.config(format:selectedFormat)
        if selectedFormat == .pdf && wire == "IPP / IPPS" {
            request.sides = ["One side":"one-sided","Long edge":"two-sided-long-edge","Short edge":"two-sided-short-edge"][sides]
            request.colorMode = ["Colour":"color","Monochrome":"monochrome"][colour]
            request.media = ["iso_a4_210x297mm","na_letter_8.5x11in","iso_a5_148x210mm"][sheet.paper.rawValue]
            if operation == .printJob && copies > 1 && selectedPages.count % 2 == 1 && request.sides?.hasPrefix("two-sided") == true {
                showError(PrintError.message("Send one copy at a time for odd-page duplex jobs.")); return
            }
        }
        let config = request
        let input = document, resolution = dpi, layout = sheet, save = economy
        let pages = selectedPages.sorted(), count = copies, mode = driver, connectionMode = wire
        let title = document == nil ? "Test page" : filename
        let total = pages.count * count
        busy = true; failed = false; detail = ""
        status = operation == .printJob ? "Preparing" : "Contacting printer…"
        Task { @MainActor in
            defer { busy = false }
            var sending = false
            var submissionID: UUID?
            do {
                if connectionMode == "IPP / IPPS" { _ = try config.validated() }
                else {
                    guard config.allowPlain else { throw PrintError.message("Confirm unencrypted printing first.") }
                    guard config.auth == .none else { throw PrintError.message("RAW/LPR do not support HTTP authentication; select None.") }
                    try config.validateAddress()
                    if operation != .printJob {
                        try await Task.detached { try SocketPrint.check(host:config.host,port:config.port) }.value
                        status = "Port reachable (not proof of printer readiness)"; return
                    }
                }
                var stream: Data?
                if operation == .printJob {
                    job = nil; trackedQueue = nil; trackedRecord = nil
                    stream = try await Task.detached(priority:.userInitiated) {
                        try Raster.render(input,dpi:resolution,sheet:layout,economy:save,pages:pages,copies:count,language:mode)
                    }.value
                    guard let stream, !stream.isEmpty else { throw PrintError.message("Empty printer-ready payload.") }
                    guard config.queueIdentity == self.config().queueIdentity else { throw PrintError.message("Printer configuration changed. Confirm printer again.") }
                    status = "Sending"; sending = true
                    submissionID = record(status,name:title,pages:total)
                }
                if connectionMode != "IPP / IPPS", let stream {
                    try await Task.detached {
                        try SocketPrint.submit(host:config.host,port:config.port,queue:config.path,lpr:connectionMode == "LPR / LPD",data:stream)
                    }.value
                    if connectionMode == "LPR / LPD" {
                        status = "Accepted • LPD acknowledged job"; lastOutcomeUnknown = false
                    } else {
                        // RAW socket completion only confirms local transport processing.
                        status = "Unknown outcome • RAW has no job acknowledgement"; lastOutcomeUnknown = true
                        detail = "Check the physical printer or its queue before sending another job."
                    }
                    recordResult(status,id:submissionID,name:title,pages:total); return
                }
                let response = try await IPPClient.send(config,operation:operation,jobID:job,document:stream)
                detail = response.explanation
                guard response.accepted else { failed = true; status = "Failed • request rejected"; if operation == .printJob { lastOutcomeUnknown = false; recordResult(status,id:submissionID,name:title,pages:total) }; return }
                switch operation {
                case .getPrinterAttributes, .getPrinters:
                    status = "Queue responded"
                    suggestedDriver = DriverCatalog.recommend(formats:response.values("document-format-supported"),model:response.values("printer-make-and-model").first ?? "")
                case .validateJob: status = "Settings accepted"
                case .printJob:
                    guard let id = response.jobID, id > 0 else { throw PrintError.message("Print response did not identify an accepted job.") }
                    guard config.queueIdentity == self.config().queueIdentity else { throw PrintError.message("Printer configuration changed during submission.") }
                    job = id; trackedQueue = config.queueIdentity; lastOutcomeUnknown = false
                    status = "Accepted • check the printer"
                    recordResult(status,id:submissionID,name:title,pages:total)
                case .getJobs, .cancelJob:
                    status = "Queue operation accepted"
                case .getJobAttributes:
                    guard trackedQueue == config.queueIdentity, config.queueIdentity == self.config().queueIdentity else { throw PrintError.message("Printer configuration changed. Refresh the live queue.") }
                    status = response.jobState ?? "Unknown outcome • job state not supplied"
                    if let i = history.firstIndex(where: { $0.id == trackedRecord }) {
                        history[i].status = status; LocalStore.write(history,"history")
                    }
                }
            } catch {
                if operation == .printJob {
                    failed = true
                    status = sending ? "Unknown outcome" : "Failed • job not sent"
                    if sending { lastOutcomeUnknown = true }
                    detail = error.localizedDescription + (sending ? "\nCheck the printer or live queue before retrying. No automatic retry was attempted." : "")
                    recordResult(status,id:submissionID,name:title,pages:total)
                } else { showError(error) }
            }
        }
    }
}
