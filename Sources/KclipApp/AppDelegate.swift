import AppKit
import CryptoKit
import KclipCore
import KclipPlatform

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs=Preferences()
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
        mainWindow=MainWindow()
        session.onLock={ [weak self] in self?.clearVisibleSession() }
        mainWindow.onCopy={ [weak self] text in self?.copy(text) }
        mainWindow.onDelete={ [weak self] ids in self?.perform { try self?.repository.delete(ids) } }
        mainWindow.onClear={ [weak self] in self?.clearHistory() }
        mainWindow.onRetry={ [weak self] in self?.retryCapture() }
        mainWindow.onStart={ [weak self] in self?.toggleCapture() }
        mainWindow.onSettings={ [weak self] in self?.showSettings() }
        do { let shortcut=prefs.shortcut;try hotkey.replace(with:shortcut);prefs.shortcut=shortcut } catch { shortcutNotice=error.localizedDescription }
        hotkey.onPress={ [weak self] in
            guard let self else { return }
            if self.settings?.isRecording == true,let shortcut=self.hotkey.current { self.settings?.acceptShortcut(shortcut);return }
            self.toggleWindow()
        }
        monitor.active={ [weak self] in guard let self else { return false };return self.session.canCapture(enabled:self.prefs.enabled,available:self.userSessionAvailable()) }
        monitor.exclusions={ [weak self] in self?.prefs.exclusions ?? [] }
        monitor.onText={ [weak self] text,source in
            guard let self else { return }
            self.perform { try self.repository.add(HistoryEntry(text:text,source:source)) }
        }
        monitor.start()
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
    private func makeMenu() {
        statusItem=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        statusItem.button?.image=Brand.image(size:20)
        statusItem.button?.toolTip="kclip · Encrypted clipboard history"
        let menu=NSMenu()
        let show=NSMenuItem(title:"Open kclip",action:#selector(showMain),keyEquivalent:"");show.target=self;menu.addItem(show)
        pauseItem=NSMenuItem(title:"",action:#selector(toggleCapture),keyEquivalent:"");pauseItem.target=self;menu.addItem(pauseItem)
        retryItem=NSMenuItem(title:"Save error · Retry…",action:#selector(retryCapture),keyEquivalent:"");retryItem.target=self;menu.addItem(retryItem)
        menu.addItem(.separator())
        let settings=NSMenuItem(title:"Settings…",action:#selector(showSettings),keyEquivalent:",");settings.target=self;menu.addItem(settings)
        let clear=NSMenuItem(title:"Delete all history…",action:#selector(clearHistory),keyEquivalent:"");clear.target=self;menu.addItem(clear)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title:"Quit kclip",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q"))
        statusItem.menu=menu;updateMenu()
    }
    private func updateMenu() {
        pauseItem?.title=prefs.enabled ? "Pause recording" : "Start recording"
        retryItem?.isHidden=session.failure == nil
        statusItem?.button?.image=Brand.image(size:20,warning:session.failure != nil)
        statusItem?.button?.toolTip=session.failure == nil ? "kclip · Encrypted clipboard history" : "Saving failed; recording stopped. Open kclip and try again."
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
        keyInteraction=false;mainWindow?.forget();mainWindow?.close();settings?.close();monitor.reset()
    }
    private func resumeSession() {
        session.resume(available:userSessionAvailable());monitor.reset()
        // Never automatically read the clipboard or display history on unlock.
    }
    @objc private func showMain() {
        session.resume(available:userSessionAvailable())
        guard session.check(available:userSessionAvailable()) else { return }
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
        // Merely opening the UI on first launch does not create a key or read the clipboard.
        if prefs.enabled || FileManager.default.fileExists(atPath:vaultURL.path) {
            readable=session.attempt { entries=try repository.read() }
        }
        guard session.check(available:userSessionAvailable()) else { return }
        let text=session.failure.map { "Recording stopped. Some text may not have been saved. " + $0 } ?? shortcutNotice ?? (prefs.enabled ? "Recording on · \(entries.count) items · AES-256-GCM + login Keychain · \(prefs.shortcut.label)" : "Recording is off. Start recording to save newly copied text.")
        mainWindow.update(entries:entries,message:text,tracking:prefs.enabled,readable:readable,failed:session.failure != nil)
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
    @objc private func toggleCapture() {
        guard session.check(available:userSessionAvailable()) else { return }
        if prefs.enabled { prefs.enabled=false;monitor.reset();refresh();return }
        let alert=NSAlert();alert.messageText="Start clipboard history?"
        alert.informativeText="Newly copied text is stored encrypted on this Mac. The key is stored in your login Keychain; macOS may ask for permission. Passwords that are not marked as sensitive may also be saved. There is no network or cloud access. This version saves text only."
        alert.addButton(withTitle:"Start recording");alert.addButton(withTitle:"Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        keyInteraction=true;defer { keyInteraction=false }
        let ready=session.attempt { _ = try repository.read() }
        if ready && session.check(available:userSessionAvailable()) { prefs.enabled=true;monitor.reset() }
        refresh()
    }
    private func copy(_ text:String) {
        guard session.check(available:userSessionAvailable()) else { return }
        let board=NSPasteboard.general;board.clearContents();board.setString(text,forType:.string)
        monitor.reset();mainWindow.close()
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
                if self.prefs.enabled || FileManager.default.fileExists(atPath:self.vaultURL.path) { return self.perform { _ = try self.repository.read() } }
                return true
            }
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
        prefs.enabled=false;mainWindow.forget();monitor.reset()
        _ = session.retry {
            if FileManager.default.fileExists(atPath:vaultURL.path) { try FileManager.default.removeItem(at:vaultURL) }
            try keys.remove()
        }
        refresh()
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        showMain();return true
    }
    func applicationWillTerminate(_ notification:Notification) { mainWindow?.forget();maintenance?.invalidate() }
}
