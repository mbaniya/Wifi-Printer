import SwiftUI
import Network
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

private struct ReceivedScan: FileDocument {
    static let readableContentTypes:[UTType]=[.jpeg]
    var data:Data
    init(data:Data) { self.data=data }
    init(configuration:ReadConfiguration) throws {
        guard let data=configuration.file.regularFileContents else { throw URLError(.cannotDecodeContentData) }
        self.data=data
    }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:data)
    }
}

struct PrintDesk: View {
    @State private var exportingScan=false
    @State private var received:ReceivedScan?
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
    #if targetEnvironment(simulator) && !PRINT_SHARE
    @State private var sampleCrop=false
    #endif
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
                    Text("Save a printer here once for future shares.").font(.caption)
                    Spacer()
                    Button("Done",action:finish).disabled(busy)
                }.padding(.horizontal)
            }
            tabs.tint(accent)
        }
    }
    @State private var showingSettings = false
    @State private var scanSearch = false
    @State private var reviewing = false
    @Environment(\.colorScheme) private var scheme
    @AppStorage("palette") private var palette = 0
    private var tones: [Color] { [.blue,.teal,.orange,.purple] }
    private var accent: Color { tones.indices.contains(palette) ? tones[palette] : .blue }
    private var dark: Bool { scheme == .dark }
    private var deskBackground: Color { dark ? Color(red:0.035,green:0.065,blue:0.12) : Color(uiColor:.systemGroupedBackground) }

    @Environment(\.dynamicTypeSize) private var readingSize
    private func artwork(_ name:String) -> Image {
        if let url=Bundle.main.url(forResource:name,withExtension:"png"),
           let bytes=try? Data(contentsOf:url),
           let icon=UIImage(data:bytes,scale:2) {
            return Image(uiImage:icon.withRenderingMode(.alwaysOriginal))
        }
        let symbols=["wp0":"printer.fill","wp1":"doc.fill","wp2":"photo.fill","wp3":"camera.fill","wp4":"scanner"]
        return Image(systemName:symbols[name] ?? "printer")
    }
    private func tile(_ image: String, _ name: String, _ hint: String, _ color: Color) -> some View {
        VStack(alignment:.leading, spacing:3) {
            artwork(image).renderingMode(.original).resizable().scaledToFit().frame(maxWidth:.infinity).frame(height:110).accessibilityHidden(true)
            Text(name).font(.headline).fixedSize(horizontal:false,vertical:true)
            Text(hint).font(.subheadline).fixedSize(horizontal:false,vertical:true).foregroundStyle(.secondary)
        }
        .foregroundStyle(Color.primary).frame(maxWidth:.infinity,alignment:.leading)
        .padding(12).background(color.opacity(dark ? 0.26 : 0.16), in: RoundedRectangle(cornerRadius:18))
        .contentShape(Rectangle())
    }
    private var printerBanner: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:10) {
                Text(host.isEmpty ? "No printer" : (profileName.isEmpty ? "My printer" : profileName))
                    .font(.title3.bold()).lineLimit(2)
                Label(host.isEmpty ? "Set up to print" : "Selected", systemImage:host.isEmpty ? "plus.circle" : "checkmark.circle")
                    .font(.subheadline)
                if tab == 0 {
                    Text(host.isEmpty ? "Add Printer" : "Switch").font(.subheadline.bold()).foregroundStyle(dark ? Color.white : Color.blue)
                        .padding(.horizontal,13).padding(.vertical,8).background(dark ? Color.blue : Color.white,in:Capsule())
                }
            }
            Spacer(minLength:0)
            artwork("wp0").renderingMode(.original).resizable().scaledToFit().frame(width:readingSize.isAccessibilitySize ? 78 : 148,height:122).accessibilityHidden(true)
        }
        .padding(16).frame(maxWidth:.infinity,minHeight:158)
        .background {
            ZStack {
                LinearGradient(colors:dark ? [Color(red:0.08,green:0.14,blue:0.29),.blue.opacity(0.53)] : [.indigo.opacity(0.09),.blue.opacity(0.18)],startPoint:.topLeading,endPoint:.bottomTrailing)
                Canvas { context,size in
                    for k in 0...2 {
                        let w=size.width, h=size.height, offset=CGFloat(k)*h*0.13
                        var ridge=Path()
                        ridge.move(to:CGPoint(x:0,y:h))
                        for (x,y) in [(0.35,0.68),(0.55,0.37),(0.64,0.44),(0.86,0.14),(1.0,0.25),(1.0,1.0)] {
                            ridge.addLine(to:CGPoint(x:w*CGFloat(x),y:h*CGFloat(y)+offset))
                        }
                        ridge.closeSubpath()
                        context.fill(ridge,with:.color(.blue.opacity(0.14)))
                    }
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius:20))
    }
    private var startScreen: some View {
        ScrollView {
            VStack(spacing:16) {
                Button { tab = 1 } label: { printerBanner }.buttonStyle(.plain).disabled(busy)
                LazyVGrid(columns:[GridItem(.adaptive(minimum:readingSize >= .xxLarge ? 240 : 140),spacing:12)],spacing:12) {
                    Button { picking=true } label: { tile("wp1","Documents","Print a PDF",.blue) }
                    #if !PRINT_SHARE
                    PhotosPicker(selection:$photo,matching:.images) { tile("wp2","Photos","Print images",.orange) }
                    Button { activeTool = .scan } label: { tile("wp3","Camera Scan","Use your phone",.mint) }
                        .accessibilityIdentifier("dashboard.camera")
                    Button { scanSearch = true } label: { tile("wp4","Printer Scan","Use a scanner",.purple) }
                    #endif
                }.buttonStyle(.plain).disabled(busy)
                if document != nil || testPagePrepared {
                    Button("Resume preview") { reviewing=true }
                }
                if busy { ProgressView() }
                if failed || lastOutcomeUnknown || job != nil { Text(status).font(.callout) }
                if lastOutcomeUnknown { Button("Check printer queue") { tab=1 } }
            }.padding(16)
        }.background(deskBackground)
    }

    private var settingsScreen: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker(selection:$appearanceMode) {
                        ForEach(["System","Light","Dark"],id:\.self) { Text($0) }
                    } label: { Label("Theme",systemImage:"moon.fill") }
                    HStack {
                        Label("Accent colour",systemImage:"paintpalette")
                        Spacer()
                        ForEach(0..<4,id:\.self) { n in
                            Button { palette=n } label: {
                                Circle().fill(tones[n]).frame(width:26,height:26)
                                    .overlay { if n == palette { Image(systemName:"checkmark").foregroundStyle(.white) } }
                                    .frame(minWidth:32,minHeight:44)
                            }.buttonStyle(.plain).accessibilityLabel(["Blue","Teal","Orange","Purple"][n])
                        }
                    }
                    Picker(selection:$largerPrintText) {
                        Text("System").tag(false)
                        Text("Large").tag(true)
                    } label: { Label("Text size",systemImage:"textformat.size") }
                }
                Section("Printing") {
                    Button { showingSettings=false; tab=1 } label: { Label("Default printer",systemImage:"printer") }
                    NavigationLink { Form { layoutControls }.navigationTitle("Print preferences") } label: {
                        Label("Print preferences",systemImage:"slider.horizontal.3")
                    }
                    #if !PRINT_SHARE
                    Button { showingSettings=false; DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { nativePrint() } } label: {
                        Label("AirPrint",systemImage:"airplayaudio")
                    }.disabled(busy || document == nil || selectedPages.isEmpty)
                    #endif
                }
                Section("General") {
                    DisclosureGroup { Text("Documents stay on this device until you print or share. Clear saved jobs in History.") } label: { Label("Privacy & storage",systemImage:"lock") }
                    DisclosureGroup { Text("Join the same Wi-Fi as your printer. In Printers, search nearby or add a printer manually. A router may share printing without sharing scanning.") } label: { Label("Help & support",systemImage:"questionmark.circle") }
                    DisclosureGroup { Text(detail.isEmpty ? "Open My Printers to check the connection." : detail).font(.caption).textSelection(.enabled) } label: { Label("Developer options",systemImage:"chevron.left.forwardslash.chevron.right") }
                }
            }.listSectionSpacing(16).scrollContentBackground(.hidden).background(deskBackground).navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Done") { showingSettings=false } } }
        }.tint(accent)
    }

    private var reviewScreen: some View {
        Form {
            Section {
                if let document {
                    Button { preview=true } label: {
                        RasterPreview(data:document,page:previewPage,sheet:sheet)
                            .frame(maxWidth:.infinity).frame(height:260)
                            .shadow(color:.black.opacity(0.13),radius:6,y:3)
                    }.buttonStyle(.plain).accessibilityLabel("Full screen preview")
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    if let count=pdfPages, count>1 {
                        HStack(spacing:20) {
                            Spacer()
                            Button { previewPage-=1 } label: { Image(systemName:"chevron.left").frame(width:40,height:38) }.disabled(previewPage==1).accessibilityLabel("Previous page")
                            Text("\(previewPage) of \(count)").monospacedDigit()
                            Button { previewPage+=1 } label: { Image(systemName:"chevron.right").frame(width:40,height:38) }.disabled(previewPage==count).accessibilityLabel("Next page")
                            Spacer()
                        }.buttonStyle(.borderless).listRowBackground(Color.clear)
                    }
                }
            } footer: { Text(filename).lineLimit(1).font(.caption) }
            Section {
                Button { tab=1 } label: {
                    HStack {
                        Label(host.isEmpty ? "Add Printer" : (profileName.isEmpty ? "My printer" : profileName),systemImage:"printer.fill")
                        Spacer()
                        Image(systemName:"chevron.right").font(.caption)
                    }
                }
                if busy { ProgressView() }
                if failed || (!host.isEmpty && status != "Ready for review") { Text(status).font(.subheadline).foregroundStyle(failed ? Color.red : Color.secondary) }
                    if job != nil && trackedQueue == self.config().queueIdentity {
                        Button("Refresh job status") { send(.getJobAttributes) }.disabled(busy)
                    }
                    if lastOutcomeUnknown || history.first?.status.hasPrefix("Unknown outcome") == true {
                        Text("Check your printer and its queue before sending another job. No automatic retry was attempted.").font(.caption)
                        Button("Printer queue and controls") { tab = 1 }.disabled(busy)
                    }
                    if document != nil {
                        Stepper(value:$copies,in:1...10) { Label("Copies   \(copies)",systemImage:"doc.on.doc") }
                        Picker(selection:$sheet.paper) {
                            ForEach(Paper.allCases,id: \.self) { Text($0.title).tag($0) }
                        } label: { Label("Paper size",systemImage:"doc") }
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

                    }
                    if received != nil {
                        Button { exportingScan=true } label: { Label("Save scan to Files",systemImage:"square.and.arrow.down") }
                    }
                    if document != nil { advancedOptions }
                }.disabled(busy)
            }
        .listSectionSpacing(10).scrollContentBackground(.hidden).background(deskBackground)
        .safeAreaInset(edge:.bottom) {
            VStack(spacing:5) {

                    Button {
                        if host.isEmpty { tab=1; return }
                        if document != nil && (pdfPages ?? 1) == 1 && copies == 1 &&
                            wire == "IPP / IPPS" && transport != .ipp &&
                            !lastOutcomeUnknown && history.first?.status.hasPrefix("Unknown outcome") != true &&
                            history.first?.status.contains("outcome unknown") != true {
                            send(.printJob)
                        } else {
                            confirm = true
                        }
                    } label: {
                        Label(host.isEmpty ? "Choose printer" : document == nil ? "Print test page" : "Print",systemImage:"printer.fill").font(.headline)
                            .frame(maxWidth:.infinity).padding(.vertical,9)
                    }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).disabled(busy || selectedPages.isEmpty)
            }.padding(.horizontal,16).padding(.vertical,8).background(.regularMaterial)
        }
    }
    private var tabs: some View {
        TabView(selection:$tab) {
        NavigationStack {
            Group {
                if reviewing { reviewScreen } else { startScreen }
            }
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    if reviewing {
                        Button { reviewing=false } label: { Image(systemName:"chevron.left").accessibilityLabel("Home") }
                    } else {
                        Menu {
                            Button("My Printers") { tab=1 }
                            Button("Print history") { tab=2 }
                            #if !PRINT_SHARE
                            if VNDocumentCameraViewController.isSupported { Button("Quick camera scan") { scanning=true } }
                            #endif
                        } label: { Image(systemName:"line.3.horizontal").accessibilityLabel("Menu") }
                    }
                }
                ToolbarItem(placement:.topBarTrailing) {
                    Button { showingSettings=true } label: { Image(systemName:"gearshape").accessibilityLabel("Settings") }
                }
            }
            .fileExporter(isPresented:$exportingScan,document:received,contentType:.jpeg,defaultFilename:"Scan.jpg") { result in
                if case .failure(let error)=result { showError(error) }
            }
            .sheet(isPresented:$showingSettings) { settingsScreen }
            .sheet(isPresented:$scanSearch) { AirScanList { data in
                do { try accept(data,name:"Flatbed scan.jpg"); received=ReceivedScan(data:data); tab=0 }
                catch { showError(error) }
            } }
            #if !PRINT_SHARE
            .navigationDestination(item: $activeTool) { tool in
                switch tool {
                case .scan: ScanLibraryView()

                }
            }
            #endif
            .navigationTitle(reviewing ? "Print preview" : "WiFi Printer").navigationBarTitleDisplayMode(.inline).tint(accent)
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
            #if targetEnvironment(simulator)
            .fullScreenCover(isPresented:$sampleCrop) {
                EdgeEditor(source:ScanSource.sample()) { data in try? accept(data,name:"Sample scan.pdf") }
            }
            #endif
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
                Section {
                    printerBanner.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    if !host.isEmpty && !showEditor {
                        HStack {
                            Button { editingProfileID=profiles.first(where:{$0.id.uuidString == preferred})?.id; showEditor=true } label: { Label("Edit",systemImage:"pencil") }
                            Spacer()
                            Button { prepareTestPage(); tab=0 } label: { Label("Test print",systemImage:"printer") }
                        }.buttonStyle(.borderless)
                    }
                }.disabled(busy)
                Section(profiles.isEmpty ? "Connect" : "Saved printers") {
                    if profiles.isEmpty && host.isEmpty { Text("Add a printer manually or search your network.").font(.subheadline).foregroundStyle(.secondary) }
                    ForEach(profiles) { p in
                        HStack {
                            Button {
                                load(p); editingProfileID = nil; showEditor = false
                            } label: {
                                HStack {
                                    Image(systemName: preferred == p.id.uuidString ? "checkmark.circle.fill" : "printer")
                                    VStack(alignment: .leading) {
                                        Text(p.name).font(.headline)
                                        Text(preferred == p.id.uuidString ? "Default" : "Saved").font(.caption).foregroundStyle(.secondary)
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
                    Button { resetPrinter(); editingProfileID = nil; showEditor = true } label: { Label("Add Printer", systemImage: "plus").font(.headline).frame(maxWidth:.infinity).padding(.vertical,6) }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    Button { discovery.start(); showDiscovery = true } label: { Label("Find nearby printers", systemImage: "wifi").frame(maxWidth:.infinity,minHeight:40) }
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
                    Section("Printer controls") {
                        if wire != "IPP / IPPS" || transport == .ipp {
                            Text(allowPlain ? "Unencrypted connection approved for this session" : "Legacy connection: approval required").font(.caption)
                            Toggle("Allow unencrypted connection", isOn: $allowPlain)
                        }
                        #if !PRINT_SHARE
                        if wire == "IPP / IPPS" && (credentialEndpoint.isEmpty || credentialEndpoint == endpoint) {
                            NavigationLink("Live print queue") { LivePrinterQueue(config: config()).id(config().queueIdentity) }
                        }
                        #endif
                        DisclosureGroup("Developer options", isExpanded: $showDiagnostics) {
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
            }.listSectionSpacing(14).scrollContentBackground(.hidden).background(deskBackground).navigationTitle("My Printers").navigationBarTitleDisplayMode(.inline)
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
            }.scrollContentBackground(.hidden).background(deskBackground).navigationTitle("History").navigationBarTitleDisplayMode(.inline)
        }.tabItem { Label("History", systemImage: "clock") }.tag(2)
        }.tint(accent)
        .onAppear {
            guard !restored else { return }
            restored = true
            #if targetEnvironment(simulator)
            let args=ProcessInfo.processInfo.arguments
            if args.contains("ReviewPreview") || args.contains("ReviewOffice") || args.contains("ReviewPrinters") {
                // Use an isolated Simulator profile, never edit the user's saved endpoint.
                profileName="Office Printer"
            }
            if args.contains("ReviewPrinters") { tab=1 }
            if args.contains("ReviewHistory") { tab=2 }
            if args.contains("ReviewSetup") { tab=1; showEditor=true }
            if args.contains("ReviewScanner") { scanSearch=true }
            if args.contains("ReviewSettings") { showingSettings=true }
            #if !PRINT_SHARE
            if args.contains("ReviewCrop") { sampleCrop=true }
            #endif
            if args.contains("ReviewPreview") {
                let data=UIGraphicsPDFRenderer(bounds:CGRect(x:0,y:0,width:595,height:842)).pdfData { ctx in
                    for page in 1...3 {
                    ctx.beginPage()
                    ("Quarterly report · Q\(page)" as NSString).draw(at:CGPoint(x:48,y:48),withAttributes:[.font:UIFont.boldSystemFont(ofSize:32)])
                    for n in 1...5 {
                        UIColor(red:0.11,green:0.39,blue:0.98,alpha:CGFloat(n)/5).setFill()
                        UIBezierPath(rect:CGRect(x:48,y:CGFloat(100+n*54),width:CGFloat(60*n),height:32)).fill()
                    }
                    for n in 0..<9 {
                        UIColor.lightGray.setFill()
                        ctx.cgContext.fill(CGRect(x:48,y:CGFloat(495+n*30),width:n%3==2 ? 325:475,height:8))
                    }
                    }
                }
                try? accept(data,name:"Quarterly report.pdf")
            }
            #endif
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
            showingSettings=false; scanSearch=false; picking=false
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
        if document == nil { Text("Copies: 1 (test page)") }
        else { Stepper("Copies: \(copies)",value:$copies,in:1...10) }
        advancedOptions
    }
    private var advancedOptions: some View {
        DisclosureGroup("More options") {
        if pdfPages != nil { Toggle("Enlarge PDF content",isOn:$sheet.enlarge) }
        if driver != "Direct PDF" {
            Picker("Resolution",selection:$dpi) {
                Text("300 dpi").tag(300)
                Text("600 dpi").tag(600)
            }
        }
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
        received=nil; reviewing=true; testPagePrepared=false; document = data; filename = name; pdfPages = count; previewPage = 1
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
        reviewing=true; testPagePrepared = true
        received=nil; document = nil; filename = ""; pdfPages = nil; selectedPages = [1]; copies = 1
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


