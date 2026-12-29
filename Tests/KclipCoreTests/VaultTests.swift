import Foundation
import CryptoKit
import KclipCore
final class VaultTests {
    func withVault(_ body: (Vault, SymmetricKey) throws -> Void) throws {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("kclip-tests-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        try body(Vault(url:folder.appendingPathComponent("history.kcv")),SymmetricKey(size:.bits256))
    }
    func testEncryptedRoundTripAndDeletion() throws {
        try withVault { vault,key in
            let entries=[HistoryEntry(text:"SYNTHETIC_PRIVATE_MARKER_123"),HistoryEntry(text:"other")]
            try vault.save(entries,key:key)
            XCTAssertEqual(try vault.load(key:key),entries)
            guard FileManager.default.fileExists(atPath:vault.url.path) else { XCTAssertTrue(false); return }
            let bytes=try Data(contentsOf:vault.url)
            XCTAssertTrue(bytes.range(of:Data(entries[0].text.utf8)) == nil)
            let attrs=try FileManager.default.attributesOfItem(atPath:vault.url.path)
            XCTAssertEqual((attrs[.posixPermissions] as? NSNumber)?.intValue,0o600)
            try vault.save(History.deleting([entries[0].id],from:entries),key:key)
            XCTAssertEqual(try Vault(url:vault.url).load(key:key),[entries[1]])
            try vault.save([],key:key)
            XCTAssertEqual(try vault.load(key:key),[])
        }
    }
    func testWrongKeyAndCorruptionRejected() throws {
        try withVault { vault,key in
            try vault.save([HistoryEntry(text:"sample")],key:key)
            XCTAssertThrowsError(try vault.load(key:SymmetricKey(size:.bits256)))
            guard FileManager.default.fileExists(atPath:vault.url.path) else { XCTAssertTrue(false); return }
            let original=try Data(contentsOf:vault.url)
            var tampered=original;tampered[tampered.count-1] ^= 1
            try tampered.write(to:vault.url)
            XCTAssertThrowsError(try vault.load(key:key))
            var header=original;header[0] ^= 1
            try header.write(to:vault.url)
            XCTAssertThrowsError(try vault.load(key:key))
            try Data([1,2,3]).write(to:vault.url)
            XCTAssertThrowsError(try vault.load(key:key))
        }
    }
    func testRefusesSymlinkAndFailedSave() throws {
        try withVault { vault,key in
            try FileManager.default.createDirectory(at:vault.url.deletingLastPathComponent(),withIntermediateDirectories:true)
            try FileManager.default.createSymbolicLink(at:vault.url,withDestinationURL:URL(fileURLWithPath:"/dev/null"))
            XCTAssertThrowsError(try vault.save([],key:key))
            XCTAssertThrowsError(try vault.load(key:key))
        }
    }
}
