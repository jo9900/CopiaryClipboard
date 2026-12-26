import Combine
import Foundation

@MainActor
final class HistorySelection: ObservableObject {
    @Published var query = "" {
        didSet { selectedID = nil }
    }
    @Published var selectedID: UUID?
    @Published var isPreviewing = false

    var searchText: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    func reset() {
        query = ""
        isPreviewing = false
    }

    func results(in entries: [HistoryEntry]) -> [HistoryEntry] {
        let query = searchText
        return query.isEmpty ? entries : entries.filter { $0.text.localizedStandardContains(query) }
    }

    func selected(in entries: [HistoryEntry]) -> HistoryEntry? {
        selected(among: results(in: entries))
    }

    /// Without a choice, starts at the newest copy instead of the pinned entries above it.
    func selected(among results: [HistoryEntry]) -> HistoryEntry? {
        if let chosen = results.first(where: { $0.id == selectedID }) { return chosen }
        return (searchText.isEmpty ? results.first { !$0.isPinned } : nil) ?? results.first
    }

    func move(_ offset: Int, in entries: [HistoryEntry]) {
        let results = results(in: entries)
        guard let current = selected(among: results),
              let index = results.firstIndex(where: { $0.id == current.id }) else { return }
        selectedID = results[min(max(index + offset, 0), results.count - 1)].id
    }

    /// Call before deleting an entry to keep the selection at the same place in the list.
    func prepareToRemove(_ id: UUID, in entries: [HistoryEntry]) {
        let results = results(in: entries)
        guard selected(among: results)?.id == id, let index = results.firstIndex(where: { $0.id == id }) else { return }
        let next = index + 1 < results.count ? index + 1 : index - 1
        selectedID = results.indices.contains(next) ? results[next].id : nil
    }
}
