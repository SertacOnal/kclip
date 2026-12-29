import AppKit

/// Original vector mark: a rounded K made from a paperclip spine and folded ribbon.
enum Brand {
    static let violet=NSColor(srgbRed:0.58,green:0.40,blue:1,alpha:1)
    static let surface=NSColor(srgbRed:0.105,green:0.11,blue:0.135,alpha:1)
    static func image(size:CGFloat, warning:Bool=false) -> NSImage {
        let image=NSImage(size:NSSize(width:size,height:size),flipped:false) { rect in
            let s=rect.width/32
            NSGraphicsContext.saveGraphicsState()
            let transform=NSAffineTransform();transform.scale(by:s);transform.concat()
            let spine=NSBezierPath(roundedRect:NSRect(x:5,y:4,width:8,height:24),xRadius:4,yRadius:4)
            NSGradient(starting:NSColor(srgbRed:0.34,green:0.80,blue:1,alpha:1),ending:violet)!.draw(in:spine,angle:90)
            let ribbon=NSBezierPath();ribbon.move(to:NSPoint(x:24,y:26));ribbon.line(to:NSPoint(x:14,y:16));ribbon.line(to:NSPoint(x:25,y:6));ribbon.lineWidth=7;ribbon.lineCapStyle = .round;ribbon.lineJoinStyle = .round
            NSColor(srgbRed:1,green:0.47,blue:0.65,alpha:1).setStroke();ribbon.stroke()
            if warning { NSColor.systemOrange.setFill();NSBezierPath(ovalIn:NSRect(x:22,y:21,width:10,height:10)).fill() }
            NSGraphicsContext.restoreGraphicsState();return true
        }
        image.isTemplate=false;image.accessibilityDescription=warning ? "kclip save error; recording stopped" : "kclip"
        return image
    }
}
final class PaletteRow: NSTableRowView {
    override func drawSelection(in dirtyRect:NSRect) {
        Brand.violet.withAlphaComponent(0.23).setFill()
        NSBezierPath(roundedRect:bounds.insetBy(dx:5,dy:3),xRadius:8,yRadius:8).fill()
    }
}

final class PreviewScrollView: NSScrollView {
    override func tile() {
        super.tile()
        guard let text=documentView as? NSTextView else { return }
        let width=contentSize.width
        if abs(text.frame.width-width)>0.5 { text.setFrameSize(NSSize(width:width,height:max(contentSize.height,text.frame.height))) }
        let textWidth=max(1,width-2*text.textContainerInset.width)
        if abs((text.textContainer?.containerSize.width ?? 0)-textWidth)>0.5 {
            text.textContainer?.containerSize=NSSize(width:textWidth,height:CGFloat.greatestFiniteMagnitude)
        }
    }
}
