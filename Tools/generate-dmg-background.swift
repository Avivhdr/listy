// The disk image window: the drawer's paper, and an arrow from the app to Applications.
// Usage: swift Tools/generate-dmg-background.swift <output.png> <scale>   (660x400 points)
import AppKit

let out = CommandLine.arguments[1], scale = CGFloat(Double(CommandLine.arguments[2])!)
let w: CGFloat = 660, h: CGFloat = 400
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
let ctx = CGContext(data: nil, width: Int(w * scale), height: Int(h * scale), bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.translateBy(x: 0, y: h * scale); ctx.scaleBy(x: scale, y: -scale)
let paper = CGGradient(colorsSpace: space, colors: [color(0xFBF8EC), color(0xEEE4D0)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(paper, start: .zero, end: CGPoint(x: 0, y: h), options: [])

// A highlighter stroke between the two icons, with the arrow on it.
let stroke = CGMutablePath()
stroke.move(to: CGPoint(x: 276, y: 178)); stroke.addLine(to: CGPoint(x: 384, y: 175))
stroke.addQuadCurve(to: CGPoint(x: 385, y: 204), control: CGPoint(x: 390, y: 190))
stroke.addLine(to: CGPoint(x: 278, y: 206)); stroke.addQuadCurve(to: CGPoint(x: 276, y: 178), control: CGPoint(x: 271, y: 192))
ctx.addPath(stroke); ctx.setFillColor(color(0xFFD23F)); ctx.fillPath()
ctx.setStrokeColor(color(0x1E1B16)); ctx.setLineWidth(3); ctx.setLineCap(.round); ctx.setLineJoin(.round)
ctx.move(to: CGPoint(x: 294, y: 191)); ctx.addLine(to: CGPoint(x: 366, y: 190))
ctx.move(to: CGPoint(x: 356, y: 181)); ctx.addLine(to: CGPoint(x: 366, y: 190)); ctx.addLine(to: CGPoint(x: 357, y: 199))
ctx.strokePath()

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
rep.size = NSSize(width: w, height: h)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
