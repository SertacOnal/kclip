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
    private var locked=false
    private var keyInteraction=false
    private var errorMessage: String?
    private var observers:[NSObjectProtocol]=[]
    private var maintenance: Timer?
    private lazy var vaultURL: URL = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("kclip",isDirectory:true).appendingPathComponent("history.kcv")
    private lazy var repository=HistoryRepository(vault:Vault(url:vaultURL),policy:prefs.policy) { [weak self] create in
        guard let self,!self.locked else { throw VaultError.unavailableKey }
        return try self.keys.load(createIfMissing:create,allowInteraction:self.keyInteraction)
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        // A second process must never race the same encrypted store.
        if NSRunningApplication.runningApplications(withBundleIdentifier:Bundle.main.bundleIdentifier ?? "local.kclip").contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) { NSApp.terminate(nil);return }
        NSApp.setActivationPolicy(.accessory)
        makeMenu()
        mainWindow=MainWindow()
        mainWindow.onCopy={ [weak self] text in self?.copy(text) }
        mainWindow.onDelete={ [weak self] ids in self?.perform { try self?.repository.delete(ids) } }
        mainWindow.onClear={ [weak self] in self?.clearHistory() }
        mainWindow.onStart={ [weak self] in self?.toggleCapture() }
        mainWindow.onSettings={ [weak self] in self?.showSettings() }
        do { try hotkey.replace(with:prefs.shortcut) } catch { errorMessage=error.localizedDescription }
        hotkey.onPress={ [weak self] in guard let self,self.settings?.isRecording != true else { return };self.toggleWindow() }
        monitor.active={ [weak self] in guard let self else { return false };return self.prefs.enabled && !self.locked && self.errorMessage == nil && self.userSessionAvailable() }
        monitor.exclusions={ [weak self] in self?.prefs.exclusions ?? [] }
        monitor.onText={ [weak self] text,source in
            guard let self else { return }
            self.perform { try self.repository.add(HistoryEntry(text:text,source:source)) }
        }
        monitor.start()
        installSessionObservers()
        locked = !userSessionAvailable()
        maintenance=Timer.scheduledTimer(withTimeInterval:60,repeats:true) { [weak self] _ in
            guard let self,!self.locked,self.errorMessage == nil,self.userSessionAvailable(),FileManager.default.fileExists(atPath:self.vaultURL.path) else { return }
            self.perform { _ = try self.repository.read() }
        }
        maintenance?.tolerance=10
        if !locked { showMain() }
    }
    private func makeMenu() {
        statusItem=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        statusItem.button?.image=NSImage(systemSymbolName:"clipboard",accessibilityDescription:"kclip")
        statusItem.button?.toolTip="kclip · Şifreli pano geçmişi"
        let menu=NSMenu()
        let show=NSMenuItem(title:"kclip’i aç",action:#selector(showMain),keyEquivalent:"");show.target=self;menu.addItem(show)
        pauseItem=NSMenuItem(title:"",action:#selector(toggleCapture),keyEquivalent:"");pauseItem.target=self;menu.addItem(pauseItem)
        menu.addItem(.separator())
        let settings=NSMenuItem(title:"Ayarlar…",action:#selector(showSettings),keyEquivalent:",");settings.target=self;menu.addItem(settings)
        let clear=NSMenuItem(title:"Tüm geçmişi sil…",action:#selector(clearHistory),keyEquivalent:"");clear.target=self;menu.addItem(clear)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title:"kclip’ten çık",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q"))
        statusItem.menu=menu;updateMenu()
    }
    private func updateMenu() { pauseItem?.title=prefs.enabled ? "İzlemeyi duraklat" : "İzlemeyi başlat" }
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
    private func lock() {
        locked=true;keyInteraction=false
        mainWindow?.close();settings?.close();monitor.reset()
    }
    private func resumeSession() {
        guard userSessionAvailable() else { return }
        locked=false;monitor.reset()
        // Never automatically read the clipboard or display history on unlock.
    }
    @objc private func showMain() {
        guard userSessionAvailable(),!locked else { return }
        keyInteraction=true
        mainWindow.present()
        refresh()
        keyInteraction=false
    }
    private func toggleWindow() { if mainWindow.window?.isVisible == true { mainWindow.close() } else { showMain() } }
    private func refresh() {
        guard !locked else { mainWindow.forget();return }
        var entries:[HistoryEntry]=[]
        var readable=false
        // Merely opening the UI on first launch does not create a key or read the clipboard.
        if prefs.enabled || FileManager.default.fileExists(atPath:vaultURL.path) {
            do { entries=try repository.read();readable=true;if keyInteraction { errorMessage=nil } }
            catch { errorMessage=error.localizedDescription }
        }
        let text=errorMessage ?? (prefs.enabled ? "İzleme açık · \(entries.count) kayıt · AES-256-GCM + login Keychain · \(prefs.shortcut.label)" : "İzleme kapalı. Başlatınca yalnızca yeni kopyalanan metinler kaydedilir.")
        mainWindow.update(entries:entries,message:text,tracking:prefs.enabled,readable:readable)
        updateMenu()
    }
    private func perform(_ action:() throws -> Void) {
        guard !locked,userSessionAvailable() else { lock();return }
        do { try action();errorMessage=nil }
        catch { errorMessage=error.localizedDescription }
        if mainWindow.window?.isVisible == true { refresh() }
    }
    @objc private func toggleCapture() {
        guard !locked,userSessionAvailable() else { return }
        if prefs.enabled { prefs.enabled=false;monitor.reset();refresh();return }
        let alert=NSAlert();alert.messageText="Pano geçmişini başlat?"
        alert.informativeText="Yeni kopyalanan metinler bu Mac’te şifreli saklanır. Anahtar login Keychain’de tutulur; macOS izin isteyebilir. Hassas olarak işaretlenmeyen parolalar da kaydedilebilir. Ağ erişimi ve bulut yoktur. İlk sürüm yalnızca metin kaydeder."
        alert.addButton(withTitle:"İzlemeyi başlat");alert.addButton(withTitle:"Vazgeç")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        keyInteraction=true;defer { keyInteraction=false }
        do { _ = try repository.read();prefs.enabled=true;errorMessage=nil;monitor.reset() }
        catch { errorMessage=error.localizedDescription }
        refresh()
    }
    private func copy(_ text:String) {
        guard !locked,userSessionAvailable() else { lock();return }
        let board=NSPasteboard.general;board.clearContents();board.setString(text,forType:.string)
        monitor.reset();mainWindow.close()
    }
    @objc private func clearHistory() {
        guard !locked,userSessionAvailable() else { return }
        let alert=NSAlert();alert.alertStyle = .warning;alert.messageText="Tüm geçmiş silinsin mi?"
        alert.informativeText="Bütün kayıtlar şifreli kasadan kaldırılır. Bu işlem geri alınamaz. Sistem panosu ve Time Machine yedekleri değişmez."
        alert.addButton(withTitle:"Tüm geçmişi sil");alert.addButton(withTitle:"Vazgeç")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        perform { try repository.clear() }
    }
    @objc private func showSettings() {
        if settings == nil {
            let controller=SettingsWindow()
            controller.onShortcut={ [weak self] shortcut in try self?.hotkey.replace(with:shortcut) }
            controller.onPreferences={ [weak self] in guard let self else { return };self.repository.policy=self.prefs.policy;if self.prefs.enabled || FileManager.default.fileExists(atPath:self.vaultURL.path) { self.perform { _ = try self.repository.read() } };self.monitor.reset() }
            controller.onReset={ [weak self] in self?.resetVault() }
            settings=controller
        }
        settings?.present()
    }
    private func resetVault() {
        guard !locked,userSessionAvailable() else { return }
        let alert=NSAlert();alert.alertStyle = .critical;alert.messageText="Kasayı ve anahtarını kalıcı sil?"
        alert.informativeText="Bu seçenek kayıp anahtar veya bozuk kasa içindir. Eski geçmiş kurtarılamaz. İzleme kapatılır; yeniden başlatınca yeni bir anahtar oluşturulur."
        alert.addButton(withTitle:"Kasayı sıfırla");alert.addButton(withTitle:"Vazgeç")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        prefs.enabled=false;mainWindow.forget();monitor.reset()
        do {
            if FileManager.default.fileExists(atPath:vaultURL.path) { try FileManager.default.removeItem(at:vaultURL) }
            try keys.remove();errorMessage=nil
        } catch { errorMessage=error.localizedDescription }
        refresh()
    }
    func applicationWillTerminate(_ notification:Notification) { mainWindow?.forget();maintenance?.invalidate() }
}
