import AppKit
import KclipPasteProtocol

private final class PasteClient:NSObject,PasteClientProtocol {
    var available:()->Bool = {false}
    func validateSession(withReply reply:@escaping (Bool)->Void) {
        DispatchQueue.main.async {reply(self.available())}
    }
}
final class DirectPaste {
    private var connection:NSXPCConnection?
    private let client=PasteClient()
    private var pendingPaste=false
    var sessionAvailable:()->Bool = {false}
    private var request=UUID()
    private var rememberedApp:NSRunningApplication?
    private var destination:NSRunningApplication?
    private var observer:NSObjectProtocol?
    init() {
        observer=NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didActivateApplicationNotification,object:nil,queue:.main) { [weak self] note in
            guard let app=note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,app.processIdentifier != ProcessInfo.processInfo.processIdentifier,app.activationPolicy == .regular else {return}
            self?.rememberedApp=app
        }
        rememberDestination()
    }
    func rememberDestination() {
        if let app=NSWorkspace.shared.frontmostApplication,app.processIdentifier != ProcessInfo.processInfo.processIdentifier,app.activationPolicy == .regular {rememberedApp=app}
        destination=rememberedApp
    }
    private func proxy(failure:@escaping ()->Void)->PasteServiceProtocol? {
        if connection == nil {
            let c=NSXPCConnection(serviceName:"local.kclip.paste")
            client.available={ [weak self] in guard let self else {return false};return self.pendingPaste && self.sessionAvailable() }
            c.exportedInterface=NSXPCInterface(with:PasteClientProtocol.self);c.exportedObject=client
            c.remoteObjectInterface=NSXPCInterface(with:PasteServiceProtocol.self)
            c.invalidationHandler={ [weak self] in DispatchQueue.main.async {self?.connection=nil} }
            c.resume();connection=c
        }
        return connection?.remoteObjectProxyWithErrorHandler { _ in DispatchQueue.main.async {failure()} } as? PasteServiceProtocol
    }
    func checkPermission(request:Bool,completion:@escaping (Bool,String?)->Void) {
        var completed=false
        let finish:(Bool,String?)->Void={ allowed,error in
            guard !completed else {return};completed=true;completion(allowed,error)
        }
        guard let proxy=proxy(failure:{finish(false,"The direct-paste helper could not be reached.")}) else {finish(false,"The direct-paste helper could not be reached.");return}
        proxy.permission(request:request) { allowed in DispatchQueue.main.async {finish(allowed,nil)} }
        DispatchQueue.main.asyncAfter(deadline:.now()+5) {finish(false,"The permission check timed out.")}
    }

    func launchHomebrew(update:Bool,completion:@escaping (String?)->Void) {
        var completed=false
        let finish:(String?)->Void={ error in
            guard !completed else {return};completed=true;completion(error)
        }
        guard sessionAvailable() else {finish("Unlock your Mac before starting a Homebrew action.");return}
        guard let helper=proxy(failure:{finish("The system helper could not start Homebrew.")}) else {
            finish("The system helper could not be reached.");return
        }
        helper.launchHomebrew(update:update) { success,message in
            DispatchQueue.main.async {finish(success ? nil : message)}
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+30) {finish("The Homebrew command did not start. kclip will stay open.")}
    }

    func cancel() {pendingPaste=false;request=UUID();(connection?.remoteObjectProxy as? PasteServiceProtocol)?.cancel()}
    func paste(changeCount:Int,completion:@escaping (String?)->Void) {
        let token=UUID();request=token;pendingPaste=false
        guard let target=destination,!target.isTerminated else {completion("No destination app was selected. Open kclip from the app you want to paste into. The text is on your clipboard.");return}
        var completed=false
        let finish:(String?)->Void={ [weak self] error in
            guard let self,self.request == token,!completed else {return};completed=true;self.pendingPaste=false;completion(error)
        }
        guard let proxy=proxy(failure:{finish("The direct-paste helper is unavailable. The text is on your clipboard.")}) else {finish("The direct-paste helper is unavailable.");return}
        pendingPaste=true
        let front=NSWorkspace.shared.frontmostApplication?.processIdentifier
        guard sessionAvailable(),front == ProcessInfo.processInfo.processIdentifier || front == target.processIdentifier else {
            finish("Focus changed or the session is unavailable. The text is on your clipboard.");return
        }
        target.activate(options:[.activateIgnoringOtherApps])
        waitForDestination(target,changeCount:changeCount,token:token,deadline:Date().addingTimeInterval(1.5)) { [weak self] error in
            guard let self,self.request == token,!completed else {return}
            if let error {finish(error);return}
            proxy.paste(targetPID:target.processIdentifier,clipboardChange:changeCount) { success,message in
                DispatchQueue.main.async {finish(success ? nil : message)}
            }
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+3) { [weak self] in
            guard self?.request == token,!completed else {return}
            proxy.cancel();finish("Direct paste timed out. The text is on your clipboard.")
        }
    }
    private func waitForDestination(_ target:NSRunningApplication,changeCount:Int,token:UUID,deadline:Date,completion:@escaping (String?)->Void) {
        DispatchQueue.main.asyncAfter(deadline:.now()+0.03) { [weak self] in
            guard let self,self.request == token,self.pendingPaste else {return}
            guard self.sessionAvailable(),!target.isTerminated,NSPasteboard.general.changeCount == changeCount else {
                completion("Paste cancelled because the session, target or clipboard changed.");return
            }
            let front=NSWorkspace.shared.frontmostApplication?.processIdentifier
            guard front == ProcessInfo.processInfo.processIdentifier || front == target.processIdentifier else {
                completion("Focus changed. Nothing was pasted.");return
            }
            let modifiers=CGEventSource.flagsState(.combinedSessionState).intersection([.maskCommand,.maskShift,.maskAlternate,.maskControl])
            if front == target.processIdentifier && modifiers.isEmpty {completion(nil);return}
            guard Date() < deadline else {completion("Could not focus the destination or release the shortcut keys in time. The text is on your clipboard.");return}
            self.waitForDestination(target,changeCount:changeCount,token:token,deadline:deadline,completion:completion)
        }
    }
    deinit {if let observer {NSWorkspace.shared.notificationCenter.removeObserver(observer)};connection?.invalidate()}
}
