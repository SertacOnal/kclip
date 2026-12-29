import Foundation
import KclipCore

final class RecordingTests {
    func testDefaultPauseResumeAndPersistence() {
        let suite="kclip-tests-recording-"+UUID().uuidString
        let defaults=UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        defaults.set(false,forKey:"captureEnabled") // upgrade from the old opt-in default
        let schedule=RecordingSchedule(defaults:defaults)
        let now=Date(timeIntervalSince1970:10000)
        XCTAssertTrue(schedule.isRecording(at:now))
        for duration:TimeInterval in [300,1800,3600] {
            schedule.pause(for:duration,now:now)
            XCTAssertEqual(schedule.isRecording(at:now),false)
            XCTAssertEqual(schedule.isRecording(at:now.addingTimeInterval(duration-1)),false)
            let relaunched=RecordingSchedule(defaults:defaults)
            XCTAssertEqual(relaunched.pausedUntil,now.addingTimeInterval(duration))
            XCTAssertEqual(relaunched.expire(at:now.addingTimeInterval(duration-1)),false)
            XCTAssertTrue(relaunched.expire(at:now.addingTimeInterval(duration)))
            XCTAssertTrue(relaunched.isRecording(at:now.addingTimeInterval(duration)))
            XCTAssertEqual(relaunched.expire(at:now.addingTimeInterval(duration+1)),false)
        }
        schedule.pause(for:300,now:now);schedule.pause(for:nil,now:now)
        let relaunched=RecordingSchedule(defaults:defaults)
        XCTAssertEqual(relaunched.pausedUntil,nil)
        XCTAssertEqual(relaunched.isRecording(at:now.addingTimeInterval(100000)),false)
        XCTAssertEqual(relaunched.expire(at:now.addingTimeInterval(100000)),false)
        relaunched.resume();XCTAssertTrue(relaunched.isRecording(at:now))
        schedule.pause(for:3600,now:now);schedule.resume()
        XCTAssertEqual(schedule.pausedUntil,nil)
        let gateSession=PrivacySession()
        gateSession.suspend()
        XCTAssertEqual(gateSession.canCapture(enabled:schedule.isRecording(at:now),available:false),false)
        gateSession.resume(available:true)
        enum Failure:Error { case blocked }
        gateSession.attempt {throw Failure.blocked}
        schedule.pause(for:300,now:now);schedule.expire(at:now.addingTimeInterval(301))
        XCTAssertEqual(gateSession.canCapture(enabled:schedule.isRecording(at:now.addingTimeInterval(301)),available:true),false)
        var gate=CaptureGate(initial:1)
        XCTAssertEqual(gate.shouldCapture(change:2,active:false,types:[],source:nil,exclusions:[]),false)
        gate.reset(3) // skip anything copied at the pause/resume boundary
        XCTAssertEqual(gate.shouldCapture(change:3,active:true,types:[],source:nil,exclusions:[]),false)
        XCTAssertTrue(gate.shouldCapture(change:4,active:true,types:[],source:nil,exclusions:[]))
    }
}
