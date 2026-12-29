import Foundation
public struct HistoryEntry: Codable, Identifiable, Equatable {
    public let id: UUID
    public let text: String
    public let date: Date
    public let source: String?
    public init(id: UUID = UUID(), text: String, date: Date = Date(), source: String? = nil) {
        self.id = id; self.text = text; self.date = date; self.source = source
    }
}
public struct HistoryPolicy {
    public var maxCount = 100
    public var maxEntryBytes = 64 * 1024
    public var maxTotalBytes = 4 * 1024 * 1024
    public var maxAge: TimeInterval = 7 * 86400
    public init() {}
}
public enum History {
    public static func prune(_ entries: [HistoryEntry], policy: HistoryPolicy, now: Date) -> [HistoryEntry] {
        var seen = Set<String>()
        var ids = Set<UUID>()
        var total = 0
        var result: [HistoryEntry] = []
        for e in entries {
            let size = e.text.utf8.count
            guard result.count < max(0, policy.maxCount), size <= policy.maxEntryBytes,
                  now.timeIntervalSince(e.date) <= policy.maxAge,
                  !e.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !seen.contains(e.text), !ids.contains(e.id),
                  total + size <= policy.maxTotalBytes else { continue }
            seen.insert(e.text); ids.insert(e.id); total += size; result.append(e)
        }
        return result
    }
    public static func adding(_ entry: HistoryEntry, to entries: [HistoryEntry], policy: HistoryPolicy, now: Date) -> [HistoryEntry] {
        guard entry.text.utf8.count <= policy.maxEntryBytes,
              !entry.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return prune(entries,policy:policy,now:now) }
        let old = entries.first { $0.text == entry.text }
        let new = HistoryEntry(id: old?.id ?? entry.id,text:entry.text,date:entry.date,source:entry.source)
        return prune([new] + entries.filter { $0.text != entry.text },policy:policy,now:now)
    }
    public static func deleting(_ ids: Set<UUID>, from entries: [HistoryEntry]) -> [HistoryEntry] {
        entries.filter { !ids.contains($0.id) }
    }
}
