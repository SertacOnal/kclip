import AppKit
import Carbon
import KclipCore

public struct Shortcut: Codable, Equatable {
    public var code: UInt32
    public var modifiers: UInt32
    public var label: String
    public init(code: UInt32 = UInt32(kVK_ANSI_V), modifiers: UInt32 = UInt32(cmdKey | shiftKey), label: String = "⌘⇧V") { self.code=code;self.modifiers=modifiers;self.label=label }
}
public final class HotKey {
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var serial: UInt32=0
    public private(set) var current: Shortcut?
    public var onPress: (() -> Void)?
    public init() {
        var kind=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{ _,event,context in
            guard let context,let event else { return OSStatus(eventNotHandledErr) }
            let object=Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue()
            var hotKeyID=EventHotKeyID()
            GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&hotKeyID)
            guard hotKeyID.signature == 0x4B434C50, hotKeyID.id == object.serial else { return OSStatus(eventNotHandledErr) }
            object.onPress?();return noErr
        },1,&kind,Unmanaged.passUnretained(self).toOpaque(),&handler)
    }
    public func replace(with shortcut: Shortcut) throws {
        guard ShortcutPolicy.valid(keyCode:shortcut.code,modifiers:shortcut.modifiers) else { throw NSError(domain:"kclip",code:1,userInfo:[NSLocalizedDescriptionKey:"Choose a shortcut with ⌘, ⌥ or ⌃. Standard editing shortcuts are reserved."]) }
        if current?.code == shortcut.code && current?.modifiers == shortcut.modifiers { current=shortcut;return }
        var candidate: EventHotKeyRef?
        let next=serial &+ 1
        let status=RegisterEventHotKey(shortcut.code,shortcut.modifiers,EventHotKeyID(signature:0x4B434C50,id:next),GetApplicationEventTarget(),OptionBits(kEventHotKeyExclusive),&candidate)
        guard status == noErr,let candidate else { throw NSError(domain:"kclip",code:Int(status),userInfo:[NSLocalizedDescriptionKey:"Could not take over this shortcut. Another app may hold it exclusively. Release it in that app and try again. Your previous shortcut has been kept."]) }
        if let reference { UnregisterEventHotKey(reference) }
        reference=candidate;serial=next;current=shortcut
    }
    deinit { if let reference { UnregisterEventHotKey(reference) };if let handler { RemoveEventHandler(handler) } }
}
