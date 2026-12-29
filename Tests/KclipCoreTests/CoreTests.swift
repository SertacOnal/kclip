import Foundation
import KclipCore

final class CalculatorTests {
    func testArithmetic() throws {
        for (input, expected) in [("2+3*4",14.0),("(2+3)*4",20),("-2*-3",6),("125 * 1,20",150),("200*20%",40),("2--3",5),(".5 + 0,25",0.75),("10/4",2.5)] {
            XCTAssertEqual(try Calculator.evaluate(input), expected, accuracy: 0.000001, input)
        }
    }
    func testRejectsInvalidAndUnboundedInput() {
        for input in ["", "1/0", "1abc", "2 3", "2(3)", "1,2.3", "()", "1+", "system(1)", String(repeating:"(",count:80)+"1"+String(repeating:")",count:80),String(repeating:"9",count:2049)] {
            XCTAssertThrowsError(try Calculator.evaluate(input), input)
        }
    }
}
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
