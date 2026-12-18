import SwiftUI

enum PastelTheme {
    static let accent = Color(red: 0.388, green: 0.333, blue: 0.863)
    static let lavender = Color(red: 0.914, green: 0.910, blue: 1)
}

struct PrintConfirmationSheet: View {
    let printer: String
    let document: String
    let paper: String
    let copies: Int
    let pages: Int
    let unencrypted: Bool
    let submit: () -> Void
    let cancel: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label("Confirm printing", systemImage: "printer.fill").font(.title2.bold())
            VStack(spacing: 12) {
                LabeledContent("Printer", value: printer)
                LabeledContent("Document", value: document)
                LabeledContent("Paper", value: paper)
                LabeledContent("Copies", value: String(copies))
                LabeledContent("Total pages", value: String(pages))
            }.font(.subheadline).padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            if unencrypted {
                Label("This connection is unencrypted. Use only on a trusted local network.", systemImage: "lock.open")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Button(action: submit) {
                Text("Print \(pages) \(pages == 1 ? "page" : "pages")").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large)
            Button("Cancel", action: cancel).frame(maxWidth: .infinity)
        }.padding(24).tint(PastelTheme.accent)
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }
}
