import Foundation
import CryptoKit
import KclipCore
import KclipPlatform
import KclipPasteProtocol
import Darwin
import AppKit
import Carbon

final class DiagnosticPasteClient:NSObject,PasteClientProtocol {
    var allowed=false
    var responds=true
    func validateSession(withReply reply:@escaping (Bool)->Void) {
        DispatchQueue.main.async {if self.responds {reply(self.allowed)}}
    }
}
// Separate diagnostic executable: synthetic values only; never reads the general pasteboard.
let keychain=KeychainKey(service:"local.kclip.diagnostics."+UUID().uuidString)
let folder=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("kclip-diagnostics-"+UUID().uuidString)
defer { try? keychain.remove(); try? FileManager.default.removeItem(at:folder) }
do {
    let key=try keychain.load(createIfMissing:true)
    let otherKeychain=KeychainKey(service:"local.kclip.diagnostics."+UUID().uuidString)
    defer {try? otherKeychain.remove()}
    let otherKey=try otherKeychain.load(createIfMissing:true)
    guard key.withUnsafeBytes({Data($0)}) != otherKey.withUnsafeBytes({Data($0)}) else {throw VaultError.invalidFile}
    print("PASS: independent local vault identities generate different keys")
    let reloaded=try keychain.load(createIfMissing:false,allowInteraction:false)
    let vault=Vault(url:folder.appendingPathComponent("sample.kcv"))
    let entries=[HistoryEntry(text:"KCLIP_SYNTHETIC_TEST_ONLY")]
    try vault.save(entries,key:key)
    guard try vault.load(key:reloaded)==entries else { throw VaultError.invalidFile }
    print("PASS: sandboxed login Keychain and encrypted persistence")
    let board=NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let monitor=ClipboardMonitor(board:board)
    var captured:[String]=[]
    monitor.active={ true };monitor.onText={ text,_ in captured.append(text) }
    board.clearContents();board.setString("SYNTHETIC_CAPTURE",forType:.string);monitor.poll();monitor.poll()
    guard captured == ["SYNTHETIC_CAPTURE"] else { print("FAIL: capture count=\(captured.count); bytes=\(board.data(forType:.string)?.count ?? -1); text match=\(board.string(forType:.string) == "SYNTHETIC_CAPTURE")");exit(1) }
    board.clearContents();board.setString("SYNTHETIC_SECRET",forType:.string)
    board.setData(Data(),forType:NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"));monitor.poll()
    guard captured.count==1 else { print("FAIL: sensitive/pause count=\(captured.count)");exit(1) }
    monitor.active={ false };board.clearContents();board.setString("SYNTHETIC_PAUSED",forType:.string);monitor.poll()
    monitor.active={ true };monitor.poll()
    guard captured.count==1 else { print("FAIL: sensitive/pause count=\(captured.count)");exit(1) }
    print("PASS: isolated pasteboard capture, sensitive exclusion and pause")
    let scheduleSuite="kclip-diagnostics-schedule-"+UUID().uuidString
    let scheduleDefaults=UserDefaults(suiteName:scheduleSuite)!
    defer { scheduleDefaults.removePersistentDomain(forName:scheduleSuite) }
    let schedule=RecordingSchedule(defaults:scheduleDefaults)
    var clock=Date(timeIntervalSince1970:10000)
    monitor.active={ if schedule.expire(at:clock) { monitor.reset() };return schedule.isRecording(at:clock) }
    schedule.pause(for:300,now:clock)
    board.clearContents();board.setString("SYNTHETIC_DURING_PAUSE",forType:.string);monitor.poll()
    clock=clock.addingTimeInterval(301)
    monitor.poll()
    guard captured.count==1 else { throw VaultError.invalidFile }
    board.clearContents();board.setString("SYNTHETIC_AFTER_RESUME",forType:.string);monitor.poll()
    guard captured==["SYNTHETIC_CAPTURE","SYNTHETIC_AFTER_RESUME"] else { throw VaultError.invalidFile }
    monitor.active={false}
    print("PASS: timed pause resumes without capturing paused clipboard content")
    _ = NSApplication.shared
    let connection=NSXPCConnection(serviceName:"local.kclip.paste")
    let sessionClient=DiagnosticPasteClient()
#if !DEBUG
    connection.setCodeSigningRequirement(PastePeerIdentity.serviceRequirement)
#endif
    connection.exportedInterface=NSXPCInterface(with:PasteClientProtocol.self);connection.exportedObject=sessionClient
    connection.remoteObjectInterface=NSXPCInterface(with:PasteServiceProtocol.self);connection.resume()
    var helperResponded=false
    var helperFailed=false
    let proxy=connection.remoteObjectProxyWithErrorHandler {_ in helperFailed=true} as? PasteServiceProtocol
    proxy?.permission(request:false) {_ in helperResponded=true}
    let until=Date().addingTimeInterval(5)
    while !helperResponded && !helperFailed && Date() < until {RunLoop.current.run(until:Date().addingTimeInterval(0.05))}
    for (allowed,responds,expected) in [(false,true,"session is locked"),(true,true,"destination app"),(true,false,"could not confirm")] {
        sessionClient.allowed=allowed;sessionClient.responds=responds
        var result:String?
        proxy?.paste(targetPID:-1,clipboardChange:-1) {success,message in result=success ? "UNEXPECTED SUCCESS" : message}
        let until=Date().addingTimeInterval(3)
        while result == nil && Date() < until {RunLoop.current.run(until:Date().addingTimeInterval(0.05))}
        guard result?.contains(expected) == true else {print("FAIL: session callback case allowed=\(allowed), responds=\(responds): \(result ?? "timeout")");exit(1)}
    }
    connection.invalidate()
    print("PASS: authenticated session callback accepts active, rejects locked and times out missing replies")
    guard helperResponded && !helperFailed else {print("FAIL: sandbox-to-paste-helper XPC connection");exit(1)}
    print("PASS: sandboxed app connects to authenticated paste helper without requesting access")
    let first=HotKey(),second=HotKey()
    let a=Shortcut(code:UInt32(kVK_F19),modifiers:UInt32(controlKey|optionKey|shiftKey),label:"test A")
    let b=Shortcut(code:UInt32(kVK_F18),modifiers:UInt32(controlKey|optionKey|shiftKey),label:"test B")
    guard Shortcut().code == UInt32(kVK_ANSI_V),Shortcut().modifiers == UInt32(cmdKey|shiftKey) else { throw VaultError.invalidFile }
    try first.replace(with:a);try second.replace(with:b)
    var renamed=a;renamed.label="same key, new label"
    try first.replace(with:renamed)
    guard first.current == renamed else { throw VaultError.invalidFile }
    try first.replace(with:a)
    do { try first.replace(with:b);print("FAIL: collision accepted");exit(1) } catch {}
    guard first.current==a else { throw VaultError.invalidFile }
    print("PASS: shortcut conflict retains previous registration")
    let fd=socket(AF_INET,SOCK_STREAM,0)
    var addr=sockaddr_in();addr.sin_family=sa_family_t(AF_INET);addr.sin_port=UInt16(9).bigEndian;addr.sin_addr.s_addr=inet_addr("127.0.0.1")
    let result=withUnsafePointer(to:&addr) { p in p.withMemoryRebound(to:sockaddr.self,capacity:1) { connect(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) } }
    let error=errno;close(fd)
    guard result == -1 && (error == EPERM || error == EACCES) else {
        print("FAIL: network sandbox restriction not verified (errno \(error))");exit(1)
    }
    print("PASS: outbound socket denied by sandbox")
} catch { print("FAIL: \(error.localizedDescription)");exit(1) }
