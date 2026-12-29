import Foundation
import KclipCore

final class HistoryTests {
    let now = Date(timeIntervalSince1970: 1_000_000)
    func testDuplicatesMoveToFrontAndRetainIdentity() {
        let first = HistoryEntry(text:"same",date:now)
        let result = History.adding(HistoryEntry(text:"same",date:now.addingTimeInterval(1)), to:[HistoryEntry(text:"other",date:now),first],policy:HistoryPolicy(),now:now.addingTimeInterval(1))
        XCTAssertEqual(result.map(\.text),["same","other"])
        XCTAssertEqual(result.first?.id,first.id)
    }
    func testLimitsAndExpiry() {
        var p = HistoryPolicy();p.maxCount=2;p.maxTotalBytes=6;p.maxEntryBytes=4;p.maxAge=60
        let entries=[HistoryEntry(text:"abc",date:now),HistoryEntry(text:"def",date:now),HistoryEntry(text:"x",date:now),HistoryEntry(text:"old",date:now.addingTimeInterval(-61))]
        XCTAssertEqual(History.prune(entries,policy:p,now:now).map(\.text),["abc","def"])
        XCTAssertEqual(History.prune([entries.last!],policy:p,now:now),[])
        XCTAssertEqual(History.adding(HistoryEntry(text:"😀😀",date:now),to:[],policy:p,now:now),[])
        XCTAssertEqual(History.adding(HistoryEntry(text:"  \n",date:now),to:[],policy:p,now:now),[])
    }
    func testDeleteOnlyExplicitIDs() {
        let entries=(1...4).map { HistoryEntry(text:"item \($0)",date:now) }
        XCTAssertEqual(History.deleting([entries[1].id,entries[3].id],from:entries),[entries[0],entries[2]])
        XCTAssertEqual(History.deleting(Set(entries.map(\.id)),from:entries),[])
    }
}
