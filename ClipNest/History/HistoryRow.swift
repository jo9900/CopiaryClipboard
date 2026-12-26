import SwiftUI

struct EntryActions {
    let copy: (HistoryEntry, TextTransform?) -> Void
    let togglePin: (HistoryEntry) -> Void
    let preview: (HistoryEntry) -> Void
    let openLink: (HistoryEntry) -> Void
    let remove: (HistoryEntry) -> Void
}

struct HistoryRow: View {
    let entry: HistoryEntry
    let number: Int
    let query: String
    let isSelected: Bool
    let actions: EntryActions
    @State private var isHovered = false

    var body: some View {
        Button { actions.copy(entry, nil) } label: {
            HStack(spacing: 10) {
                EntryIcon(entry: entry, isSelected: isSelected)
                Text(Self.highlight(query, in: entry.snippet(matching: query)))
                    .font(.system(size: 13))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                trailing.opacity(isHovered ? 0 : 1).frame(minWidth: 52, alignment: .trailing)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(background, in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.45) : .clear, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Copy \(entry.preview)")
        .accessibilityValue(Text(entry.kind.label))
        .accessibilityHint("Copies this entry and closes the history panel")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: Text(entry.isPinned ? LocalizedStringKey("Unpin") : "Pin")) { actions.togglePin(entry) }
        .accessibilityAction(named: Text("Preview")) { actions.preview(entry) }
        .accessibilityAction(named: Text("Delete Entry")) { actions.remove(entry) }
        .overlay(alignment: .trailing) {
            if isHovered { hoverActions.padding(.trailing, 6).accessibilityHidden(true) }
        }
        .onHover { isHovered = $0 }
        .contextMenu { menu }
    }

    private var trailing: some View {
        HStack(spacing: 6) {
            if entry.isPinned { Image(systemName: "pin.fill").font(.system(size: 10)) }
            if number <= 9 {
                Text(verbatim: "⌘\(number)").font(.system(size: 11).monospacedDigit())
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    private var hoverActions: some View {
        HStack(spacing: 0) {
            iconButton(entry.isPinned ? "pin.slash" : "pin", entry.isPinned ? "Unpin" : "Pin") { actions.togglePin(entry) }
            iconButton("trash", "Delete Entry") { actions.remove(entry) }
        }
    }

    private func iconButton(_ symbol: String, _ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12)).frame(width: 26, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(.secondary).help(title)
    }

    @ViewBuilder private var menu: some View {
        Button("Copy") { actions.copy(entry, nil) }
        Menu("Copy As") {
            ForEach(TextTransform.allCases, id: \.self) { transform in
                Button(transform.label) { actions.copy(entry, transform) }
            }
        }
        Divider()
        if entry.link != nil { Button("Open Link") { actions.openLink(entry) } }
        Button("Preview") { actions.preview(entry) }
        Button(entry.isPinned ? LocalizedStringKey("Unpin") : "Pin") { actions.togglePin(entry) }
        Divider()
        Button("Delete Entry", role: .destructive) { actions.remove(entry) }
    }

    private var background: Color {
        if isSelected { return Color.accentColor.opacity(0.12) }
        return Color.primary.opacity(isHovered ? 0.05 : 0)
    }

    static func highlight(_ query: String, in text: String) -> AttributedString {
        guard !query.isEmpty else { return AttributedString(text) }
        var result = AttributedString()
        var rest = text[...]
        while let match = rest.localizedStandardRange(of: query), !match.isEmpty {
            result += AttributedString(String(rest[..<match.lowerBound]))
            var found = AttributedString(String(rest[match]))
            found.backgroundColor = Color.accentColor.opacity(0.28)
            result += found
            rest = rest[match.upperBound...]
        }
        return result + AttributedString(String(rest))
    }
}

struct EntryIcon: View {
    let entry: HistoryEntry
    let isSelected: Bool

    var body: some View {
        Group {
            if let color = entry.color {
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(.sRGB, red: color[0], green: color[1], blue: color[2], opacity: color[3]))
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.2)) }
                    .frame(width: 18, height: 18)
            } else {
                Image(systemName: entry.kind == .link ? "link" : "doc.text")
                    .font(.system(size: 14))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
            }
        }
        .frame(width: 28, height: 28)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
        .help(entry.kind.label)
        .accessibilityHidden(true)
    }
}

extension HistoryEntry.Kind {
    var label: LocalizedStringKey {
        switch self {
        case .text: return "Text"
        case .link: return "Link"
        case .color: return "Color"
        }
    }
}

extension TextTransform {
    var label: LocalizedStringKey {
        switch self {
        case .trimmed: return "Trimmed Text"
        case .singleLine: return "Single Line"
        case .uppercase: return "UPPERCASE"
        case .lowercase: return "lowercase"
        }
    }
}
