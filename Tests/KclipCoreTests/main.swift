import Foundation
var failures = 0
var checks = 0
func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: T, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    checks += 1
    do { if try a() != b { failures += 1; print("FAIL \(file):\(line) \(message)") } }
    catch { failures += 1; print("FAIL \(file):\(line) unexpected error") }
}
func XCTAssertEqual(_ a: @autoclosure () throws -> Double, _ b: Double, accuracy: Double, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    checks += 1
    do { if abs(try a() - b) > accuracy { failures += 1; print("FAIL \(file):\(line) \(message)") } }
    catch { failures += 1; print("FAIL \(file):\(line) unexpected error") }
}
func XCTAssertThrowsError<T>(_ a: @autoclosure () throws -> T, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    checks += 1
    do { _ = try a(); failures += 1; print("FAIL \(file):\(line) expected rejection: \(message.prefix(30))") } catch {}
}
func XCTAssertTrue(_ condition: @autoclosure () throws -> Bool, file: StaticString = #file, line: UInt = #line) { XCTAssertEqual(try condition(),true,file:file,line:line) }
try CalculatorTests().testArithmetic()
CalculatorTests().testRejectsInvalidAndUnboundedInput()
HistoryTests().testDuplicatesMoveToFrontAndRetainIdentity()
HistoryTests().testLimitsAndExpiry()
HistoryTests().testDeleteOnlyExplicitIDs()
try VaultTests().testEncryptedRoundTripAndDeletion()
try VaultTests().testWrongKeyAndCorruptionRejected()
try VaultTests().testRefusesSymlinkAndFailedSave()
PolicyTests().testCaptureGate()
PolicyTests().testShortcutsRequireIntentionalModifier()
try RepositoryTests().testPersistentMutationsAndMissingKey()
SessionTests().testFallbackLossPurgesEvenWhenPausedOrFailed()
try SessionTests().testReadDoesNotDismissRealWriteFailure()
print("\(checks) checks, \(failures) failures")
exit(failures == 0 ? 0 : 1)
