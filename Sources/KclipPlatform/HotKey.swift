import AppKit
import Carbon
import KclipCore

public struct Shortcut: Codable, Equatable {
    public var code: UInt32
    public var modifiers: UInt32
    public var label: String
    public init(code: UInt32 = 49, modifiers: UInt32 = UInt32(optionKey), label: String = "⌥ Space") { self.code=code;self.modifiers=modifiers;self.label=label }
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
        guard ShortcutPolicy.valid(keyCode:shortcut.code,modifiers:shortcut.modifiers) else { throw NSError(domain:"kclip",code:1,userInfo:[NSLocalizedDescriptionKey:"⌘, ⌥ veya ⌃ içeren bir kısayol seçin. Temel düzenleme kısayolları kullanılamaz."]) }
        if current == shortcut { return }
        var candidate: EventHotKeyRef?
        let next=serial &+ 1
        let status=RegisterEventHotKey(shortcut.code,shortcut.modifiers,EventHotKeyID(signature:0x4B434C50,id:next),GetApplicationEventTarget(),0,&candidate)
        guard status == noErr,let candidate else { throw NSError(domain:"kclip",code:Int(status),userInfo:[NSLocalizedDescriptionKey:"Bu kısayol kullanılamıyor veya başka bir uygulama tarafından kullanılıyor. Önceki kısayol korundu."]) }
        if let reference { UnregisterEventHotKey(reference) }
        reference=candidate;serial=next;current=shortcut
    }
    deinit { if let reference { UnregisterEventHotKey(reference) };if let handler { RemoveEventHandler(handler) } }
}
