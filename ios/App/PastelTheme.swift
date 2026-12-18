import SwiftUI
import UIKit

enum PastelTheme {
    static let accent = Color(red: 0.388, green: 0.333, blue: 0.863)
    static let lavender = Color(red: 0.914, green: 0.910, blue: 1)
    static let background = Color(uiColor: UIColor { traits in traits.userInterfaceStyle == .dark ? UIColor(red: 0.10, green: 0.09, blue: 0.14, alpha: 1) : UIColor(red: 0.969, green: 0.973, blue: 0.988, alpha: 1) })
    static let mint = Color(red: 0.88, green: 0.95, blue: 0.91)
    static let blue = Color(red: 0.88, green: 0.95, blue: 1)
    static let peach = Color(red: 1, green: 0.92, blue: 0.86)
    static let pink = Color(red: 0.99, green: 0.89, blue: 0.93)
}

struct PrintConfirmationSheet: View {
    let printer: String
    let document: String
    let paper: String
    let copies: Int
    let pages: Int
    let unencrypted: Bool
    let driver: String
    let uncertainPreviousJob: Bool
    let submit: () -> Void
    let cancel: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label("Confirm printing", systemImage: "printer.fill").font(.title2.bold())
            VStack(spacing: 12) {
                LabeledContent("Printer", value: printer)
                LabeledContent("Document", value: document)
                LabeledContent("Paper", value: paper)
                LabeledContent("Printer language", value: driver)
                LabeledContent("Copies", value: String(copies))
                LabeledContent("Total pages", value: String(pages))
            }.font(.subheadline).padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            if uncertainPreviousJob {
                Label("Previous delivery was uncertain. Check the printer queue before sending again.", systemImage: "exclamationmark.triangle")
                    .font(.footnote).foregroundStyle(.secondary)
            }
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

struct PastelToolTile: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let symbol: String
    let colour: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: symbol).font(.title2.weight(.medium)).foregroundStyle(scheme == .dark ? Color.white : PastelTheme.accent)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .padding(12)
        .background(scheme == .dark ? PastelTheme.accent.opacity(0.23) : colour, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}
