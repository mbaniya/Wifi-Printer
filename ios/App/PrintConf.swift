import SwiftUI
import UniformTypeIdentifiers

@main
struct PrintConfApp: App {
    var body: some Scene { WindowGroup { PrintDesk() } }
}

struct PrintDesk: View {
    @AppStorage("host") private var host = "192.168.1.254"
    @AppStorage("port") private var port = "631"
    @AppStorage("queue") private var path = "/printers/BROTHER_DCP-1510_SERIES_255"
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
    @State private var settings = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing:14) {
                        Image(systemName:"printer.fill").font(.title).foregroundStyle(.teal)
                        VStack(alignment:.leading,spacing:5) {
                            Text("Brother DCP-1510").font(.headline)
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
                Section {
                    DisclosureGroup("Printer connection",isExpanded:$settings) {
                        connection
                    }
                    Button("Check connection") { send(.getPrinterAttributes) }
                    Button("Validate print settings") { send(.validateJob) }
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
                        Button("Use test page instead") { document = nil; filename = ""; pdfPages = nil }
                    }
                    Picker("Paper",selection:$letter) {
                        Text("A4").tag(false)
                        Text("US Letter").tag(true)
                    }
                    Picker("Resolution",selection:$dpi) {
                        Text("300 dpi").tag(300)
                        Text("600 dpi").tag(600)
                    }
                    Toggle("Save toner",isOn:$economy)
                }.disabled(busy)
                Section {
                    Button { confirm = true } label: {
                        Label(document == nil ? "Print test page" : "Print document",systemImage:"printer")
                            .frame(maxWidth:.infinity).padding(.vertical,5)
                    }.buttonStyle(.borderedProminent).disabled(busy)
                } footer: { Text("Processed on this iPhone. The printer receives a monochrome copy over your local network.") }
            }
            .navigationTitle("PrintConf").tint(.teal)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of:[host,port,path,transport.rawValue]) { _,_ in
                password = ""; pin = ""; job = nil; allowPlain = false
                status = "Connection changed"; detail = ""; failed = false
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
                    filename = url.lastPathComponent
                } catch { document = nil; filename = ""; pdfPages = nil; showError(error) }
            }
            .confirmationDialog(confirmationTitle,
                                isPresented:$confirm,titleVisibility:.visible) {
                Button("Print") { send(.printJob) }
                Button("Cancel",role:.cancel) {}
            }
        }
    }

    private var confirmationTitle: String {
        guard document != nil else { return "Print one test sheet?" }
        if let count = pdfPages {
            return count == 1 ? "Print 1 page?" : "Print \(count) pages?"
        }
        return "Print 1 image?"
    }

    @ViewBuilder private var connection: some View {
        Group {
            Picker("Protocol",selection:$transport) {
                ForEach(PrinterProtocol.allCases) { Text($0.rawValue).tag($0) }
            }
            TextField("Router IPv4",text:$host).keyboardType(.numbersAndPunctuation)
            TextField("Port",text:$port).keyboardType(.numberPad)
            TextField("Queue path",text:$path,axis:.vertical)
            if transport == .ipp {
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
                SecureField("Printer password",text:$password)
            }
            Picker("Job format",selection:$format) {
                Text("Binary (octet-stream)").tag(PrintFormat.octet)
                Text("CUPS raw").tag(PrintFormat.raw)
            }
        }.textInputAutocapitalization(.never).autocorrectionDisabled()
    }

    private func showError(_ error: Error) {
        failed = true
        status = "Action failed"
        detail = error.localizedDescription
    }

    private func send(_ operation: IPPOperation) {
        guard !busy else { return }
        let config = PrinterConfiguration(host:host,port:Int(port) ?? 0,path:path,transport:transport,
                                          auth:auth,username:auth == .none ? "" : username,password:password,
                                          allowPlain:allowPlain,fingerprint:pin,format:format)
        let input = document, resolution = dpi, useLetter = letter, save = economy
        let enlarge = fitContent
        busy = true; failed = false; detail = ""
        status = operation == .printJob ? "Preparing pages…" : "Contacting printer…"
        Task { @MainActor in
            defer { busy = false }
            do {
                _ = try config.validated()
                var stream: Data?
                if operation == .printJob {
                    job = nil
                    stream = try await Task.detached(priority:.userInitiated) {
                        try Raster.render(input,dpi:resolution,letter:useLetter,economy:save,fitContent:enlarge)
                    }.value
                    status = "Sending print job…"
                }
                let response = try await IPPClient.send(config,operation:operation,jobID:job,document:stream)
                detail = response.explanation
                guard response.accepted else { failed = true; status = "Request rejected"; return }
                switch operation {
                case .getPrinterAttributes: status = "Queue responded"
                case .validateJob: status = "Settings accepted"
                case .printJob:
                    job = response.jobID
                    status = "Job accepted • check the printer"
                case .getJobAttributes: status = response.jobState ?? "Job queried"
                }
            } catch { showError(error) }
        }
    }
}
