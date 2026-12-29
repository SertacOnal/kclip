import Foundation
import CryptoKit
import KclipCore
final class RepositoryTests {
    func testPersistentMutationsAndMissingKey() throws {
        try VaultTests().withVault { vault,key in
            let repo=HistoryRepository(vault:vault,key:{ _ in key })
            let first=HistoryEntry(text:"one"),second=HistoryEntry(text:"two")
            try repo.add(first);try repo.add(second)
            XCTAssertEqual(try repo.read().map(\.text),["two","one"])
            try repo.delete([first.id])
            XCTAssertEqual(try repo.read().map(\.text),["two"])
            guard FileManager.default.fileExists(atPath:vault.url.path) else { XCTAssertTrue(false);return }
            let before=try Data(contentsOf:vault.url)
            let denied=HistoryRepository(vault:vault,key:{ _ in throw VaultError.unavailableKey })
            XCTAssertThrowsError(try denied.add(HistoryEntry(text:"do not save")))
            XCTAssertEqual(try Data(contentsOf:vault.url),before)
            var requestedCreation=true
            let reopened=HistoryRepository(vault:vault,key:{ create in requestedCreation=create;return key })
            _ = try reopened.read()
            XCTAssertEqual(requestedCreation,false)
            var damaged=before;damaged[damaged.count-1] ^= 1
            try damaged.write(to:vault.url)
            XCTAssertThrowsError(try repo.add(HistoryEntry(text:"do not overwrite")))
            XCTAssertThrowsError(try repo.clear())
            XCTAssertEqual(try Data(contentsOf:vault.url),damaged)
            try before.write(to:vault.url)
            try repo.clear();XCTAssertEqual(try repo.read(),[])
        }
    }
}
