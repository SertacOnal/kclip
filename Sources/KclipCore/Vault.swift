import Foundation
import CryptoKit

public enum VaultError: Error, LocalizedError {
    case invalidFile, unsafePath, tooLarge, unavailableKey
    public var errorDescription: String? {
        switch self {
        case .invalidFile: return "The vault could not be read or authenticated. The existing file has been preserved."
        case .unsafePath: return "The vault path is not a safe regular file or directory."
        case .tooLarge: return "The vault exceeds the safety size limit."
        case .unavailableKey: return "The vault key is unavailable. Your history has been preserved."
        }
    }
}
public struct Vault {
    public let url: URL
    private static let header = Data("KCLIP\u{00}v1\n".utf8)
    private static let maxBytes = 32 * 1024 * 1024
    public init(url: URL) { self.url = url }
    private func checkPath() throws {
        let fm = FileManager.default
        for path in [url.deletingLastPathComponent(),url] {
            if let attributes = try? fm.attributesOfItem(atPath:path.path) {
                let expected: FileAttributeType = path == url ? .typeRegular : .typeDirectory
                guard attributes[.type] as? FileAttributeType == expected else { throw VaultError.unsafePath }
            }
        }
    }
    public func load(key: SymmetricKey) throws -> [HistoryEntry] {
        try checkPath()
        guard FileManager.default.fileExists(atPath:url.path) else { return [] }
        let attributes = try FileManager.default.attributesOfItem(atPath:url.path)
        guard (attributes[.size] as? NSNumber)?.intValue ?? Int.max <= Self.maxBytes else { throw VaultError.tooLarge }
        let bytes = try Data(contentsOf:url)
        guard bytes.starts(with:Self.header), bytes.count >= Self.header.count + 28 else { throw VaultError.invalidFile }
        do {
            let box = try AES.GCM.SealedBox(combined:bytes.dropFirst(Self.header.count))
            let clear = try AES.GCM.open(box,using:key,authenticating:Self.header)
            let entries = try JSONDecoder().decode([HistoryEntry].self,from:clear)
            guard entries.count <= 1000, entries.allSatisfy({ $0.text.utf8.count <= 65536 }),
                  entries.reduce(0, { $0 + $1.text.utf8.count }) <= 4*1024*1024 else { throw VaultError.tooLarge }
            return entries
        } catch { throw VaultError.invalidFile }
    }
    public func save(_ entries: [HistoryEntry], key: SymmetricKey) throws {
        try checkPath()
        guard entries.count <= 1000, entries.allSatisfy({$0.text.utf8.count <= 65536}),
              entries.reduce(0,{$0 + $1.text.utf8.count}) <= 4*1024*1024 else { throw VaultError.tooLarge }
        let clear = try JSONEncoder().encode(entries)
        let sealed = try AES.GCM.seal(clear,using:key,authenticating:Self.header)
        guard let combined = sealed.combined else { throw VaultError.invalidFile }
        let bytes = Self.header + combined
        guard bytes.count <= Self.maxBytes else { throw VaultError.tooLarge }
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        try FileManager.default.setAttributes([.posixPermissions:0o700],ofItemAtPath:folder.path)
        try bytes.write(to:url,options:.atomic)
        try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
    }
}
