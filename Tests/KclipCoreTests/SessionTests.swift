import Foundation
import CryptoKit
import KclipCore
final class SessionTests {
    func testFallbackLossPurgesEvenWhenPausedOrFailed() {
        let session=PrivacySession()
        var displayed=["synthetic visible record"]
        session.onLock={ displayed=[] }
        XCTAssertEqual(session.canCapture(enabled:false,available:false),false)
        XCTAssertEqual(displayed,[])
        XCTAssertEqual(session.locked,true)
        session.resume(available:true);displayed=["synthetic record"]
        session.attempt { throw VaultError.unavailableKey }
        XCTAssertEqual(session.canCapture(enabled:true,available:false),false)
        XCTAssertEqual(displayed,[])
        XCTAssertEqual(session.locked,true)
    }
    func testReadDoesNotDismissRealWriteFailure() throws {
        try VaultTests().withVault { vault,key in
            let original=[HistoryEntry(text:"original")]
            try vault.save(original,key:key)
            let folder=vault.url.deletingLastPathComponent()
            // A user-immutable test directory is readable but refuses actual writes.
            try FileManager.default.setAttributes([.immutable:true],ofItemAtPath:folder.path)
            defer { try? FileManager.default.setAttributes([.immutable:false],ofItemAtPath:folder.path) }
            let session=PrivacySession()
            let repo=HistoryRepository(vault:vault,key:{ _ in key })
            XCTAssertEqual(session.attempt { try repo.add(HistoryEntry(text:"unsaved")) },false)
            XCTAssertTrue(session.failure != nil)
            XCTAssertEqual(session.attempt { XCTAssertEqual(try repo.read(),original) },true)
            XCTAssertTrue(session.failure != nil)
            XCTAssertEqual(session.canCapture(enabled:true,available:true),false)
            try FileManager.default.setAttributes([.immutable:false],ofItemAtPath:folder.path)
            XCTAssertEqual(session.retry { try vault.save(try vault.load(key:key),key:key) },true)
            XCTAssertTrue(session.failure == nil)
            XCTAssertEqual(session.canCapture(enabled:true,available:true),true)
        }
    }
}
