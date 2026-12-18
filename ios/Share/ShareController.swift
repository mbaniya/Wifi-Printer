import SwiftUI
import UniformTypeIdentifiers

// Profiles and history remain local to this extension without a shared App Group.
final class ShareController: UIViewController {
    private let maxBytes = 32 * 1024 * 1024
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        let providers = items.flatMap { $0.attachments ?? [] }
        guard providers.count == 1, let provider = providers.first else { fail(); return }
        // Ask for the provider's concrete advertised representation (e.g. JPEG), not public.image.
        guard let identifier = provider.registeredTypeIdentifiers.first(where: { id in
            guard let type = UTType(id) else { return false }
            return type.conforms(to: .pdf) || type.conforms(to: .image)
        }) else { fail(); return }
        let name = provider.suggestedName ?? "Shared document"
        provider.loadFileRepresentation(forTypeIdentifier: identifier) { [weak self] url, _ in
            guard let self else { return }
            if let url, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 {
                guard size <= self.maxBytes else { DispatchQueue.main.async { self.fail() }; return }
                if let data = try? Data(contentsOf: url), data.count <= self.maxBytes, !data.isEmpty {
                    DispatchQueue.main.async { self.showDesk(data, name: name) }
                    return
                }
            }
            // Some providers (notably Photos) supply data rather than a stable temporary file.
            provider.loadDataRepresentation(forTypeIdentifier: identifier) { [weak self] data, _ in
                guard let self else { return }
                DispatchQueue.main.async {
                    guard let data, !data.isEmpty, data.count <= self.maxBytes else { self.fail(); return }
                    self.showDesk(data, name: name)
                }
            }
        }
    }
    private func showDesk(_ data: Data, name: String) {
        let host = UIHostingController(rootView: PrintDesk(sharedFile: data, sharedName: name, finish: { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        }))
        addChild(host); host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view); host.didMove(toParent: self)
    }
    private func fail() {
        let host = UIHostingController(rootView: VStack(spacing: 18) {
            Image(systemName: "exclamationmark.circle").font(.largeTitle)
            Text("Could not open the shared file").font(.headline)
            Text("Share one PDF or image up to 32 MB. You can also open the file inside WiFi Printer.").font(.subheadline)
            Button("Close") { [weak self] in
                self?.extensionContext?.cancelRequest(withError: PrintError.message("Unable to load shared file."))
            }
        }.padding(24))
        addChild(host); host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view); host.didMove(toParent: self)
    }
}
