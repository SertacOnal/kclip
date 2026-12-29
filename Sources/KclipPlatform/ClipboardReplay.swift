import AppKit

public protocol ReplayPasteboard {
    @discardableResult func prepareForNewContents(with options:NSPasteboard.ContentsOptions) -> Int
    func setString(_ string:String,forType type:NSPasteboard.PasteboardType) -> Bool
    func setData(_ data:Data?,forType type:NSPasteboard.PasteboardType) -> Bool
}
extension NSPasteboard:ReplayPasteboard {}

public enum ClipboardReplay {
    public static let transientType=NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
    /// Keep replay on this Mac and ask cooperative clipboard managers not to retain it.
    public static func write(_ text:String,to board:ReplayPasteboard) -> Bool {
        board.prepareForNewContents(with:.currentHostOnly)
        guard board.setData(Data(),forType:transientType) else { return false }
        return board.setString(text,forType:.string)
    }
}
