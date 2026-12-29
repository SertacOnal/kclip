import AppKit
import ApplicationServices
import Security
import Darwin
import KclipPasteProtocol
import KclipPasteSandbox

// Fail closed if the helper cannot enforce its network prohibition.
guard let home=getpwuid(getuid())?.pointee.pw_dir else {exit(1)}
let vaultContainer=String(cString:home)+"/Library/Containers/local.kclip"
guard vaultContainer.withCString({kclip_apply_paste_sandbox($0)}) == 0 else { exit(1) }
if CommandLine.arguments.contains("--self-test-network") {
    let socketFD=socket(AF_INET,SOCK_STREAM,0)
    var addr=sockaddr_in();addr.sin_family=sa_family_t(AF_INET);addr.sin_port=UInt16(9).bigEndian;addr.sin_addr.s_addr=inet_addr("127.0.0.1")
    let result=withUnsafePointer(to:&addr) {p in p.withMemoryRebound(to:sockaddr.self,capacity:1) {connect(socketFD,$0,socklen_t(MemoryLayout<sockaddr_in>.size))}}
    let reason=errno;close(socketFD)
    guard result == -1 && (reason == EPERM || reason == EACCES) else {print("FAIL: paste helper network restriction");exit(1)}
    let file=open(vaultContainer+"/Data/Library/Application Support/kclip/history.kcv",O_RDONLY)
    let fileError=errno
    if file >= 0 {close(file)}
    guard file == -1 && (fileError == EPERM || fileError == EACCES) else {print("FAIL: paste helper vault access restriction");exit(1)}
    print("PASS: paste helper network and vault access denied");exit(0)
}


final class PasteService:NSObject,PasteServiceProtocol {
    let callerPID:pid_t
    private var operation=UUID()
    func permission(request:Bool,withReply reply:@escaping (Bool)->Void) {
        DispatchQueue.main.async {
            let options=[kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:request] as CFDictionary
            reply(AXIsProcessTrustedWithOptions(options) && CGPreflightPostEventAccess())
        }
    }
    func cancel() {DispatchQueue.main.async {self.operation=UUID()}}
    private let client:PasteClientProtocol
    init(callerPID:pid_t,client:PasteClientProtocol) {self.callerPID=callerPID;self.client=client}
    private func validateSession(token:UUID,reply:@escaping (Bool,String)->Void,then:@escaping ()->Void) {
        var answered=false
        client.validateSession { allowed in DispatchQueue.main.async {
            guard !answered else {return};answered=true
            guard self.operation == token,allowed else {reply(false,"Paste cancelled because the session is locked or the request is no longer active.");return}
            then()
        } }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.5) {
            guard !answered else {return};answered=true
            reply(false,"The app could not confirm an active session. Nothing was pasted.")
        }
    }
    func paste(targetPID:Int32,clipboardChange:Int,withReply reply:@escaping (Bool,String)->Void) {
        DispatchQueue.main.async {
            self.operation=UUID();let token=self.operation
            self.validateSession(token:token,reply:reply) {
                guard let target=NSRunningApplication(processIdentifier:targetPID),!target.isTerminated,target.activationPolicy == .regular,targetPID != self.callerPID else {reply(false,"The destination app is no longer available. The text is on your clipboard.");return}
                guard AXIsProcessTrusted(),CGPreflightPostEventAccess() else {reply(false,"Enable Accessibility access for kclip to paste directly.");return}
                let front=NSWorkspace.shared.frontmostApplication?.processIdentifier
                guard front == self.callerPID || front == targetPID else {reply(false,"Focus changed. The text is on your clipboard; nothing was pasted.");return}
                guard NSPasteboard.general.changeCount == clipboardChange else {reply(false,"The clipboard changed. Nothing was pasted.");return}
                target.activate(options:[.activateIgnoringOtherApps])
                self.waitAndPaste(target:target,clipboardChange:clipboardChange,token:token,attempt:0,reply:reply)
            }
        }
    }
    private func waitAndPaste(target:NSRunningApplication,clipboardChange:Int,token:UUID,attempt:Int,reply:@escaping (Bool,String)->Void) {
        DispatchQueue.main.asyncAfter(deadline:.now()+0.05) {
            guard self.operation == token,NSPasteboard.general.changeCount == clipboardChange,!target.isTerminated else {reply(false,"Paste cancelled because the session or clipboard changed.");return}
            let front=NSWorkspace.shared.frontmostApplication?.processIdentifier
            guard front == target.processIdentifier || front == self.callerPID else {reply(false,"Focus changed. Nothing was pasted.");return}
            let flags=CGEventSource.flagsState(.combinedSessionState).intersection([.maskCommand,.maskShift,.maskAlternate,.maskControl])
            if front != target.processIdentifier || !flags.isEmpty {
                guard attempt < 19 else {reply(false,"Could not focus the destination app. The text is on your clipboard.");return}
                self.waitAndPaste(target:target,clipboardChange:clipboardChange,token:token,attempt:attempt+1,reply:reply);return
            }
            self.validateSession(token:token,reply:reply) {
                guard NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier,
                      NSPasteboard.general.changeCount == clipboardChange,!target.isTerminated,
                      CGEventSource.flagsState(.combinedSessionState).intersection([.maskCommand,.maskShift,.maskAlternate,.maskControl]).isEmpty else {reply(false,"Focus, clipboard or keyboard state changed. Nothing was pasted.");return}
                guard AXIsProcessTrusted(),CGPreflightPostEventAccess(),let source=CGEventSource(stateID:.privateState),let down=CGEvent(keyboardEventSource:source,virtualKey:9,keyDown:true),let up=CGEvent(keyboardEventSource:source,virtualKey:9,keyDown:false) else {reply(false,"Accessibility access is required. The text is on your clipboard.");return}
                down.flags = .maskCommand;up.flags = .maskCommand
                // Only Cmd-V is synthesized; never Return, never clipboard contents.
                down.postToPid(target.processIdentifier);up.postToPid(target.processIdentifier)
                reply(true,"")
            }
        }
    }
}
final class Listener:NSObject,NSXPCListenerDelegate {
    func listener(_ listener:NSXPCListener,shouldAcceptNewConnection connection:NSXPCConnection)->Bool {
        let appURL=Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        guard let caller=NSRunningApplication(processIdentifier:connection.processIdentifier),caller.bundleURL?.standardizedFileURL == appURL.standardizedFileURL else {return false}
        var code:SecCode?
        guard SecCodeCopyGuestWithAttributes(nil,[kSecGuestAttributePid as String:connection.processIdentifier] as CFDictionary,[],&code) == errSecSuccess,let code,SecCodeCheckValidity(code,[],nil) == errSecSuccess else {return false}
        connection.exportedInterface=NSXPCInterface(with:PasteServiceProtocol.self)
        connection.remoteObjectInterface=NSXPCInterface(with:PasteClientProtocol.self)
        guard let client=connection.remoteObjectProxyWithErrorHandler({_ in}) as? PasteClientProtocol else {return false}
        let service=PasteService(callerPID:connection.processIdentifier,client:client)
        connection.exportedObject=service
        connection.invalidationHandler={service.cancel()}
        connection.resume();return true
    }
}
let listener=NSXPCListener.service()
let delegate=Listener();listener.delegate=delegate;listener.resume()
