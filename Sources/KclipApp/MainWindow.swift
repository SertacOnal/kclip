import AppKit
import KclipCore

final class MainWindow: NSWindowController, NSSearchFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    private let search=NSSearchField()
    private let table=NSTableView()
    private let status=NSTextField(wrappingLabelWithString:"")
    private let copyResult=NSButton()
    private let empty=NSTextField(wrappingLabelWithString:"")
    private let remove=NSButton(title:"Seçileni sil",target:nil,action:nil)
    private let retry=NSButton(title:"Yeniden dene",target:nil,action:nil)
    private let clear=NSButton(title:"Tümünü sil",target:nil,action:nil)
    private let start=NSButton(title:"İzlemeyi başlat",target:nil,action:nil)
    private var entries: [HistoryEntry]=[]
    private var visible: [HistoryEntry]=[]
    private var result: String?
    private var keyMonitor: Any?
    var onCopy: ((String)->Void)?
    var onDelete: ((Set<UUID>)->Void)?
    var onClear: (()->Void)?
    var onRetry: (()->Void)?
    var onStart: (()->Void)?
    var onSettings: (()->Void)?
    var onClose: (()->Void)?
    init() {
        let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:680,height:560),styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
        panel.title="kclip";panel.minSize=NSSize(width:560,height:440);panel.isReleasedWhenClosed=false
        panel.level = .floating;panel.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary]
        super.init(window:panel);panel.delegate=self
        let root=NSView();panel.contentView=root
        let title=NSTextField(labelWithString:"kclip")
        title.font = .systemFont(ofSize:26,weight:.bold)
        let subtitle=NSTextField(labelWithString:"Pano geçmişin. Sadece senin Mac’inde.")
        subtitle.textColor = .secondaryLabelColor
        let settings=NSButton(title:"Ayarlar",target:self,action:#selector(settingsPressed))
        settings.bezelStyle = .rounded
        let heading=NSStackView(views:[title,NSView(),settings]);heading.orientation = .horizontal
        search.placeholderString="Geçmişte ara veya hesapla · 125 × 1,20"
        search.font = .systemFont(ofSize:18);search.delegate=self;search.sendsSearchStringImmediately=true
        search.setAccessibilityLabel("Geçmişte ara veya hesapla")
        copyResult.title="";copyResult.target=self;copyResult.action=#selector(copyCalculation);copyResult.bezelStyle = .rounded;copyResult.isHidden=true
        copyResult.contentTintColor = .controlAccentColor
        let col=NSTableColumn(identifier:NSUserInterfaceItemIdentifier("entry"));table.addTableColumn(col)
        table.headerView=nil;table.rowHeight=60;table.allowsMultipleSelection=true;table.usesAlternatingRowBackgroundColors=true
        table.delegate=self;table.dataSource=self;table.target=self;table.doubleAction=#selector(copySelected)
        table.setAccessibilityLabel("Pano geçmişi; çoklu seçim için Command veya Shift kullanın")
        let scroll=NSScrollView();scroll.documentView=table;scroll.hasVerticalScroller=true;scroll.drawsBackground=false
        scroll.borderType = .bezelBorder
        empty.textColor = .secondaryLabelColor;empty.alignment = .center;empty.maximumNumberOfLines=3
        status.font = .systemFont(ofSize:11);status.textColor = .secondaryLabelColor;status.maximumNumberOfLines=3
        remove.target=self;remove.action=#selector(deleteSelected);remove.bezelStyle = .rounded
        clear.target=self;clear.action=#selector(clearPressed);clear.bezelStyle = .rounded
        start.target=self;start.action=#selector(startPressed);start.bezelStyle = .rounded
        retry.target=self;retry.action=#selector(retryPressed);retry.bezelStyle = .rounded;retry.isHidden=true
        let footer=NSStackView(views:[remove,clear,retry,NSView(),start]);footer.orientation = .horizontal
        let hint=NSTextField(labelWithString:"↑↓ seç  ·  Enter kopyala  ·  ⌘V yapıştır  ·  ⌘/Shift ile çoklu seç")
        hint.font = .systemFont(ofSize:11);hint.textColor = .tertiaryLabelColor
        let stack=NSStackView(views:[heading,subtitle,search,copyResult,scroll,empty,status,footer,hint])
        stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=12;stack.translatesAutoresizingMaskIntoConstraints=false
        root.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:20),stack.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-20),stack.topAnchor.constraint(equalTo:root.topAnchor,constant:18),stack.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-16)])
        for view in [heading,search,copyResult,scroll,empty,status,footer] { view.widthAnchor.constraint(equalTo:stack.widthAnchor).isActive=true }
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant:120).isActive=true
        search.heightAnchor.constraint(equalToConstant:36).isActive=true
        scroll.setContentHuggingPriority(.defaultLow,for:.vertical)
        keyMonitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] event in
            guard let self,self.window?.isKeyWindow==true else { return event }
            if event.keyCode==53 { self.close();return nil }
            let responder=self.window?.firstResponder
            let navigating = responder === self.table || responder === self.search || responder === self.search.currentEditor()
            guard navigating else { return event }
            if event.keyCode==36 || event.keyCode==76 { self.copyCurrent();return nil }
            if event.keyCode==125 || event.keyCode==126 {
                if !event.modifierFlags.contains(.shift) && !event.modifierFlags.contains(.command) {
                    self.moveSelection(event.keyCode==125 ? 1 : -1);return nil
                }
            }
            return event
        }
    }
    required init?(coder:NSCoder) { fatalError("not implemented") }
    func present() { window?.center();showWindow(nil);NSApp.activate(ignoringOtherApps:true);window?.makeKeyAndOrderFront(nil);window?.makeFirstResponder(search) }
    func update(entries: [HistoryEntry],message:String,tracking:Bool,readable:Bool,failed:Bool) {
        let selected=Set(table.selectedRowIndexes.compactMap { visible.indices.contains($0) ? visible[$0].id : nil })
        self.entries=entries;status.stringValue=message;retry.isHidden = !failed
        start.title=tracking ? "İzlemeyi duraklat" : "İzlemeyi başlat"
        clear.isEnabled=readable && !entries.isEmpty
        refresh(selected:selected)
    }
    func forget() { entries=[];visible=[];result=nil;search.stringValue="";copyResult.title="";copyResult.isHidden=true;table.reloadData() }
    func controlTextDidChange(_ obj:Notification) { refresh(selected:[]) }
    private func refresh(selected:Set<UUID>) {
        let q=search.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        visible=q.isEmpty ? entries : entries.filter { $0.text.localizedCaseInsensitiveContains(q) }
        table.reloadData()
        let indices=IndexSet(visible.indices.filter { selected.contains(visible[$0].id) })
        if !indices.isEmpty { table.selectRowIndexes(indices,byExtendingSelection:false) }
        else if !visible.isEmpty { table.selectRowIndexes(IndexSet(integer:0),byExtendingSelection:false) }
        let normalized=q.replacingOccurrences(of:"×",with:"*").replacingOccurrences(of:"÷",with:"/")
        result=(try? Calculator.evaluate(normalized)).map(Calculator.formatted)
        copyResult.isHidden=result == nil
        copyResult.title=result.map { "= \($0)     ·     Sonucu kopyala" } ?? ""
        empty.isHidden = !visible.isEmpty
        empty.stringValue=entries.isEmpty ? "Geçmiş henüz boş. İzlemeyi başlatıp yeni bir metin kopyalayın.\nHesap makinesi izleme kapalıyken de çalışır." : "Bu aramaya uyan kayıt yok."
        selectionChanged()
    }
    func numberOfRows(in tableView:NSTableView) -> Int { visible.count }
    func tableView(_ tableView:NSTableView,viewFor tableColumn:NSTableColumn?,row:Int) -> NSView? {
        guard visible.indices.contains(row) else { return nil }
        let e=visible[row]
        let body=NSTextField(labelWithString:String(e.text.prefix(180)).replacingOccurrences(of:"\n",with:" ↵ "))
        body.font = .systemFont(ofSize:14,weight:.medium);body.lineBreakMode = .byTruncatingTail
        let date=e.date.formatted(date:.abbreviated,time:.shortened)
        let meta=NSTextField(labelWithString:date + (e.source.map { "  ·  \($0)" } ?? ""))
        meta.font = .systemFont(ofSize:10);meta.textColor = .secondaryLabelColor;meta.lineBreakMode = .byTruncatingMiddle
        let stack=NSStackView(views:[body,meta]);stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=4;stack.edgeInsets=NSEdgeInsets(top:8,left:8,bottom:6,right:8)
        return stack
    }
    func tableViewSelectionDidChange(_ notification:Notification) { selectionChanged() }
    private func selectionChanged() { remove.isEnabled = !table.selectedRowIndexes.isEmpty;remove.title=table.selectedRowIndexes.count>1 ? "\(table.selectedRowIndexes.count) kaydı sil" : "Seçileni sil" }
    private func moveSelection(_ delta:Int) {
        guard !visible.isEmpty else { return }
        let row=min(visible.count-1,max(0,table.selectedRow+delta));table.selectRowIndexes(IndexSet(integer:row),byExtendingSelection:false);table.scrollRowToVisible(row)
    }
    private func copyCurrent() { if let result { onCopy?(result) } else { copySelected() } }
    @objc private func copyCalculation() { if let result { onCopy?(result) } }
    @objc private func copySelected() { let row=table.selectedRow;guard visible.indices.contains(row) else { return };onCopy?(visible[row].text) }
    @objc private func deleteSelected() { let ids=Set(table.selectedRowIndexes.compactMap { visible.indices.contains($0) ? visible[$0].id : nil });onDelete?(ids) }
    @objc private func clearPressed() { onClear?() }
    @objc private func retryPressed() { onRetry?() }
    @objc private func startPressed() { onStart?() }
    @objc private func settingsPressed() { onSettings?() }
    func windowWillClose(_ notification:Notification) { forget();onClose?() }
    deinit { if let keyMonitor { NSEvent.removeMonitor(keyMonitor) } }
}
