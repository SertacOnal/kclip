import AppKit
import CryptoKit
import Sparkle
import ServiceManagement
import KclipCore
import KclipPlatform

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs=Preferences()
    private let directPaste=DirectPaste()
    private var updater:SPUStandardUpdaterController?
    private var pasteSelection=UUID()
    private var requestedPasteAccess=false
    private let recording=RecordingSchedule()
    private var recordingTimer:Timer?
    private let keys=KeychainKey(service:(Bundle.main.bundleIdentifier ?? "local.kclip") + ".history.v1")
    private let monitor=ClipboardMonitor()
    private let hotkey=HotKey()
    private var statusItem: NSStatusItem!
    private var pauseItem: NSMenuItem!
    private var mainWindow: MainWindow!
    private var settings: SettingsWindow?
    private let session=PrivacySession()
    private var keyInteraction=false
    private var shortcutNotice: String?
    private var retryItem: NSMenuItem!
    private var observers:[NSObjectProtocol]=[]
    private var maintenance: Timer?
    private lazy var vaultURL: URL = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("kclip",isDirectory:true).appendingPathComponent("history.kcv")
    private lazy var repository=HistoryRepository(vault:Vault(url:vaultURL),policy:prefs.policy) { [weak self] create in
        guard let self,self.session.check(available:self.userSessionAvailable()) else { throw VaultError.unavailableKey }
        let key = try self.keys.load(createIfMissing:create,allowInteraction:self.keyInteraction)
        guard self.session.check(available:self.userSessionAvailable()) else { throw VaultError.unavailableKey }
        return key
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        // A second process must never race the same encrypted store.
        if NSRunningApplication.runningApplications(withBundleIdentifier:Bundle.main.bundleIdentifier ?? "local.kclip").contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) { NSApp.terminate(nil);return }
        NSApp.setActivationPolicy(.accessory)
        makeMenu()
        makeApplicationMenu()
        configureInitialLoginItem()
        directPaste.sessionAvailable={ [weak self] in
            guard let self else {return false}
            return self.session.check(available:self.userSessionAvailable())
        }
        mainWindow=MainWindow()
        session.onLock={ [weak self] in self?.clearVisibleSession() }
        mainWindow.onCopy={ [weak self] text in self?.copy(text) }
        mainWindow.onDelete={ [weak self] ids in self?.perform { try self?.repository.delete(ids) } }
        mainWindow.onClear={ [weak self] in self?.clearHistory() }
        mainWindow.onRetry={ [weak self] in self?.retryCapture() }
        mainWindow.onStart={ [weak self] anchor in self?.showRecordingMenu(anchor) }
        mainWindow.onSettings={ [weak self] in self?.showSettings() }
        do { let shortcut=prefs.shortcut;try hotkey.replace(with:shortcut);prefs.shortcut=shortcut } catch { shortcutNotice=error.localizedDescription }
        hotkey.onPress={ [weak self] in
            guard let self else { return }
            if self.settings?.isRecording == true,let shortcut=self.hotkey.current { self.settings?.acceptShortcut(shortcut);return }
            self.toggleWindow()
        }
        monitor.active={ [weak self] in guard let self else { return false };self.checkRecordingDeadline();return self.session.canCapture(enabled:self.recording.isRecording(),available:self.userSessionAvailable()) }
        monitor.exclusions={ [weak self] in self?.prefs.exclusions ?? [] }
        monitor.onText={ [weak self] text,source in
            guard let self else { return }
            self.perform { try self.repository.add(HistoryEntry(text:text,source:source)) }
        }
        monitor.start()
        scheduleRecordingDeadline()
        installSessionObservers()
        _ = session.check(available:userSessionAvailable())
        maintenance=Timer.scheduledTimer(withTimeInterval:60,repeats:true) { [weak self] _ in
            guard let self,self.session.check(available:self.userSessionAvailable()) else { return }
            guard self.session.failure == nil,FileManager.default.fileExists(atPath:self.vaultURL.path) else { return }
            self.perform { _ = try self.repository.read() }
        }
        maintenance?.tolerance=10
        if !session.locked { showMain() }
    }
    private func configureInitialLoginItem() {
        let defaults=UserDefaults.standard
        guard !defaults.bool(forKey:"loginDefaultConfigured") else { return }
        // Existing installations retain their macOS setting, including an explicit opt-out.
        let existingInstallation=defaults.bool(forKey:"clipboardShortcutV2")
        defaults.set(true,forKey:"loginDefaultConfigured")
        guard !existingInstallation,SMAppService.mainApp.status == .notRegistered else { return }
        do { try SMAppService.mainApp.register() }
        catch { NSLog("Could not enable launch at login: %@",error.localizedDescription) }
    }
    private func checkForUpdates() {
        // This is the sole initialization path: only the Updates button invokes it.
        if updater == nil {
            let controller=SPUStandardUpdaterController(startingUpdater:false,updaterDelegate:nil,userDriverDelegate:nil)
            controller.updater.automaticallyChecksForUpdates=false
            controller.updater.automaticallyDownloadsUpdates=false
            controller.updater.sendsSystemProfile=false
            do { try controller.updater.start() }
            catch {
                let alert=NSAlert();alert.messageText="Could not check for updates"
                alert.informativeText=error.localizedDescription;alert.runModal();return
            }
            updater=controller
        }
        updater?.checkForUpdates(nil)
    }
    private func makeMenu() {
        statusItem=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        statusItem.button?.image=Brand.image(size:20)
        statusItem.button?.toolTip="kclip · Encrypted clipboard history"
        let menu=NSMenu()
        let show=NSMenuItem(title:"Open kclip",action:#selector(showMain),keyEquivalent:"");show.target=self;menu.addItem(show)
        pauseItem=NSMenuItem(title:"",action:nil,keyEquivalent:"");menu.addItem(pauseItem)
        retryItem=NSMenuItem(title:"Save error · Retry…",action:#selector(retryCapture),keyEquivalent:"");retryItem.target=self;menu.addItem(retryItem)
        menu.addItem(.separator())
        let settings=NSMenuItem(title:"Settings…",action:#selector(showSettings),keyEquivalent:",");settings.target=self;menu.addItem(settings)
        let clear=NSMenuItem(title:"Delete all history…",action:#selector(clearHistory),keyEquivalent:"");clear.target=self;menu.addItem(clear)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title:"Quit kclip",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q"))
        statusItem.menu=menu;updateMenu()
    }
    private func updateMenu() {
        pauseItem?.title=recordingSummary
        pauseItem?.submenu=recordingMenu()
        settings?.updateRecording(recordingSummary)
        retryItem?.isHidden=session.failure == nil
        statusItem?.button?.image=Brand.image(size:20,warning:session.failure != nil)
        statusItem?.button?.toolTip=session.failure == nil ? "kclip · " + recordingSummary : "Saving failed; recording stopped. Open kclip and try again."
    }
    private func makeApplicationMenu() {
        let menu=NSMenu()
        let appItem=NSMenuItem();let appMenu=NSMenu(title:"kclip")
        let settingsItem=NSMenuItem(title:"Settings…",action:#selector(showSettings),keyEquivalent:",");settingsItem.target=self;appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        let quit=NSMenuItem(title:"Quit kclip",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q");quit.target=NSApp;appMenu.addItem(quit)
        appItem.submenu=appMenu;menu.addItem(appItem)
        let editItem=NSMenuItem();let edit=NSMenu(title:"Edit")
        for (title,selector,key) in [("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(NSMenuItem(title:title,action:NSSelectorFromString(selector),keyEquivalent:key))
        }
        editItem.submenu=edit;menu.addItem(editItem)
        let windowItem=NSMenuItem();let windowMenu=NSMenu(title:"Window")
        windowMenu.addItem(NSMenuItem(title:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w"))
        windowItem.submenu=windowMenu;menu.addItem(windowItem);NSApp.mainMenu=menu
    }
    private func userSessionAvailable() -> Bool {
        guard let session=CGSessionCopyCurrentDictionary() as? [String:Any] else { return false }
        return session[kCGSessionOnConsoleKey as String] as? Bool == true && session["CGSSessionScreenIsLocked"] as? Bool != true
    }
    private func installSessionObservers() {
        let workspace=NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.sessionDidResignActiveNotification,NSWorkspace.willSleepNotification] {
            observers.append(workspace.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in self?.lock() })
        }
        for name in [NSWorkspace.sessionDidBecomeActiveNotification,NSWorkspace.didWakeNotification] {
            observers.append(workspace.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in self?.resumeSession() })
        }
        let distributed=DistributedNotificationCenter.default()
        observers.append(distributed.addObserver(forName:NSNotification.Name("com.apple.screenIsLocked"),object:nil,queue:.main) { [weak self] _ in self?.lock() })
        observers.append(distributed.addObserver(forName:NSNotification.Name("com.apple.screenIsUnlocked"),object:nil,queue:.main) { [weak self] _ in self?.resumeSession() })
    }
    private func lock() { session.suspend() }
    private func clearVisibleSession() {
        pasteSelection=UUID();directPaste.cancel();keyInteraction=false;mainWindow?.forget();mainWindow?.close();settings?.close();monitor.reset()
    }
    private func resumeSession() {
        session.resume(available:userSessionAvailable());monitor.reset();checkRecordingDeadline();scheduleRecordingDeadline()
        // Never automatically read the clipboard or display history on unlock.
    }
    @objc private func showMain() {
        session.resume(available:userSessionAvailable())
        guard session.check(available:userSessionAvailable()) else { return }
        pasteSelection=UUID();directPaste.cancel();directPaste.rememberDestination()
        keyInteraction=true
        mainWindow.present()
        refresh()
        keyInteraction=false
    }
    private func toggleWindow() { if mainWindow.window?.isKeyWindow == true { mainWindow.close() } else { showMain() } }
    private func refresh() {
        guard session.check(available:userSessionAvailable()) else { mainWindow.forget();return }
        var entries:[HistoryEntry]=[]
        var readable=false
        // Recording defaults on; opening the UI can authorize the key, never reads the clipboard.
        if recording.isRecording() || FileManager.default.fileExists(atPath:vaultURL.path) {
            readable=session.attempt { entries=try repository.read() }
        }
        guard session.check(available:userSessionAvailable()) else { return }
        let text=session.failure.map { "Recording stopped. Some text may not have been saved. " + $0 } ?? shortcutNotice ?? (recording.isRecording() ? "Recording on · \(entries.count) items · AES-256-GCM + login Keychain · \(prefs.shortcut.label)" : recordingSummary)
        mainWindow.update(entries:entries,message:text,tracking:recording.isRecording() && session.failure == nil,readable:readable,failed:session.failure != nil)
        updateMenu()
    }
    @discardableResult private func perform(_ action:() throws -> Void) -> Bool {
        guard session.check(available:userSessionAvailable()) else { return false }
        let success=session.attempt(action)
        updateMenu()
        if mainWindow.window?.isVisible == true { refresh() }
        return success
    }
    @objc private func retryCapture() {
        session.resume(available:userSessionAvailable())
        guard session.check(available:userSessionAvailable()) else { return }
        keyInteraction=true;defer { keyInteraction=false }
        _ = session.retry {
            let entries=try repository.read()
            let key=try keys.load(createIfMissing:!FileManager.default.fileExists(atPath:vaultURL.path))
            guard session.check(available:userSessionAvailable()) else { throw VaultError.unavailableKey }
            try repository.vault.save(entries,key:key)
        }
        monitor.reset();updateMenu()
        if mainWindow.window?.isVisible == true { refresh() }
    }
    private var recordingSummary:String {
        if session.failure != nil { return "Recording blocked · retry required" }
        if !recording.enabled { return "Recording off · resume manually" }
        if let deadline=recording.pausedUntil,deadline > Date() {
            return "Paused until " + deadline.formatted(.dateTime.hour().minute().locale(Locale(identifier:"en")))
        }
        return "Recording on"
    }
    private func recordingMenu()->NSMenu {
        let menu=NSMenu()
        let resume=NSMenuItem(title:"Resume recording",action:#selector(resumeRecording),keyEquivalent:"")
        resume.target=self;resume.isEnabled = !recording.isRecording() || session.failure != nil;menu.addItem(resume)
        menu.autoenablesItems=false;menu.addItem(.separator())
        for (title,seconds) in [("Pause for 5 minutes",300),("Pause for 30 minutes",1800),("Pause for 1 hour",3600),("Turn off until I resume",0)] {
            let item=NSMenuItem(title:title,action:#selector(pauseRecording(_:)),keyEquivalent:"")
            item.target=self;item.tag=seconds;menu.addItem(item)
        }
        return menu
    }
    private func showRecordingMenu(_ anchor:NSView) {
        recordingMenu().popUp(positioning:nil,at:NSPoint(x:0,y:anchor.bounds.height),in:anchor)
    }
    @objc private func pauseRecording(_ sender:NSMenuItem) {
        recording.pause(for:sender.tag == 0 ? nil : TimeInterval(sender.tag))
        monitor.reset();scheduleRecordingDeadline();updateMenu()
        if mainWindow.window?.isVisible == true { refresh() }
    }
    @objc private func resumeRecording() {
        guard session.check(available:userSessionAvailable()) else { return }
        recording.resume();monitor.reset();scheduleRecordingDeadline()
        // Explicit resume can request Keychain access and retry a blocked write.
        retryCapture()
    }
    private func scheduleRecordingDeadline() {
        recordingTimer?.invalidate();recordingTimer=nil
        guard recording.enabled,let deadline=recording.pausedUntil else { return }
        recordingTimer=Timer.scheduledTimer(withTimeInterval:max(0.05,deadline.timeIntervalSinceNow),repeats:false) { [weak self] _ in self?.checkRecordingDeadline() }
    }
    private func checkRecordingDeadline() {
        guard recording.expire() else { return }
        // Do not capture text copied while paused, including a delayed timer after sleep.
        monitor.reset();recordingTimer?.invalidate();recordingTimer=nil;updateMenu()
        if mainWindow.window?.isVisible == true { refresh() }
    }
    private func copy(_ text:String) {
        guard session.check(available:userSessionAvailable()) else { return }
        pasteSelection=UUID();let selection=pasteSelection;directPaste.cancel()
        let board=NSPasteboard.general;board.clearContents()
        guard board.setString(text,forType:.string) else {return}
        let change=board.changeCount;monitor.reset()
        directPaste.checkPermission(request:false) { [weak self] allowed,helperError in
            guard let self,self.pasteSelection == selection,self.mainWindow.window?.isVisible == true,self.session.check(available:self.userSessionAvailable()),board.changeCount == change else {return}
            guard allowed else {
                self.showSettings()
                self.settings?.showPermissions(note:helperError ?? "Text copied. Direct paste is unavailable; check access below. You can still paste with Command-V.")
                return
            }
            self.mainWindow.close()
            self.directPaste.paste(changeCount:change) { [weak self] error in
                guard let self,let error,self.session.check(available:self.userSessionAvailable()) else {return}
                let alert=NSAlert();alert.messageText="Text copied; automatic paste stopped";alert.informativeText=error;alert.addButton(withTitle:"OK");alert.runModal()
            }
        }
    }
    private func enableDirectPaste() {
        let request = !requestedPasteAccess;requestedPasteAccess=true
        directPaste.checkPermission(request:request) { allowed,error in
            if let error {let alert=NSAlert();alert.messageText="Direct paste is unavailable";alert.informativeText=error;alert.runModal();return}
            if !allowed,let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {NSWorkspace.shared.open(url)}
        }
    }
    @objc private func clearHistory() {
        guard session.check(available:userSessionAvailable()) else { return }
        let alert=NSAlert();alert.alertStyle = .warning;alert.messageText="Delete all history?"
        alert.informativeText="All entries will be removed from the encrypted vault. This cannot be undone. Your system clipboard and Time Machine backups will not be changed."
        alert.addButton(withTitle:"Delete all history");alert.addButton(withTitle:"Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        perform { try repository.clear() }
    }
    @objc private func showSettings() {
        if settings == nil {
            let controller=SettingsWindow()
            controller.onShortcut={ [weak self] shortcut in try self?.hotkey.replace(with:shortcut);self?.shortcutNotice=nil }
            controller.onPreferences={ [weak self] in
                guard let self else { return false };self.repository.policy=self.prefs.policy;self.monitor.reset()
                if self.recording.isRecording() || FileManager.default.fileExists(atPath:self.vaultURL.path) { return self.perform { _ = try self.repository.read() } }
                return true
            }
            controller.onCheckPastePermission={ [weak self] completion in self?.directPaste.checkPermission(request:false,completion:completion) }
            controller.onDirectPastePermission={ [weak self] in self?.enableDirectPaste() }
            controller.onRecordingControl={ [weak self] anchor in self?.showRecordingMenu(anchor) }
            controller.updateRecording(recordingSummary)
            controller.onCheckUpdates={ [weak self] in self?.checkForUpdates() }
            controller.onReset={ [weak self] in self?.resetVault() }
            settings=controller
        }
        settings?.present()
    }
    private func resetVault() {
        guard session.check(available:userSessionAvailable()) else { return }
        let alert=NSAlert();alert.alertStyle = .critical;alert.messageText="Permanently delete the vault and its key?"
        alert.informativeText="Use this option if your key is lost or the vault is damaged. Previous history cannot be recovered. Recording will be turned off; a new key will be created when you start recording again."
        alert.addButton(withTitle:"Reset vault");alert.addButton(withTitle:"Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        recording.pause(for:nil);scheduleRecordingDeadline();mainWindow.forget();monitor.reset()
        _ = session.retry {
            if FileManager.default.fileExists(atPath:vaultURL.path) { try FileManager.default.removeItem(at:vaultURL) }
            try keys.remove()
        }
        refresh()
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        showMain();return true
    }
    func applicationWillTerminate(_ notification:Notification) { mainWindow?.forget();maintenance?.invalidate();recordingTimer?.invalidate() }
}
