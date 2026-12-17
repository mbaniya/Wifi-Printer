import SwiftUI
import UniformTypeIdentifiers

// Does not require a paid App Group. Profiles and history belong to this extension.
final class ShareController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        let providers = items.flatMap { $0.attachments ?? [] }
        guard providers.count == 1, let provider = providers.first,
              let type = [UTType.pdf, .image].first(where: {
                  provider.hasItemConformingToTypeIdentifier($0.identifier)
              }) else { fail(); return }
        let name = provider.suggestedName ?? (type == .pdf ? "Shared PDF" : "Shared photo")
        provider.loadFileRepresentation(forTypeIdentifier:type.identifier) { [weak self] url, _ in
            guard let url, let size = try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize,
                  size > 0, size <= 32*1024*1024, let data = try? Data(contentsOf:url) else {
                DispatchQueue.main.async { self?.fail() }; return
            }
            DispatchQueue.main.async { self?.showDesk(data,name:name) }
        }
    }
    private func showDesk(_ data: Data,name: String) {
        let host = UIHostingController(rootView:PrintDesk(sharedFile:data,sharedName:name,finish:{ [weak self] in
            self?.extensionContext?.completeRequest(returningItems:nil)
        }))
        addChild(host); host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        view.addSubview(host.view); host.didMove(toParent:self)
    }
    private func fail() {
        extensionContext?.cancelRequest(withError:PrintError.message("Share one PDF or image up to 32 MB."))
    }
}
