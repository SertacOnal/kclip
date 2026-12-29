import AppKit
import Carbon
import ServiceManagement
import KclipPlatform

final class SettingsWindow: NSWindowController, NSWindowDelegate {
    private let prefs=Preferences()
    private let record=NSButton(title:"",target:nil,action:nil)
    private let message=NSTextField(wrappingLabelWithString:"")
    private let count=NSPopUpButton()
    private let days=NSPopUpButton()
    private let excluded=NSTextView()
    private let login=NSButton(checkboxWithTitle:"Launch kclip at login",target:nil,action:nil)
    private var eventMonitor: Any?
    private(set) var isRecording=false
    var onShortcut: ((Shortcut)throws->Void)?
    var onPreferences: (()->Bool)?
    var onReset: (()->Void)?
    init() {
        let window=NSWindow(contentRect:NSRect(x:0,y:0,width:580,height:620),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.appearance=NSAppearance(named:.darkAqua);window.backgroundColor=Brand.surface
        window.title="kclip · Settings";window.isReleasedWhenClosed=false
        super.init(window:window);window.delegate=self
        let title=NSTextField(labelWithString:"Your settings. Local and simple.");title.font = .systemFont(ofSize:22,weight:.semibold)
        let label=NSTextField(labelWithString:"Launch shortcut")
        record.title=prefs.shortcut.label + "  ·  Change";record.bezelStyle = .rounded;record.target=self;record.action=#selector(recordShortcut)
        record.setAccessibilityLabel("Change the launch shortcut")
        message.textColor = .secondaryLabelColor;message.font = .systemFont(ofSize:11);message.maximumNumberOfLines=3
        count.addItems(withTitles:["50","100","250","500","1000"]);count.selectItem(withTitle:String(prefs.count))
        days.addItems(withTitles:["1","7","30","90"]);days.selectItem(withTitle:String(prefs.days))
        let limits=NSStackView(views:[NSTextField(labelWithString:"Keep up to"),count,NSTextField(labelWithString:"items ·"),days,NSTextField(labelWithString:"days")]);limits.orientation = .horizontal
        let note=NSTextField(wrappingLabelWithString:"Lowering these limits deletes older entries. Maximum size: 64 KiB per entry and 4 MiB in total.")
        note.textColor = .secondaryLabelColor;note.font = .systemFont(ofSize:11)
        let excludedLabel=NSTextField(labelWithString:"Excluded application bundle IDs (one per line)")
        excludedLabel.font = .systemFont(ofSize:12)
        excluded.isRichText=false;excluded.font = .monospacedSystemFont(ofSize:12,weight:.regular);excluded.string=prefs.exclusions.sorted().joined(separator:"\n")
        excluded.setAccessibilityLabel("Excluded applications")
        let scroll=NSScrollView();scroll.documentView=excluded;scroll.hasVerticalScroller=true;scroll.borderType = .bezelBorder
        excluded.isVerticallyResizable=true;excluded.isHorizontallyResizable=false
        excluded.autoresizingMask=[.width];excluded.textContainer?.widthTracksTextView=true
        login.state=SMAppService.mainApp.status == .enabled ? .on : .off
        login.target=self;login.action=#selector(loginChanged)
        let privacy=NSTextField(wrappingLabelWithString:"History is encrypted with AES-256-GCM; the key is stored in your login Keychain. No cloud or network access. This local build has no hardware device binding; macOS may ask for permission again after an update.\n\nContent marked as sensitive is skipped. The source is inferred from the frontmost app; not all secrets can be detected. Pause recording when needed.")
        privacy.font = .systemFont(ofSize:11);privacy.textColor = .secondaryLabelColor
        let save=NSButton(title:"Save history settings",target:self,action:#selector(savePreferences));save.bezelStyle = .rounded
        let reset=NSButton(title:"Reset locked / damaged vault…",target:self,action:#selector(resetVault));reset.bezelStyle = .rounded
        let footer=NSStackView(views:[save,NSView(),reset]);footer.orientation = .horizontal
        let stack=NSStackView(views:[title,label,record,message,limits,note,excludedLabel,scroll,login,privacy,footer])
        stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=14;stack.translatesAutoresizingMaskIntoConstraints=false
        let root=NSView();window.contentView=root;root.addSubview(stack)
        NSLayoutConstraint.activate([stack.topAnchor.constraint(equalTo:root.topAnchor,constant:22),stack.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:22),stack.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-22),stack.bottomAnchor.constraint(lessThanOrEqualTo:root.bottomAnchor,constant:-20),scroll.heightAnchor.constraint(equalToConstant:130)])
        for view in [message,note,scroll,privacy,footer] { view.widthAnchor.constraint(equalTo:stack.widthAnchor).isActive=true }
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
            do {
                let shortcut=Shortcut(code:UInt32(event.keyCode),modifiers:mods,label:label)
                try self.onShortcut?(shortcut)
                self.prefs.shortcut=shortcut;self.message.stringValue="Shortcut saved: \(label)"
            } catch { self.message.stringValue=error.localizedDescription }
            self.finishRecording();return nil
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
    @objc private func resetVault() { onReset?() }
    func windowWillClose(_ notification:Notification) { finishRecording() }
    deinit { if let eventMonitor { NSEvent.removeMonitor(eventMonitor) } }
}
