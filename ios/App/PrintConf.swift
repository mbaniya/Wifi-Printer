import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import UIKit
import PhotosUI

@main
struct PrintConfApp: App {
    var body: some Scene { WindowGroup { PrintDesk() } }
}

struct PrintDesk: View {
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
    @State private var letter = false
    @State private var economy = false
    @State private var picking = false
    @State private var document: Data?
    @State private var filename = ""
    @State private var pdfPages: Int? = nil
    @State private var fitContent = true
    @State private var job: Int?
    @State private var busy = false
    @State private var confirm = false
    @State private var detail = ""
    @State private var status = "Ready to configure"
    @State private var failed = false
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
    @StateObject private var discovery = PrinterDiscovery()
    @State private var queueResults: [String] = []
    @State private var showDiscovery = false
    @State private var credentialEndpoint = ""
    @State private var remembered = false
    @State private var landscape = false

    var body: some View {
        TabView(selection: $tab) {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing:14) {
                        Image(systemName:"printer.fill").font(.title).foregroundStyle(.teal)
                        VStack(alignment:.leading,spacing:5) {
                            Text(profileName.isEmpty ? (host.isEmpty ? "No printer configured" : host) : profileName).font(.headline)
                            Text(status).font(.subheadline).foregroundStyle(failed ? Color.red : Color.secondary)
                        }
                        Spacer()
                        if busy { ProgressView() }
                    }
                    if !detail.isEmpty {
                        Text(detail).font(.system(.caption,design:.monospaced)).textSelection(.enabled)
                    }
                    if job != nil {
                        Button("Refresh job status") { send(.getJobAttributes) }.disabled(busy)
                    }
                }
                Section("Recent jobs") {
                    ForEach(history.prefix(3)) { r in
                        VStack(alignment:.leading) { Text(r.name); Text("\(r.pages) sheets • \(r.status)").font(.caption) }
                    }
                    Button("View all jobs") { tab = 2 }
                }
                Section("Quick actions") {
                    Button("Printer setup") { tab = 1 }
                    PhotosPicker(selection: $photo, matching: .images) { Label("Choose photo", systemImage: "photo") }
                    Button("System AirPrint") { nativePrint() }.disabled(document == nil)
                }.disabled(busy)
                Section("Document") {
                    Button { picking = true } label: {
                        Label(document == nil ? "Choose PDF or image" : filename,systemImage:"doc.badge.plus")
                    }
                    if document != nil {
                        Text(pdfPages.map { $0 == 1 ? "1 page" : "\($0) pages" } ?? "1 image")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if pdfPages != nil {
                            Toggle("Enlarge PDF content", isOn: $fitContent)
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
                        Button("Use test page instead") { document = nil; filename = ""; pdfPages = nil; selectedPages = [1] }
                    }
                    Picker("Paper",selection:$letter) {
                        Text("A4").tag(false)
                        Text("US Letter").tag(true)
                    }
                    Picker("Resolution",selection:$dpi) {
                        Text("300 dpi").tag(300)
                        Text("600 dpi").tag(600)
                    }
                    Stepper("Copies: \(copies)", value: $copies, in: 1...10)
                    Toggle("Landscape content", isOn: $landscape)
                    Toggle("Save toner",isOn:$economy)
                }.disabled(busy)
                Section {
                    Button { confirm = true } label: {
                        Label(document == nil ? "Print test page" : "Print document",systemImage:"printer")
                            .frame(maxWidth:.infinity).padding(.vertical,5)
                    }.buttonStyle(.borderedProminent).disabled(busy || selectedPages.isEmpty || host.isEmpty)
                } footer: { Text("Processed on this iPhone. The printer receives a monochrome copy over your local network.") }
            }
            .navigationTitle("WiFi Printer").tint(.teal)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: photo) { _, item in
                Task {
                    do {
                        guard let data = try await item?.loadTransferable(type: Data.self), data.count <= 32*1024*1024 else { throw PrintError.message("Choose a photo up to 32 MB.") }
                        document = data; filename = "Photo"; pdfPages = nil; selectedPages = [1]; previewPage = 1
                    } catch { showError(error) }
                }
            }
            .sheet(isPresented: $preview) {
                NavigationStack {
                    VStack {
                        if let document {
                            RasterPreview(data: document, page: previewPage, fitContent: fitContent, letter: letter, landscape: landscape)
                            Stepper("Page \(previewPage) of \(pdfPages ?? 1)", value: $previewPage, in: 1...(pdfPages ?? 1)).padding()
                        }
                    }.navigationTitle("Print preview").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { preview = false } } }
                }
            }
            .fileImporter(isPresented:$picking,allowedContentTypes:[.pdf,.image]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    guard let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize,
                          size > 0, size <= 32*1024*1024 else {
                        throw PrintError.message("Choose a file up to 32 MB.")
                    }
                    let bytes = try Data(contentsOf:url)
                    let pages = try Raster.pdfPageCount(bytes)
                    if url.pathExtension.lowercased() == "pdf" && pages == nil {
                        throw PrintError.message("Could not open this PDF.")
                    }
                    document = bytes
                    pdfPages = pages
                    selectedPages = Set(1...(pages ?? 1)); previewPage = 1
                    filename = url.lastPathComponent
                } catch { document = nil; filename = ""; pdfPages = nil; showError(error) }
            }
            .confirmationDialog(confirmationTitle,
                                isPresented:$confirm,titleVisibility:.visible) {
                Button("Print") { send(.printJob) }
                Button("Cancel",role:.cancel) {}
            }
        }.tabItem { Label("Home", systemImage: "house") }.tag(0)
        NavigationStack {
            Form {
                Section("Saved printers") {
                    ForEach(profiles) { p in
                        Button { load(p) } label: { VStack(alignment: .leading) { Text(p.name); Text(p.host + ":" + p.port).font(.caption) } }
                    }.onDelete { offsets in
                        for index in offsets { LocalStore.removePassword(profiles[index].id.uuidString) }
                        profiles.remove(atOffsets: offsets); LocalStore.write(profiles, "profiles")
                    }
                    Button("New printer") {
                        profileName = ""; host = ""; path = "/ipp/print"; port = "631"; password = ""; username = ""; pin = ""; allowPlain = false; remembered = false; driver = "Choose driver"; suggestedDriver = nil
                    }
                    Button("Discover network printers") { discovery.start(); showDiscovery = true }
                    Button("Find shared CUPS queues") { findQueues() }.disabled(host.isEmpty || busy || wire != "IPP / IPPS")
                    ForEach(queueResults, id: \.self) { value in Button(value) { path = value } }
                }
                Section("Manual configuration") {
                    TextField("Printer name", text: $profileName)
                    connection
                    Toggle("Remember password on this device", isOn: $remembered)
                    Button("Save printer profile") { saveProfile() }
                }.disabled(busy)
                Section("Diagnostics") {
                    Button("Check connection") { send(.getPrinterAttributes) }
                    if let suggestedDriver {
                        Button("Use suggested driver: \(suggestedDriver)") { driver = suggestedDriver }
                    }
                    Button("Validate print settings") { send(.validateJob) }.disabled(wire != "IPP / IPPS")
                    Button("Print test page") { document = nil; filename = ""; pdfPages = nil; selectedPages = [1]; tab = 0; confirm = true }
                    Text(status)
                    if !detail.isEmpty { Text(detail).font(.caption).textSelection(.enabled) }
                }.disabled(busy)
            }.navigationTitle("Printers")
            .onChange(of: password) { _, _ in credentialEndpoint = endpoint }
            .onChange(of: endpoint) { old, new in
                if !credentialEndpoint.isEmpty && credentialEndpoint != new { password = ""; pin = ""; remembered = false; allowPlain = false; credentialEndpoint = new }
            }
            .sheet(isPresented: $showDiscovery, onDismiss: { discovery.stop() }) {
                NavigationStack {
                    List {
                        Text("Advertised services only. For hidden USB queues, enter the router address and use Find shared CUPS queues.").font(.caption)
                        ForEach(discovery.results) { result in
                            Button {
                                host = result.host; port = String(result.port); path = result.path; profileName = result.name
                                transport = result.secure ? .ipps : .ipp
                                wire = result.wire
                                auth = .none; password = ""; username = ""; pin = ""; allowPlain = false; remembered = false
                                driver = result.suggestedDriver ?? "Choose driver"; showDiscovery = false
                            } label: { VStack(alignment: .leading) { Text(result.name); Text("\(result.host):\(result.port) \(result.path)").font(.caption); Text(result.suggestedDriver.map { "Suggested: "+$0 } ?? "Select a compatible driver manually").font(.caption) } }
                        }
                    }.navigationTitle("Nearby printers").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showDiscovery = false } } }
                }
            }
        }.tabItem { Label("Printers", systemImage: "printer") }.tag(1)
        NavigationStack {
            List {
                ForEach(history) { record in
                    VStack(alignment: .leading) { Text(record.name).font(.headline); Text("\(record.pages) sheets • \(record.status)").font(.subheadline); Text(record.date.formatted()).font(.caption) }
                }.onDelete { offsets in history.remove(atOffsets: offsets); LocalStore.write(history, "history") }
                Button("Clear history", role: .destructive) { history = []; LocalStore.write(history, "history") }
            }.navigationTitle("Jobs")
        }.tabItem { Label("Jobs", systemImage: "clock") }.tag(2)
        }.tint(.teal)
        .onAppear {
            if let p = profiles.first { load(p) }
        }
        .onChange(of: tab) { _, _ in reveal = false }
    }

    private var confirmationTitle: String {
        guard document != nil else { return copies == 1 ? "Print one test sheet?" : "Print \(copies) test sheets?" }
        let count = selectedPages.count * copies
        return count == 1 ? "Print 1 page?" : "Print \(count) sheets?"
    }

    @ViewBuilder private var connection: some View {
        Group {
            Picker("Connection", selection: $wire) {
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
                Toggle("Allow unencrypted IPP",isOn:$allowPlain)
                Text("Only use on trusted Wi-Fi. Others could read your document and Basic password. Use a unique printer password.").font(.caption)
            } else {
                TextField("Verified SHA-256 pin (optional)",text:$pin,axis:.vertical)
                Text("Leave blank for system trust. Enter a fingerprint only after verifying it independently.").font(.caption)
            }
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
            Picker("Driver / print language", selection: $driver) {
                ForEach(["Choose driver", "Brother raster", "Direct PDF", "PCL 5 monochrome", "PostScript"], id: \.self) { Text($0) }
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
            let old = profiles.first { $0.name == name && $0.host == host && $0.path == path && $0.port == port && $0.wire == wire && $0.transport == transport.rawValue && $0.username == username }
            let profile = SavedPrinter(id: old?.id ?? UUID(), name:name, host:host, port:port, path:path, transport:transport.rawValue, auth:auth.rawValue, username:username, fingerprint:pin, format:format.rawValue, driver:driver, wire:wire)
            if remembered { try LocalStore.savePassword(password, profile.id.uuidString) } else { LocalStore.removePassword(profile.id.uuidString) }
            profiles.removeAll { $0.id == profile.id }; profiles.insert(profile, at:0); LocalStore.write(profiles, "profiles")
            profileName = name; status = "Printer saved"; failed = false
        } catch { showError(error) }
    }
    private func load(_ p: SavedPrinter) {
        wire = p.wire; host = p.host; port = p.port; path = p.path; profileName = p.name
        transport = PrinterProtocol(rawValue:p.transport) ?? .ipps; auth = Authentication(rawValue:p.auth) ?? .none
        format = PrintFormat(rawValue:p.format) ?? .octet; driver = p.driver; username = p.username; pin = p.fingerprint
        let saved = LocalStore.password(p.id.uuidString); password = saved ?? ""; remembered = saved != nil; credentialEndpoint = endpoint
        allowPlain = false; job = nil; status = "Printer selected"; failed = false
    }
    private func findQueues() {
        guard credentialEndpoint.isEmpty || credentialEndpoint == endpoint else { showError(PrintError.message("Clear or re-enter credentials for this endpoint.")); return }
        let c = config("/")
        busy = true; queueResults = []
        Task { @MainActor in
            defer { busy = false }
            do {
                let r = try await IPPClient.send(c,operation:.getPrinters)
                guard r.accepted else { throw PrintError.message(r.explanation) }
                queueResults = Array(Set(r.values("printer-uri-supported").compactMap { URLComponents(string:$0)?.path }.filter { !$0.isEmpty && $0 != "/" })).sorted()
                status = queueResults.isEmpty ? "No advertised queues; enter path manually" : "Found \(queueResults.count) queues"
            } catch { showError(error) }
        }
    }
    private func nativePrint() {
        guard let document, UIPrintInteractionController.canPrint(document) else { showError(PrintError.message("This file is not supported by system printing.")); return }
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary:nil); info.jobName = filename
        controller.printInfo = info; controller.printingItem = document
        controller.present(animated:true,completionHandler:nil)
    }
    private func record(_ state: String, name: String, pages: Int) {
        history.insert(PrintRecord(name:name,pages:pages,status:state),at:0)
        history = Array(history.prefix(100)); LocalStore.write(history,"history")
    }
    private func showError(_ error: Error) {
        failed = true
        status = "Action failed"
        detail = error.localizedDescription
    }

    private func send(_ operation: IPPOperation) {
        guard !busy else { return }
        if operation == .printJob || operation == .validateJob {
            guard driver != "Choose driver" else { showError(PrintError.message("Select a compatible driver or use system AirPrint.")); return }
        }
        guard credentialEndpoint.isEmpty || credentialEndpoint == endpoint else { showError(PrintError.message("Clear or re-enter credentials for this endpoint.")); return }
        let selectedFormat: PrintFormat = driver == "Direct PDF" ? .pdf : driver == "PostScript" ? .postscript : driver == "PCL 5 monochrome" ? .pcl : format
        let config = self.config(format:selectedFormat)
        let input = document, resolution = dpi, useLetter = letter, save = economy
        let enlarge = fitContent, pages = selectedPages.sorted(), count = copies, mode = driver, connectionMode = wire, rotate = landscape
        let title = document == nil ? "Test page" : filename
        let total = pages.count * count
        busy = true; failed = false; detail = ""
        status = operation == .printJob ? "Preparing pages…" : "Contacting printer…"
        Task { @MainActor in
            defer { busy = false }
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
                    job = nil
                    stream = try await Task.detached(priority:.userInitiated) {
                        try Raster.render(input,dpi:resolution,letter:useLetter,economy:save,fitContent:enlarge,pages:pages,copies:count,language:mode,landscape:rotate)
                    }.value
                    status = "Sending print job…"
                }
                if connectionMode != "IPP / IPPS", let stream {
                    try await Task.detached {
                        try SocketPrint.submit(host:config.host,port:config.port,queue:config.path,lpr:connectionMode == "LPR / LPD",data:stream)
                    }.value
                    status = "Sent • check printer"; record(status,name:title,pages:total); return
                }
                let response = try await IPPClient.send(config,operation:operation,jobID:job,document:stream)
                detail = response.explanation
                guard response.accepted else { failed = true; status = "Request rejected"; if operation == .printJob { record(status,name:title,pages:total) }; return }
                switch operation {
                case .getPrinterAttributes, .getPrinters:
                    status = "Queue responded"
                    suggestedDriver = DriverCatalog.recommend(formats:response.values("document-format-supported"),model:response.values("printer-make-and-model").first ?? "")
                case .validateJob: status = "Settings accepted"
                case .printJob:
                    job = response.jobID
                    status = "Job accepted • check the printer"
                    record(status,name:title,pages:total)
                case .getJobAttributes: status = response.jobState ?? "Job queried"
                }
            } catch { showError(error); if operation == .printJob { record("Failed / outcome unknown",name:title,pages:total) } }
        }
    }
}
