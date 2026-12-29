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
    // The host owns focus and timing. This helper only performs the final,
    // permission-gated Cmd-V after fresh authorization from that host.
    func paste(targetPID:Int32,clipboardChange:Int,withReply reply:@escaping (Bool,String)->Void) {
        DispatchQueue.main.async {
            self.operation=UUID();let token=self.operation
            self.validateSession(token:token,reply:reply) {
                guard let target=NSRunningApplication(processIdentifier:targetPID),!target.isTerminated,
                      target.activationPolicy == .regular,targetPID != self.callerPID else {
                    reply(false,"The destination app is no longer available. The text is on your clipboard.");return
                }
                guard NSWorkspace.shared.frontmostApplication?.processIdentifier == targetPID,
                      NSPasteboard.general.changeCount == clipboardChange,
                      CGEventSource.flagsState(.combinedSessionState).intersection([.maskCommand,.maskShift,.maskAlternate,.maskControl]).isEmpty else {
                    reply(false,"Focus, clipboard or keyboard state changed. Nothing was pasted.");return
                }
                guard AXIsProcessTrusted(),CGPreflightPostEventAccess() else {
                    reply(false,"macOS has not authorized this build to paste. Check Permissions in kclip Settings.");return
                }
                guard let source=CGEventSource(stateID:.privateState),
                      let down=CGEvent(keyboardEventSource:source,virtualKey:9,keyDown:true),
                      let up=CGEvent(keyboardEventSource:source,virtualKey:9,keyDown:false) else {
                    reply(false,"The paste keystroke could not be created. The text is on your clipboard.");return
                }
                down.flags = .maskCommand;up.flags = .maskCommand
                down.postToPid(targetPID);up.postToPid(targetPID)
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
        guard SecCodeCopyGuestWithAttributes(nil,[kSecGuestAttributePid as String:connection.processIdentifier] as CFDictionary,[],&code) == errSecSuccess,let code,PastePeerIdentity.acceptsHost(code) else {return false}
        PastePeerIdentity.constrainHost(connection)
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
