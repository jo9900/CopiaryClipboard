import SwiftUI

struct HistoryPanelView: View {
    @ObservedObject var store: HistoryStore
    @ObservedObject var monitor: ClipboardMonitor
    @ObservedObject var selection: HistorySelection
    let shortcutAvailable: Bool
    let actions: EntryActions
    /// Receives whether pinned entries are kept.
    let clear: (Bool) -> Void
    let settings: () -> Void
    let dismiss: () -> Void
    @FocusState private var searchFocused: Bool
    @FocusState private var startFocused: Bool

    private let layoutDirection: LayoutDirection = Locale.Language(
        identifier: Bundle.main.preferredLocalizations.first ?? "en"
    ).characterDirection == .rightToLeft ? .rightToLeft : .leftToRight

    var body: some View {
        // Searching large clips is the costly part, so filter once per update.
        let results = selection.results(in: store.entries)
        let selected = selection.selected(among: results)
        VStack(spacing: 0) {
            if monitor.hasStarted {
                HStack(spacing: 8) {
                    search
                    windowButtons
                }
                .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 12)
                if monitor.isPaused && !store.entries.isEmpty {
                    pausedBanner.padding(.horizontal, 20).padding(.bottom, 8)
                }
            } else {
                header.padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 16)
            }
            if let issue = store.storageIssue ?? monitor.copyIssue ?? monitor.accessIssue {
                Text(issue)
                    .font(.system(size: 12))
                    .foregroundStyle(.primary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal, 20).padding(.bottom, 8)
            }
            if !monitor.hasStarted {
                emptyState(symbol: "square.on.square", title: "A little room for your copies.",
                           detail: "Keep your last 20 text clips and links on this Mac.\nChoose one whenever you need it again.") {
                    Button("Start Saving History") { monitor.enable(); searchFocused = true }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                        .keyboardShortcut(.defaultAction).focused($startFocused)
                }
            } else if store.entries.isEmpty {
                emptyState(symbol: monitor.isPaused ? "pause.circle" : "doc.on.clipboard",
                           title: monitor.isPaused ? "History is paused." : "Your next copy starts here.",
                           detail: monitor.isPaused ? "Resume to save new text and links." : "Copy some text or a link in any app.\nIt will be waiting right here.") {
                    if monitor.isPaused { Button("Resume Recording") { monitor.togglePause() } }
                }
            } else if results.isEmpty {
                emptyState(symbol: "magnifyingglass", title: "No matching clips.",
                           detail: "Try a different word or clear your search.") {
                    Button("Clear Search") { selection.query = ""; searchFocused = true }
                }
            } else if selection.isPreviewing, let selected {
                EntryPreview(entry: selected, actions: actions) { selection.isPreviewing = false }
            } else {
                historyList(results, selected: selected)
            }
            Divider()
            footer(selected).padding(.horizontal, 20).padding(.vertical, 12)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.layoutDirection, layoutDirection)
        .ignoresSafeArea(edges: .top)
        .onAppear { DispatchQueue.main.async { if monitor.hasStarted { searchFocused = true } else { startFocused = true } } }
        .onExitCommand(perform: dismiss)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable().frame(width: 36, height: 36).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "Copiary Clipboard").font(.system(size: 18, weight: .semibold))
                Text("A home for your last 20 copies")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            windowButtons
        }
    }

    private var windowButtons: some View {
        HStack(spacing: 2) {
            Button(action: settings) {
                Image(systemName: "gearshape").frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .help("Settings").accessibilityLabel("Settings")
            Button(action: dismiss) {
                Image(systemName: "xmark").frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .help("Close (Esc)").accessibilityLabel("Close history")
        }
        .buttonStyle(.plain).foregroundStyle(.secondary)
    }

    private var pausedBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "pause.circle.fill").foregroundStyle(.orange).accessibilityHidden(true)
            Text("Recording paused")
            Spacer()
            Button("Resume Recording") { monitor.togglePause() }.controlSize(.small)
        }
        .font(.system(size: 12))
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("Search your clipboard", text: $selection.query)
                .textFieldStyle(.plain).focused($searchFocused)
                // In a right-to-left environment the field ignores its alignment, so align it in a left-to-right one.
                .multilineTextAlignment(layoutDirection == .rightToLeft ? .trailing : .leading)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel("Search clipboard history")
                .onSubmit { if let entry = selection.selected(in: store.entries) { actions.copy(entry, nil) } }
            Text("\(store.recent.count)/20").font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 11).padding(.vertical, 9)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.12)) }
    }

    private func historyList(_ results: [HistoryEntry], selected: HistoryEntry?) -> some View {
        let pinnedCount = results.prefix { $0.isPinned }.count
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, entry in
                        VStack(alignment: .leading, spacing: 2) {
                            if pinnedCount > 0, index == 0 { sectionTitle("Pinned") }
                            if pinnedCount > 0, index == pinnedCount { sectionTitle("Recent").padding(.top, 8) }
                            HistoryRow(entry: entry, number: index + 1, query: selection.searchText,
                                       isSelected: selected?.id == entry.id, actions: actions)
                        }
                        .id(entry.id)
                    }
                }
                .padding(.horizontal, 12).padding(.bottom, 10)
            }
            .onAppear { if let id = selected?.id { proxy.scrollTo(id) } }
            // Runs after the update; the publisher fires before it, which left new rows with the old selection.
            .onChange(of: selection.selectedID) { id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.horizontal, 10).padding(.vertical, 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func footer(_ selected: HistoryEntry?) -> some View {
        HStack(spacing: 14) {
            if !shortcutAvailable {
                Text("Open from the menu bar · shortcut unavailable")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            } else if let selected {
                command("↩", "Copy") { actions.copy(selected, nil) }
                command("⌘P", selected.isPinned ? "Unpin" : "Pin") { actions.togglePin(selected) }
                if !selection.isPreviewing { command("⌘Y", "Preview") { actions.preview(selected) } }
            }
            Spacer(minLength: 4)
            clearControl
        }
        .lineLimit(1)
        .frame(minHeight: 18)
    }

    private func command(_ keys: String, _ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(verbatim: keys).foregroundStyle(.secondary).environment(\.layoutDirection, .leftToRight)
                Text(title)
            }
            .font(.system(size: 11)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Clears at once, as before, unless there are pinned entries to decide about.
    @ViewBuilder private var clearControl: some View {
        let label = Label("Clear All", systemImage: "trash").font(.system(size: 11))
        if store.pinned.isEmpty {
            Button { clear(false) } label: { label }
                .buttonStyle(.plain)
                .disabled(store.entries.isEmpty && store.storageIssue == nil)
                .accessibilityLabel("Clear all clipboard history")
        } else {
            Menu {
                Button("Clear Unpinned") { clear(true) }.disabled(store.recent.isEmpty)
                Button("Clear Everything", role: .destructive) { clear(false) }
            } label: {
                HStack(spacing: 4) {
                    label
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 8)).accessibilityHidden(true)
                }
            }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel("Clear all clipboard history")
        }
    }

    private func emptyState<Actions: View>(symbol: String, title: LocalizedStringKey, detail: LocalizedStringKey,
                                           @ViewBuilder actions: () -> Actions) -> some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: symbol).font(.system(size: 34, weight: .light)).foregroundStyle(Color.accentColor)
            Text(title).font(.system(size: 17, weight: .semibold)).multilineTextAlignment(.center)
            Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            actions().padding(.top, 5)
            Spacer()
            Text("Saved locally. No account. No cloud.")
                .font(.system(size: 10)).foregroundStyle(.secondary).padding(.bottom, 20)
        }.frame(maxWidth: .infinity).padding(.horizontal, 20)
    }
}
