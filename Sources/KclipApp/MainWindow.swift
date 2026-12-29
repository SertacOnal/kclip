import AppKit
import KclipCore

final class MainWindow: NSWindowController, NSSearchFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    private let detail=NSTextView()
    private let detailMeta=NSTextField(labelWithString:"")
    private let countLabel=NSTextField(labelWithString:"HISTORY")
    private let emptyCard=NSView()
    private let search=NSSearchField()
    private let table=NSTableView()
    private let status=NSTextField(wrappingLabelWithString:"")
    private let copyResult=NSButton()
    private let empty=NSTextField(wrappingLabelWithString:"")
    private let remove=NSButton(title:"Delete selected",target:nil,action:nil)
    private let retry=NSButton(title:"Retry",target:nil,action:nil)
    private let clear=NSButton(title:"Delete all",target:nil,action:nil)
    private let start=NSButton(title:"Start recording",target:nil,action:nil)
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
        let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:820,height:540),styleMask:[.titled,.closable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        panel.title="kclip";panel.minSize=NSSize(width:760,height:480);panel.isReleasedWhenClosed=false
        panel.titleVisibility = .hidden;panel.titlebarAppearsTransparent=true
        panel.appearance=NSAppearance(named:.darkAqua);panel.backgroundColor=Brand.surface
        panel.level = .floating;panel.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary]
        super.init(window:panel);panel.delegate=self
        let root=NSView();panel.contentView=root
        func label(_ text:String,_ size:CGFloat,_ weight:NSFont.Weight = .regular)->NSTextField {
            let v=NSTextField(labelWithString:text);v.font = .systemFont(ofSize:size,weight:weight);return v
        }
        func divider()->NSView { let v=NSBox();v.boxType = .separator;return v }
        let logo=NSImageView();logo.image=Brand.image(size:32)
        logo.widthAnchor.constraint(equalToConstant:32).isActive=true
        logo.heightAnchor.constraint(equalToConstant:32).isActive=true
        search.placeholderString="Search history or type a calculation…"
        search.font = .systemFont(ofSize:21,weight:.regular);search.delegate=self;search.sendsSearchStringImmediately=true
        (search.cell as? NSSearchFieldCell)?.searchButtonCell=nil
        search.isBordered=false;search.focusRingType = .none;search.drawsBackground=false
        search.setAccessibilityLabel("Search history or calculate")
        let settings=NSButton(image:NSImage(systemSymbolName:"slider.horizontal.3",accessibilityDescription:"Settings")!,target:self,action:#selector(settingsPressed))
        settings.bezelStyle = .inline;settings.isBordered=false;settings.toolTip="Settings and keyboard shortcut"
        let heading=NSStackView(views:[logo,search,settings]);heading.spacing=14
        heading.heightAnchor.constraint(equalToConstant:56).isActive=true
        copyResult.title="";copyResult.target=self;copyResult.action=#selector(copyCalculation);copyResult.bezelStyle = .rounded;copyResult.isHidden=true
        copyResult.font = .monospacedDigitSystemFont(ofSize:22,weight:.medium);copyResult.contentTintColor=Brand.violet
        copyResult.heightAnchor.constraint(equalToConstant:54).isActive=true
        countLabel.font = .systemFont(ofSize:10,weight:.semibold);countLabel.textColor = .secondaryLabelColor
        let privateLabel=label("Only on this Mac",11);privateLabel.textColor = .secondaryLabelColor
        let section=NSStackView(views:[countLabel,NSView(),privateLabel]);section.orientation = .horizontal
        let col=NSTableColumn(identifier:NSUserInterfaceItemIdentifier("entry"));table.addTableColumn(col)
        table.headerView=nil;table.rowHeight=66;table.allowsMultipleSelection=true;table.backgroundColor=Brand.surface
        table.intercellSpacing=NSSize(width:0,height:2);table.selectionHighlightStyle = .regular
        table.delegate=self;table.dataSource=self;table.target=self;table.doubleAction=#selector(copySelected)
        table.setAccessibilityLabel("Clipboard history; use Command or Shift to select multiple items")
        let scroll=NSScrollView();scroll.documentView=table;scroll.hasVerticalScroller=true;scroll.drawsBackground=false
        detail.isEditable=false;detail.isSelectable=true;detail.drawsBackground=false
        detail.font = .systemFont(ofSize:15);detail.textColor = .labelColor
        detail.textContainerInset=NSSize(width:14,height:14);detail.isHorizontallyResizable=false
        detail.isVerticallyResizable=true;detail.minSize=NSSize(width:0,height:0);detail.maxSize=NSSize(width:CGFloat.greatestFiniteMagnitude,height:CGFloat.greatestFiniteMagnitude)
        detail.autoresizingMask=[.width];detail.textContainer?.widthTracksTextView=false
        let preview=PreviewScrollView();detail.frame=NSRect(x:0,y:0,width:360,height:200);preview.documentView=detail;preview.hasVerticalScroller=true;preview.drawsBackground=false
        detailMeta.font = .systemFont(ofSize:11);detailMeta.textColor = .secondaryLabelColor;detailMeta.lineBreakMode = .byTruncatingMiddle
        let detailTitle=label("PREVIEW",10,.semibold);detailTitle.textColor = .secondaryLabelColor
        let right=NSStackView(views:[detailTitle,preview,detailMeta]);right.orientation = .vertical;right.alignment = .leading;right.spacing=10
        preview.widthAnchor.constraint(equalTo:right.widthAnchor).isActive=true
        detailMeta.widthAnchor.constraint(equalTo:right.widthAnchor).isActive=true
        let vertical=NSBox();vertical.boxType = .separator
        let body=NSStackView(views:[scroll,vertical,right]);body.orientation = .horizontal;body.spacing=16;body.alignment = .height
        scroll.widthAnchor.constraint(equalTo:body.widthAnchor,multiplier:0.47).isActive=true
        right.widthAnchor.constraint(equalTo:body.widthAnchor,multiplier:0.53,constant:-33).isActive=true
        vertical.widthAnchor.constraint(equalToConstant:1).isActive=true
        vertical.heightAnchor.constraint(equalTo:body.heightAnchor).isActive=true
        let content=NSView();body.translatesAutoresizingMaskIntoConstraints=false;content.addSubview(body)
        NSLayoutConstraint.activate([body.leadingAnchor.constraint(equalTo:content.leadingAnchor),body.trailingAnchor.constraint(equalTo:content.trailingAnchor),body.topAnchor.constraint(equalTo:content.topAnchor),body.bottomAnchor.constraint(equalTo:content.bottomAnchor)])
        emptyCard.wantsLayer=true;emptyCard.layer?.backgroundColor=Brand.surface.cgColor;emptyCard.translatesAutoresizingMaskIntoConstraints=false;content.addSubview(emptyCard)
        let hero=NSImageView();hero.image=Brand.image(size:64);hero.heightAnchor.constraint(equalToConstant:64).isActive=true
        let welcome=label("Everything you copy, close at hand.",22,.semibold)
        empty.textColor = .secondaryLabelColor;empty.alignment = .center;empty.font = .systemFont(ofSize:13);empty.maximumNumberOfLines=3
        let example=label("Try a quick calculation:  (125 + 75) × 1.20",12);example.textColor = .tertiaryLabelColor
        let emptyStack=NSStackView(views:[hero,welcome,empty,example]);emptyStack.orientation = .vertical;emptyStack.spacing=16;emptyStack.translatesAutoresizingMaskIntoConstraints=false;emptyCard.addSubview(emptyStack)
        NSLayoutConstraint.activate([emptyCard.leadingAnchor.constraint(equalTo:content.leadingAnchor),emptyCard.trailingAnchor.constraint(equalTo:content.trailingAnchor),emptyCard.topAnchor.constraint(equalTo:content.topAnchor),emptyCard.bottomAnchor.constraint(equalTo:content.bottomAnchor),emptyStack.centerXAnchor.constraint(equalTo:emptyCard.centerXAnchor),emptyStack.centerYAnchor.constraint(equalTo:emptyCard.centerYAnchor),empty.widthAnchor.constraint(equalTo:emptyCard.widthAnchor,constant:-40)])
        status.font = .systemFont(ofSize:11);status.textColor = .secondaryLabelColor;status.maximumNumberOfLines=2
        remove.target=self;remove.action=#selector(deleteSelected)
        clear.target=self;clear.action=#selector(clearPressed)
        start.target=self;start.action=#selector(startPressed)
        retry.target=self;retry.action=#selector(retryPressed);retry.isHidden=true
        for button in [remove,clear,start,retry] {button.bezelStyle = .rounded;button.controlSize = .small;button.font = .systemFont(ofSize:11)}
        start.contentTintColor=Brand.violet
        let footer=NSStackView(views:[remove,clear,retry,NSView(),start]);footer.orientation = .horizontal
        let hint=label("↑ ↓  Navigate     ↵  Copy     ⌘V  Paste",11);hint.textColor = .secondaryLabelColor
        let wordmark=label("kclip",12,.bold);wordmark.textColor=Brand.violet
        let bottom=NSStackView(views:[wordmark,NSView(),hint]);bottom.orientation = .horizontal
        let stack=NSStackView(views:[heading,divider(),section,copyResult,content,divider(),status,footer,bottom])
        stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=12;stack.translatesAutoresizingMaskIntoConstraints=false
        root.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:20),stack.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-20),stack.topAnchor.constraint(equalTo:root.topAnchor,constant:32),stack.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-16)])
        for view in stack.arrangedSubviews { view.widthAnchor.constraint(equalTo:stack.widthAnchor).isActive=true }
        content.heightAnchor.constraint(greaterThanOrEqualToConstant:180).isActive=true
        content.setContentHuggingPriority(.defaultLow,for:.vertical)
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
        start.title=tracking ? "Pause recording" : "Start recording"
        clear.isEnabled=readable && !entries.isEmpty
        refresh(selected:selected)
    }
    func forget() { entries=[];visible=[];result=nil;search.stringValue="";copyResult.title="";copyResult.isHidden=true;table.reloadData();detail.string="";detailMeta.stringValue="" }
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
        copyResult.title=result.map { "= \($0)     ·     Copy result" } ?? ""
        emptyCard.isHidden = !visible.isEmpty
        countLabel.stringValue="HISTORY  ·  \(visible.count)"
        empty.stringValue=entries.isEmpty ? "Your history is empty. Start recording, then copy some text.\nThe calculator works even when recording is off." : "No entries match your search."
        selectionChanged()
    }
    func numberOfRows(in tableView:NSTableView) -> Int { visible.count }
    func tableView(_ tableView:NSTableView,viewFor tableColumn:NSTableColumn?,row:Int) -> NSView? {
        guard visible.indices.contains(row) else { return nil }
        let e=visible[row]
        let body=NSTextField(labelWithString:String(e.text.prefix(180)).replacingOccurrences(of:"\n",with:" ↵ "))
        body.font = .systemFont(ofSize:14,weight:.medium);body.lineBreakMode = .byTruncatingTail
        let date=e.date.formatted(.dateTime.month(.abbreviated).day().year().hour().minute().locale(Locale(identifier:"en")))
        let meta=NSTextField(labelWithString:date + (e.source.map { "  ·  \($0)" } ?? ""))
        meta.font = .systemFont(ofSize:10);meta.textColor = .secondaryLabelColor;meta.lineBreakMode = .byTruncatingMiddle
        let stack=NSStackView(views:[body,meta]);stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=4;stack.edgeInsets=NSEdgeInsets(top:8,left:8,bottom:6,right:8)
        return stack
    }
    func tableViewSelectionDidChange(_ notification:Notification) { selectionChanged() }
    func tableView(_ tableView:NSTableView,rowViewForRow row:Int)->NSTableRowView? { PaletteRow() }
    private func selectionChanged() {
        if visible.indices.contains(table.selectedRow) {
            let entry=visible[table.selectedRow];detail.string=entry.text
            detailMeta.stringValue="\(entry.text.count) characters · " + entry.date.formatted(.dateTime.month(.abbreviated).day().year().hour().minute().locale(Locale(identifier:"en")))
        } else { detail.string="";detailMeta.stringValue="" }
        remove.isEnabled = !table.selectedRowIndexes.isEmpty;remove.title=table.selectedRowIndexes.count>1 ? "Delete \(table.selectedRowIndexes.count) items" : "Delete selected" }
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
