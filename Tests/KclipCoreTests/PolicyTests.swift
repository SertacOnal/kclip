import Foundation
import KclipCore
final class PolicyTests {
    func testCaptureGate() {
        var gate=CaptureGate(initial:10)
        XCTAssertEqual(gate.shouldCapture(change:10,active:true,types:[],source:nil,exclusions:[]),false)
        XCTAssertEqual(gate.shouldCapture(change:11,active:false,types:[],source:nil,exclusions:[]),false)
        XCTAssertEqual(gate.shouldCapture(change:11,active:true,types:[],source:nil,exclusions:[]),false)
        XCTAssertEqual(gate.shouldCapture(change:12,active:true,types:["org.nspasteboard.ConcealedType"],source:nil,exclusions:[]),false)
        XCTAssertEqual(gate.shouldCapture(change:13,active:true,types:[],source:"password.manager",exclusions:["password.manager"]),false)
        XCTAssertEqual(gate.shouldCapture(change:14,active:true,types:[],source:"editor",exclusions:[]),true)
        gate.reset(20)
        XCTAssertEqual(gate.shouldCapture(change:20,active:true,types:[],source:nil,exclusions:[]),false)
    }
    func testShortcutsRequireIntentionalModifier() {
        XCTAssertEqual(ShortcutPolicy.valid(keyCode:49,modifiers:2048),true) // option-space
        XCTAssertEqual(ShortcutPolicy.valid(keyCode:9,modifiers:256|512),true) // Command-Shift-V
        XCTAssertEqual(ShortcutPolicy.valid(keyCode:0,modifiers:0),false)
        XCTAssertEqual(ShortcutPolicy.valid(keyCode:0,modifiers:512),false) // shift only
        XCTAssertEqual(ShortcutPolicy.valid(keyCode:999,modifiers:2048),false)
        XCTAssertEqual(ShortcutPolicy.valid(keyCode:8,modifiers:256),false) // Command-C
    }
}
