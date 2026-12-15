import AppKit
let output = URL(fileURLWithPath: CommandLine.arguments[1])
for base in [16,32,128,256,512] {
    for scale in 1...2 {
        let n = base * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: CGFloat(n)/100, y: CGFloat(n)/100)
        let tile = NSBezierPath(roundedRect: NSRect(x:9,y:9,width:82,height:82), xRadius:19, yRadius:19)
        NSGradient(starting: NSColor(srgbRed:0.12,green:0.18,blue:0.38,alpha:1),
                   ending: NSColor(srgbRed:0.16,green:0.41,blue:0.62,alpha:1))!.draw(in:tile,angle:60)
        for i in 0...6 {
            let angle = CGFloat(i) * .pi / 3
            let d: CGFloat = i == 6 ? 0 : 22
            let r: CGFloat = i == 6 ? 10 : 8.5
            let point = NSPoint(x:50+d*cos(angle),y:50+d*sin(angle))
            (i == 1 ? NSColor.systemRed : NSColor.white.withAlphaComponent(i == 6 ? 1 : 0.88)).setFill()
            NSBezierPath(ovalIn:NSRect(x:point.x-r,y:point.y-r,width:r*2,height:r*2)).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let file = "icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(file))
    }
}
