import AppKit
import Carbon
import ServiceManagement
import KclipPlatform

final class SettingsWindow: NSWindowController, NSWindowDelegate {
    private let prefs=Preferences()
    private let recordingControl=NSButton(title:"Recording on ▾",target:nil,action:nil)
    var onRecordingControl:((NSView)->Void)?
    private let record=NSButton(title:"",target:nil,action:nil)
    private let message=NSTextField(wrappingLabelWithString:"")
    private let count=NSPopUpButton()
    private let days=NSPopUpButton()
    private let excluded=NSTextView()
    private let login=NSButton(checkboxWithTitle:"Launch kclip at login",target:nil,action:nil)
    private var pages:[NSView]=[]
    private var tabButtons:[NSButton]=[]
    private var eventMonitor: Any?
    private(set) var isRecording=false
    var onShortcut: ((Shortcut)throws->Void)?
    var onPreferences: (()->Bool)?
    var onDirectPastePermission:(()->Void)?
    var onCheckPastePermission:((@escaping (Bool,String?)->Void)->Void)?
    private let pasteStatus=NSTextField(wrappingLabelWithString:"Checking…")
    private let pasteHelp=NSTextField(wrappingLabelWithString:"")
    private let pasteAccess=NSButton(title:"Open macOS Settings…",target:nil,action:nil)
    private let startupStatus=NSTextField(wrappingLabelWithString:"")
    private var permissionCheck=UUID()
    var onReset: (()->Void)?
    var onUpdateStarted: (()->Void)?
    private var openingTerminal=false
    init() {
        let window=NSWindow(contentRect:NSRect(x:0,y:0,width:840,height:760),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.appearance=NSAppearance(named:.darkAqua);window.backgroundColor=Brand.surface
        window.title="kclip Settings";window.titlebarAppearsTransparent=true;window.isReleasedWhenClosed=false
        super.init(window:window);window.delegate=self
        let root=NSView();window.contentView=root
        func text(_ value:String,_ size:CGFloat=13,_ weight:NSFont.Weight = .regular,_ secondary:Bool=false)->NSTextField {
            let label=NSTextField(wrappingLabelWithString:value);label.font = .systemFont(ofSize:size,weight:weight)
            label.textColor=secondary ? .secondaryLabelColor : .labelColor;return label
        }
        func vertical(_ views:[NSView],spacing:CGFloat=12)->NSStackView {
            let stack=NSStackView(views:views);stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=spacing
            for view in views {view.widthAnchor.constraint(equalTo:stack.widthAnchor).isActive=true}
            return stack
        }
        func card(_ views:[NSView],tinted:Bool=false)->NSView {
            let box=NSView();box.wantsLayer=true;box.layer?.cornerRadius=12
            box.layer?.backgroundColor=(tinted ? Brand.violet.withAlphaComponent(0.13) : NSColor.white.withAlphaComponent(0.035)).cgColor
            box.layer?.borderColor=NSColor.white.withAlphaComponent(0.065).cgColor;box.layer?.borderWidth=1
            let stack=vertical(views);stack.translatesAutoresizingMaskIntoConstraints=false;box.addSubview(stack)
            NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:box.leadingAnchor,constant:20),stack.trailingAnchor.constraint(equalTo:box.trailingAnchor,constant:-20),stack.topAnchor.constraint(equalTo:box.topAnchor,constant:18),stack.bottomAnchor.constraint(equalTo:box.bottomAnchor,constant:-18)])
            return box
        }
        func row(_ title:String,_ control:NSView)->NSView {
            let label=text(title,12,.medium,true);label.widthAnchor.constraint(equalToConstant:130).isActive=true
            let row=NSStackView(views:[label,control]);row.orientation = .horizontal;row.spacing=18;row.alignment = .centerY
            control.widthAnchor.constraint(equalTo:row.widthAnchor,constant:-148).isActive=true
            return row
        }
        func heading(_ title:String,_ subtitle:String)->NSView {vertical([text(title,23,.semibold),text(subtitle,12,.regular,true)],spacing:5)}
        let tabs=NSStackView();tabs.orientation = .horizontal;tabs.spacing=8;tabs.translatesAutoresizingMaskIntoConstraints=false
        for (index,item) in [("General","gearshape"),("History","clock.arrow.circlepath"),("Privacy","lock.shield"),("Permissions","checkmark.shield"),("Updates","arrow.down.circle")].enumerated() {
            let button=NSButton(title:item.0,target:self,action:#selector(changePage(_:)))
            button.image=NSImage(systemSymbolName:item.1,accessibilityDescription:nil)?.withSymbolConfiguration(.init(pointSize:23,weight:.regular))
            button.imagePosition = .imageAbove;button.isBordered=false;button.font = .systemFont(ofSize:12,weight:.semibold)
            button.tag=index;button.wantsLayer=true;button.layer?.cornerRadius=10;button.setAccessibilityLabel(item.0 + " settings")
            button.widthAnchor.constraint(equalToConstant:104).isActive=true;button.heightAnchor.constraint(equalToConstant:66).isActive=true
            tabs.addArrangedSubview(button);tabButtons.append(button)
        }
        root.addSubview(tabs)
        let separator=NSBox();separator.boxType = .separator;separator.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(separator)
        let host=NSView();host.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(host)
        message.textColor = .secondaryLabelColor;message.font = .systemFont(ofSize:11);message.maximumNumberOfLines=2
        message.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(message)
        NSLayoutConstraint.activate([tabs.centerXAnchor.constraint(equalTo:root.centerXAnchor),tabs.topAnchor.constraint(equalTo:root.topAnchor,constant:10),separator.topAnchor.constraint(equalTo:tabs.bottomAnchor,constant:14),separator.leadingAnchor.constraint(equalTo:root.leadingAnchor),separator.trailingAnchor.constraint(equalTo:root.trailingAnchor),host.topAnchor.constraint(equalTo:separator.bottomAnchor,constant:28),host.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:78),host.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-78),host.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-56),message.leadingAnchor.constraint(equalTo:host.leadingAnchor),message.trailingAnchor.constraint(equalTo:host.trailingAnchor),message.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-18)])

        record.title=prefs.shortcut.label + "  ·  Change";record.bezelStyle = .rounded;record.target=self;record.action=#selector(recordShortcut)
        record.font = .systemFont(ofSize:15,weight:.semibold);record.heightAnchor.constraint(equalToConstant:38).isActive=true
        record.setAccessibilityLabel("Change the launch shortcut")
        login.state=SMAppService.mainApp.status == .enabled ? .on : .off;login.target=self;login.action=#selector(loginChanged)
        let brandIcon=NSImageView();brandIcon.image=Brand.image(size:42);brandIcon.widthAnchor.constraint(equalToConstant:42).isActive=true;brandIcon.heightAnchor.constraint(equalToConstant:42).isActive=true
        let version=Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "Unknown"
        let build=Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "Unknown"
        let brandCopy=vertical([text("A little shortcut to your day.",16,.semibold),text("Your clipboard history, always close at hand.",12,.regular,true),text("Version \(version) (build \(build))",11,.regular,true)],spacing:5)
        let banner=NSStackView(views:[brandIcon,brandCopy]);banner.spacing=18
        let takeover=NSButton(title:"Use ⌘⇧V & take over",target:self,action:#selector(useDefaultShortcut))
        takeover.bezelStyle = .rounded;takeover.contentTintColor=Brand.violet
        let takeoverRow=NSStackView(views:[NSView(),takeover]);takeoverRow.orientation = .horizontal
        recordingControl.bezelStyle = .rounded;recordingControl.target=self;recordingControl.action=#selector(recordingPressed)
        recordingControl.setAccessibilityLabel("Recording controls")
        let general=vertical([
            heading("General","Make kclip part of your everyday workflow."),
            card([banner],tinted:true),
            card([row("Startup",login),row("Recording",recordingControl),row("Clipboard shortcut",record),takeoverRow,text("Takes priority over shared shortcuts while kclip is running. If another app reserves the shortcut exclusively, release it there first. You can choose a different shortcut above.",11,.regular,true)]),
            card([text("Ready when you are",13,.semibold),text("Use your shortcut to open kclip from any app. Search your history, then press Return or click an entry to paste into your previous app.",12,.regular,true)]),
            text("Startup and shortcut changes are saved automatically.",11,.regular,true)
        ],spacing:18)

        count.addItems(withTitles:["50","100","250","500","1000"]);count.selectItem(withTitle:String(prefs.count));count.setAccessibilityLabel("Maximum history entries")
        days.addItems(withTitles:["1","7","30","90"]);days.selectItem(withTitle:String(prefs.days));days.setAccessibilityLabel("History retention in days")
        let limits=NSStackView(views:[text("Keep up to",12,.medium,true),count,text("items for",12,.regular,true),days,text("days",12,.regular,true),NSView()]);limits.spacing=10
        excluded.isRichText=false;excluded.font = .monospacedSystemFont(ofSize:12,weight:.regular);excluded.string=prefs.exclusions.sorted().joined(separator:"\n")
        excluded.setAccessibilityLabel("Excluded applications");excluded.textContainerInset=NSSize(width:10,height:10)
        excluded.backgroundColor=Brand.surface;excluded.isVerticallyResizable=true;excluded.isHorizontallyResizable=false
        excluded.autoresizingMask=[.width];excluded.textContainer?.widthTracksTextView=true
        let scroll=NSScrollView();scroll.documentView=excluded;scroll.hasVerticalScroller=true;scroll.borderType = .noBorder
        scroll.wantsLayer=true;scroll.layer?.cornerRadius=8;scroll.heightAnchor.constraint(equalToConstant:116).isActive=true
        let save=NSButton(title:"Save history settings",target:self,action:#selector(savePreferences));save.bezelStyle = .rounded;save.contentTintColor=Brand.violet
        let saveRow=NSStackView(views:[NSView(),save]);saveRow.orientation = .horizontal
        let history=vertical([
            heading("History","Keep what you need. Let the rest go."),
            card([limits,text("Lowering these limits deletes older entries. Maximum size: 64 KiB per entry and 4 MiB in total.",11,.regular,true)]),
            card([text("Excluded applications",13,.semibold),text("Enter one application bundle ID per line.",11,.regular,true),scroll]),
            saveRow
        ],spacing:16)
        let reset=NSButton(title:"Reset vault…",target:self,action:#selector(resetVault));reset.bezelStyle = .rounded;reset.contentTintColor = .systemRed
        let resetRow=NSStackView(views:[text("Locked or damaged vault?",13,.medium),NSView(),reset]);resetRow.orientation = .horizontal
        pasteAccess.target=self;pasteAccess.action=#selector(directPastePermission);pasteAccess.bezelStyle = .rounded
        pasteStatus.font = .systemFont(ofSize:13,weight:.semibold)
        pasteHelp.font = .systemFont(ofSize:12);pasteHelp.textColor = .secondaryLabelColor
        startupStatus.font = .systemFont(ofSize:12);startupStatus.textColor = .secondaryLabelColor
        let recheck=NSButton(title:"Check again",target:self,action:#selector(refreshPermissions));recheck.bezelStyle = .rounded
        let accessActions=NSStackView(views:[pasteAccess,recheck,NSView()]);accessActions.spacing=12
        let startupSettings=NSButton(title:"Open Login Items…",target:self,action:#selector(openLoginItems));startupSettings.bezelStyle = .rounded
        let permissions=vertical([
            heading("Permissions","See what is ready and finish setup when needed."),
            card([text("Direct paste",15,.semibold),pasteStatus,pasteHelp,accessActions],tinted:true),
            card([text("Launch at login · Optional",13,.semibold),startupStatus,startupSettings]),
            card([text("Clipboard & encrypted history",13,.semibold),text("Clipboard history does not need Accessibility access. The login Keychain may ask you to allow kclip when opening encrypted history, especially after an update. That approval is handled by macOS when needed.",12,.regular,true)]),
            text("Checks run when Settings opens and when you return to this window. macOS requires you to enable access yourself.",11,.regular,true)
        ],spacing:16)
        let privacy=vertical([
            heading("Privacy","Stored on your Mac. Under your control."),
            card([text("Encrypted & local",15,.semibold),text("History is encrypted with AES-256-GCM. The key is stored in your login Keychain. No cloud, analytics or network access.",12,.regular,true)],tinted:true),
            card([text("Your login Keychain",13,.semibold),text("Each macOS account creates its own random encryption key in its Keychain. Your login password is never collected. Ad-hoc builds or a signing identity change may require approval again.",12,.regular,true),text("Sensitive content",13,.semibold),text("Content marked as sensitive is skipped. The source is inferred from the frontmost app; not all secrets can be detected. Pause recording when needed.",12,.regular,true)]),
            card([resetRow,text("For a lost key or a damaged vault. Resetting permanently deletes the vault and its key. You will be asked to confirm.",11,.regular,true)])
        ],spacing:16)
        let checkUpdate=NSButton(title:"Check for Updates…",target:self,action:#selector(checkForUpdates))
        checkUpdate.bezelStyle = .rounded
        let installUpdate=NSButton(title:"Update & Quit…",target:self,action:#selector(installUpdate))
        installUpdate.bezelStyle = .rounded;installUpdate.contentTintColor=Brand.violet
        let updateActions=NSStackView(views:[checkUpdate,installUpdate,NSView()]);updateActions.spacing=12
        let updates=vertical([
            heading("Updates","Keep kclip up to date with Homebrew."),
            card([text("kclip",18,.semibold),text("Version \(version) (build \(build))",14,.medium)],tinted:true),
            card([text("Homebrew updates",15,.semibold),text("Check for Updates opens Terminal and displays the latest and installed versions. Update & Quit closes kclip, runs its Homebrew upgrade, then reopens the app on success.",12,.regular,true),updateActions]),
            card([text("Your history stays local",13,.semibold),text("Only Terminal and Homebrew access the network for this action. kclip keeps its network sandbox. Updates preserve your encrypted history and Keychain key.",12,.regular,true)]),
            text("Homebrew must be installed. A matching manual installation can be adopted; if Homebrew reports a conflict, it leaves the app unchanged. Progress and errors appear in Terminal.",11,.regular,true)
        ],spacing:16)
        pages=[general,history,privacy,permissions,updates]
        for page in pages {
            page.translatesAutoresizingMaskIntoConstraints=false;host.addSubview(page)
            NSLayoutConstraint.activate([page.leadingAnchor.constraint(equalTo:host.leadingAnchor),page.trailingAnchor.constraint(equalTo:host.trailingAnchor),page.topAnchor.constraint(equalTo:host.topAnchor),page.bottomAnchor.constraint(lessThanOrEqualTo:host.bottomAnchor)])
        }
        selectPage(0)
        eventMonitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] event in
            guard let self,self.isRecording,self.window?.isKeyWindow==true else { return event }
            if event.keyCode==53 { self.finishRecording();return nil }
            let flags=event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            var mods: UInt32=0;var label=""
            if flags.contains(.control) { mods |= UInt32(controlKey);label += "⌃" }
            if flags.contains(.option) { mods |= UInt32(optionKey);label += "⌥" }
            if flags.contains(.shift) { mods |= UInt32(shiftKey);label += "⇧" }
            if flags.contains(.command) { mods |= UInt32(cmdKey);label += "⌘" }
            label += event.keyCode==49 ? " Space" : (event.charactersIgnoringModifiers?.uppercased() ?? "Key \(event.keyCode)")
            self.acceptShortcut(Shortcut(code:UInt32(event.keyCode),modifiers:mods,label:label))
            return nil
        }
    }
    func updateRecording(_ summary:String) { recordingControl.title=String(summary.prefix(100)) + " ▾";recordingControl.toolTip=summary }
    @objc private func checkForUpdates() { openHomebrewAction(update:false) }
    @objc private func installUpdate() { openHomebrewAction(update:true) }
    private func openHomebrewAction(update:Bool) {
        guard !openingTerminal else { return }
        let name=update ? "Update-kclip" : "Check-for-Updates"
        guard let script=Bundle.main.url(forResource:name,withExtension:"command",subdirectory:"Updates"),
              let terminal=NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.apple.Terminal") else {
            message.stringValue="Could not find Terminal or the bundled update command.";return
        }
        openingTerminal=true
        message.stringValue="Opening Terminal…"
        let configuration=NSWorkspace.OpenConfiguration();configuration.activates=true
        NSWorkspace.shared.open([script],withApplicationAt:terminal,configuration:configuration) { [weak self] _,error in
            DispatchQueue.main.async {
                guard let self else { return };self.openingTerminal=false
                if let error { self.message.stringValue="Could not open Terminal: " + error.localizedDescription }
                else if update { self.onUpdateStarted?() }
                else { self.message.stringValue="The update check is running in Terminal. Its result will appear there." }
            }
        }
    }
    @objc private func recordingPressed() { onRecordingControl?(recordingControl) }
    func acceptShortcut(_ shortcut:Shortcut) {
        do {
            try onShortcut?(shortcut)
            prefs.shortcut=shortcut;message.stringValue="Shortcut active: " + shortcut.label + " · kclip has priority over shared shortcuts."
        } catch { message.stringValue=error.localizedDescription }
        finishRecording()
    }
    @objc private func useDefaultShortcut() { acceptShortcut(Shortcut()) }
    @objc private func changePage(_ sender:NSButton) {
        if isRecording { finishRecording();message.stringValue="" }
        window?.makeFirstResponder(window?.contentView)
        selectPage(sender.tag)
        if sender.tag == 3 {refreshPermissions()}
    }
    private func selectPage(_ index:Int) {
        for (i,page) in pages.enumerated() { page.isHidden=i != index }
        for (i,button) in tabButtons.enumerated() {
            button.state=i == index ? .on : .off
            button.layer?.backgroundColor=(i == index ? NSColor.white.withAlphaComponent(0.08) : NSColor.clear).cgColor
            button.contentTintColor=i == index ? .labelColor : .secondaryLabelColor
        }
    }
    required init?(coder:NSCoder) { fatalError("not implemented") }
    func present() { window?.center();showWindow(nil);NSApp.activate(ignoringOtherApps:true);window?.makeKeyAndOrderFront(nil) }
    @objc private func recordShortcut() { isRecording=true;record.title="Press a shortcut… (Esc to cancel)";message.stringValue="Choose a key together with ⌘, ⌥ or ⌃.";window?.makeFirstResponder(window?.contentView) }
    private func finishRecording() { isRecording=false;record.title=prefs.shortcut.label + "  ·  Change" }
    @objc private func savePreferences() {
        prefs.count=Int(count.titleOfSelectedItem ?? "100") ?? 100
        prefs.days=Int(days.titleOfSelectedItem ?? "7") ?? 7
        prefs.exclusions=Set(excluded.string.components(separatedBy:.newlines).map { $0.trimmingCharacters(in:.whitespacesAndNewlines) }.filter { !$0.isEmpty })
        let applied=onPreferences?() ?? true
        message.stringValue=applied ? "History settings saved." : "Settings saved, but older entries could not be removed. Check the error in the main window."
    }
    @objc private func loginChanged() {
        do {
            if login.state == .on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            if SMAppService.mainApp.status == .requiresApproval { message.stringValue="Approval is required in macOS System Settings → General → Login Items." }
            else { message.stringValue="Launch at login setting updated." }
        } catch { login.state=SMAppService.mainApp.status == .enabled ? .on : .off;message.stringValue="Could not update launch at login: \(error.localizedDescription)" }
    }
    @objc private func directPastePermission() { onDirectPastePermission?() }
    @objc private func openLoginItems() { SMAppService.openSystemSettingsLoginItems() }
    @objc private func refreshPermissions() {
        let token=UUID();permissionCheck=token
        pasteStatus.stringValue="Checking direct-paste access…";pasteStatus.textColor = .secondaryLabelColor
        pasteAccess.isEnabled=false
        switch SMAppService.mainApp.status {
        case .enabled: startupStatus.stringValue="Enabled — kclip starts when you log in."
        case .requiresApproval: startupStatus.stringValue="Approval needed — enable kclip in macOS Login Items."
        case .notRegistered: startupStatus.stringValue="Off — turn on Launch kclip at login in General if you want it."
        case .notFound: startupStatus.stringValue="Unavailable — keep kclip in Applications and try again."
        @unknown default: startupStatus.stringValue="Status unavailable — check macOS Login Items."
        }
        login.state=SMAppService.mainApp.status == .enabled ? .on : .off
        guard let check=onCheckPastePermission else {
            pasteStatus.stringValue="Check unavailable";pasteHelp.stringValue="Close Settings and try again.";return
        }
        check { [weak self] allowed,error in
            guard let self,self.permissionCheck == token else {return}
            self.pasteAccess.isEnabled = !allowed
            if let error {
                self.pasteStatus.stringValue="Could not check access";self.pasteStatus.textColor = .systemOrange
                self.pasteHelp.stringValue=error + " Quit and reopen kclip, then check again."
                self.pasteAccess.isEnabled=false
            } else if allowed {
                self.pasteStatus.stringValue="Allowed — direct paste is ready";self.pasteStatus.textColor = .systemGreen
                self.pasteHelp.stringValue="Select an entry with Return or a click to paste into your previous app."
            } else {
                self.pasteStatus.stringValue="Access needed — direct paste is unavailable";self.pasteStatus.textColor = .systemOrange
                self.pasteHelp.stringValue="Open macOS Settings and enable kclip under Accessibility (Device Control and Data Access on newer macOS versions). Authenticate if asked, then return here. If already enabled after a local update, turn kclip off and on again; reopen kclip if needed. This lets kclip send Command-V to your previous app."
            }
        }
    }
    func showPermissions(note:String) {
        message.stringValue=note;selectPage(3);refreshPermissions()
    }
    func windowDidBecomeKey(_ notification:Notification) {refreshPermissions()}
    @objc private func resetVault() { onReset?() }
    func windowWillClose(_ notification:Notification) { finishRecording() }
    deinit { if let eventMonitor { NSEvent.removeMonitor(eventMonitor) } }
}
