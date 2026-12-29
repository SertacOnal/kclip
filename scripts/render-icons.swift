let folder="Resources/AppIcon.iconset"
try FileManager.default.createDirectory(atPath:folder,withIntermediateDirectories:true)
for base in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels=base*scale
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
        let r=NSRect(x:0,y:0,width:pixels,height:pixels)
        Brand.surface.setFill();NSBezierPath(roundedRect:r.insetBy(dx:Double(pixels)*0.08,dy:Double(pixels)*0.08),xRadius:Double(pixels)*0.2,yRadius:Double(pixels)*0.2).fill()
        Brand.image(size:CGFloat(pixels)*0.70).draw(in:r.insetBy(dx:Double(pixels)*0.15,dy:Double(pixels)*0.15))
        NSGraphicsContext.restoreGraphicsState()
        let suffix=scale==2 ? "@2x" : ""
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(folder)/icon_\(base)x\(base)\(suffix).png"))
    }
}
