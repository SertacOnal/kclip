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
        proxy.paste(targetPID:target.processIdentifier,clipboardChange:changeCount) { success,message in DispatchQueue.main.async {finish(success ? nil : message)} }
        DispatchQueue.main.asyncAfter(deadline:.now()+3) { [weak self] in
            guard self?.request == token,!completed else {return}
            proxy.cancel();finish("Direct paste timed out. The text is on your clipboard.")
        }
    }
    deinit {if let observer {NSWorkspace.shared.notificationCenter.removeObserver(observer)};connection?.invalidate()}
}
