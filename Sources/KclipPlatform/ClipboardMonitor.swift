import AppKit
import KclipCore

public final class ClipboardMonitor {
    private var timer: Timer?
    private let board: NSPasteboard
    private var gate: CaptureGate
    public init(board: NSPasteboard = .general) { self.board=board;self.gate=CaptureGate(initial:board.changeCount) }
    public var active: () -> Bool = { false }
    public var exclusions: () -> Set<String> = { [] }
    public var onText: ((String,String?) -> Void)?
    public func start() {
        reset()
        timer=Timer.scheduledTimer(withTimeInterval:0.75,repeats:true) { [weak self] _ in self?.poll() }
        timer?.tolerance=0.15
    }
    public func reset() { gate.reset(board.changeCount) }
    public func poll() {
        let change=board.changeCount
        guard active() else { gate.reset(change);return }
        guard change != gate.lastChange else { return }
        let source=NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let types=Set((board.types ?? []).map(\.rawValue))
        guard gate.shouldCapture(change:change,active:true,types:types,source:source,exclusions:exclusions()) else { return }
        guard let data=board.data(forType:.string),data.count <= 65536,
              let text=String(data:data,encoding:.utf8),board.changeCount==change else { return }
        onText?(text,source)
    }
    deinit { timer?.invalidate() }
}
