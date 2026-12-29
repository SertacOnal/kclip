import Foundation
import CryptoKit
public final class HistoryRepository {
    public let vault: Vault
    public var policy: HistoryPolicy
    private let key: (Bool) throws -> SymmetricKey
    public init(vault: Vault, policy: HistoryPolicy = HistoryPolicy(), key: @escaping (Bool) throws -> SymmetricKey) { self.vault=vault;self.policy=policy;self.key=key }
    public func read(now: Date = Date()) throws -> [HistoryEntry] {
        let k = try key(!FileManager.default.fileExists(atPath:vault.url.path))
        let entries = try vault.load(key:k)
        let pruned = History.prune(entries,policy:policy,now:now)
        if entries != pruned { try vault.save(pruned,key:k) }
        return pruned
    }
    private func mutate(now: Date, _ transform: ([HistoryEntry]) -> [HistoryEntry]) throws {
        let k = try key(!FileManager.default.fileExists(atPath:vault.url.path))
        let current = try vault.load(key:k)
        let next = transform(History.prune(current,policy:policy,now:now))
        try vault.save(next,key:k)
    }
    public func add(_ entry: HistoryEntry, now: Date = Date()) throws {
        try mutate(now:now) { History.adding(entry,to:$0,policy:policy,now:now) }
    }
    public func delete(_ ids: Set<UUID>, now: Date = Date()) throws {
        try mutate(now:now) { History.deleting(ids,from:$0) }
    }
    public func clear() throws { try mutate(now:Date()) { _ in [] } }
}
