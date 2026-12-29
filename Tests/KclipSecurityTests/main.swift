import AppKit
import Security
import KclipPlatform
import KclipPasteProtocol

func require(_ value:Bool,_ message:String) {
    guard value else { print("FAIL: " + message);exit(1) }
}
final class ReplaySpy:ReplayPasteboard {
    var options:NSPasteboard.ContentsOptions=[]
    var calls:[String]=[]
    var markerOK=true
    var textOK=true
    func prepareForNewContents(with options:NSPasteboard.ContentsOptions)->Int { self.options=options;calls.append("prepare");return 1 }
    func setData(_ data:Data?,forType type:NSPasteboard.PasteboardType)->Bool { calls.append(type.rawValue);return markerOK }
    func setString(_ string:String,forType type:NSPasteboard.PasteboardType)->Bool { calls.append("text");return textOK }
}
if CommandLine.arguments.contains("--replay") {
    let spy=ReplaySpy()
    require(ClipboardReplay.write("SYNTHETIC_REPLAY",to:spy),"replay succeeds")
    require(spy.options == .currentHostOnly,"history replay must remain on this host")
    require(spy.calls == ["prepare",ClipboardReplay.transientType.rawValue,"text"],"mark replay before publishing text without clearing host-only option")
    let denied=ReplaySpy();denied.markerOK=false
    require(!ClipboardReplay.write("SYNTHETIC_REPLAY",to:denied) && !denied.calls.contains("text"),"marker failure must not publish text")
    let failed=ReplaySpy();failed.textOK=false
    require(!ClipboardReplay.write("SYNTHETIC_REPLAY",to:failed),"report text publication failure")
    let board=NSPasteboard.withUniqueName();defer {board.releaseGlobally()}
    let monitor=ClipboardMonitor(board:board);var captures=0
    monitor.active={true};monitor.onText={_,_ in captures+=1}
    board.clearContents();board.setString("OLD_SYNTHETIC",forType:.string)
    require(ClipboardReplay.write("SYNTHETIC_REPLAY",to:board),"named pasteboard replay succeeds")
    require(board.string(forType:.string) == "SYNTHETIC_REPLAY","named board returns selected text")
    require(board.types?.contains(ClipboardReplay.transientType) == true,"transient marker present")
    monitor.poll();require(captures == 0,"replayed text is not recaptured")
    print("PASS: host-only replay policy, failure handling and real named-pasteboard transient exclusion")
    exit(0)
}

@objc protocol IdentityProbe { func ping(withReply reply:@escaping (String)->Void) }
final class Probe:NSObject,IdentityProbe {
    var calls=0
    func ping(withReply reply:@escaping (String)->Void) { calls+=1;reply("synthetic pong") }
}
final class Listener:NSObject,NSXPCListenerDelegate {
    let probe=Probe()
    var connections:[NSXPCConnection]=[]
    let wrongTeam:Bool
    init(wrongTeam:Bool) { self.wrongTeam=wrongTeam }
    func listener(_ listener:NSXPCListener,shouldAcceptNewConnection connection:NSXPCConnection)->Bool {
        if wrongTeam {
            connection.setCodeSigningRequirement(PastePeerIdentity.hostRequirement.replacingOccurrences(of:PastePeerIdentity.team,with:"AAAAAAAAAA"))
        } else { PastePeerIdentity.constrainHost(connection) }
        connection.exportedInterface=NSXPCInterface(with:IdentityProbe.self)
        connection.exportedObject=probe;connections.append(connection);connection.resume();return true
    }
}
let expected=CommandLine.arguments.contains("--accept")
let wrongTeam=CommandLine.arguments.contains("--wrong-team")
var ownCode:SecCode?
require(SecCodeCopySelf([],&ownCode) == errSecSuccess,"obtain own signing identity")
if !wrongTeam { require(PastePeerIdentity.acceptsHost(ownCode!) == expected,"production signing identity check") }
let listener=NSXPCListener.anonymous()
let delegate=Listener(wrongTeam:wrongTeam);listener.delegate=delegate;listener.resume()
let connection=NSXPCConnection(listenerEndpoint:listener.endpoint)
connection.remoteObjectInterface=NSXPCInterface(with:IdentityProbe.self)
var rejected=false;var replied=false
connection.invalidationHandler={DispatchQueue.main.async {rejected=true}}
connection.resume()
let proxy=connection.remoteObjectProxyWithErrorHandler { _ in DispatchQueue.main.async {rejected=true} } as! IdentityProbe
proxy.ping { value in DispatchQueue.main.async {replied = value == "synthetic pong"} }
let until=Date().addingTimeInterval(5)
while !replied && !rejected && Date()<until {RunLoop.current.run(until:Date().addingTimeInterval(0.02))}
require(expected ? replied : (rejected && !replied && delegate.probe.calls == 0),"connection-bound peer requirement")
connection.invalidate();delegate.connections.forEach {$0.invalidate()};listener.invalidate()
print("PASS: production peer identity " + (expected ? "accepted" : "rejected") + (wrongTeam ? " with wrong expected team" : ""))
