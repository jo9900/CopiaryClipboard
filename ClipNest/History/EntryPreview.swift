import AppKit
import SwiftUI

/// The full text of one clip, with its original line breaks and spacing.
struct EntryPreview: View {
    let entry: HistoryEntry
    let actions: EntryActions
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button(action: close) { Label("Back to List", systemImage: "chevron.backward") }
                    .buttonStyle(.plain).foregroundStyle(Color.accentColor)
                Spacer()
                if entry.link != nil {
                    Button("Open Link") { actions.openLink(entry) }.help(Text(verbatim: "⌘O"))
                }
            }
            .font(.system(size: 12)).frame(height: 24)
            .padding(.horizontal, 20).padding(.bottom, 8)
            ReadOnlyText(text: entry.text)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.12)) }
                .padding(.horizontal, 20)
            HStack(spacing: 14) {
                EntryIcon(entry: entry, isSelected: false)
                Text(entry.kind.label)
                Spacer()
                TextStatistics(text: entry.text).equatable()
            }
            .font(.system(size: 11)).foregroundStyle(.secondary)
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
    }
}

/// Equatable so counting a large clip is not repeated on unrelated updates.
private struct TextStatistics: View, Equatable {
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Text("Characters: \(text.count)")
            Text("Words: \(words)")
            Text("Lines: \(text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).count)")
        }
    }

    /// Uses language rules, because many languages do not put spaces between words.
    private var words: Int {
        var count = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in count += 1 }
        return count
    }
}

/// AppKit text handles clips up to the 1 MiB limit and allows selecting a part to copy.
private struct ReadOnlyText: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.autohidesScrollers = true
        if let view = scroll.documentView as? NSTextView {
            view.isEditable = false
            view.isRichText = false
            view.drawsBackground = false
            view.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
            view.textColor = .labelColor
            view.textContainerInset = NSSize(width: 6, height: 10)
            view.setAccessibilityLabel(String(localized: "Preview"))
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NSTextView, view.string != text else { return }
        view.string = text
        view.scrollToBeginningOfDocument(nil)
    }
}
