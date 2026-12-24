// Draws the Listy app icon into the asset catalog: an index card with a cut tab and one line
// highlighted, on the drawer's paper. The same drawing as web/favicon.svg.
// Usage: swift Tools/generate-icon.swift [output.appiconset]
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Sources/Listy/Assets.xcassets/AppIcon.appiconset"

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func gradient(_ top: Int, _ bottom: Int) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [color(top), color(bottom)] as CFArray, locations: [0, 1])!
}

func draw(_ ctx: CGContext, small: Bool) {
    // 1024 units, y down. The plate follows Apple's grid: 824 square with a 100 margin.
    let plate = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 22, color: color(0x3C2E10, 0.32))
    ctx.addPath(plate); ctx.setFillColor(color(0xE2D9C2)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(plate); ctx.clip()
    ctx.drawLinearGradient(gradient(0xF1EAD8, 0xD9CEB2), start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
    ctx.restoreGState()

    // The card, in the favicon's 64 unit space.
    ctx.saveGState()
    let k: CGFloat = small ? 11.6 : 10.6
    ctx.translateBy(x: 512 - 32 * k, y: 512 - 33.5 * k)
    ctx.scaleBy(x: k, y: k)

    let edge = CGMutablePath()
    edge.addRoundedRect(in: CGRect(x: 6, y: 18, width: 52, height: 38), cornerWidth: 5, cornerHeight: 5)
    let tab = CGMutablePath()
    tab.addRoundedRect(in: CGRect(x: 6, y: 11, width: 25, height: 24), cornerWidth: 5, cornerHeight: 5)
    let outline = edge.union(tab)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 40, color: color(0x3C2E10, 0.45))
    ctx.addPath(outline); ctx.setFillColor(color(0x1E1B16)); ctx.fillPath()
    ctx.restoreGState()

    let face = CGPath(roundedRect: CGRect(x: 9, y: 21, width: 46, height: 32), cornerWidth: 2, cornerHeight: 2, transform: nil)
    ctx.saveGState()
    ctx.addPath(face); ctx.clip()
    ctx.drawLinearGradient(gradient(0xFFFDF6, 0xF1EAD9), start: CGPoint(x: 32, y: 21), end: CGPoint(x: 32, y: 53), options: [])
    ctx.restoreGState()

    let stroke = CGMutablePath()
    stroke.move(to: CGPoint(x: 13.6, y: 28.5))
    stroke.addLine(to: CGPoint(x: 45, y: 27.4))
    stroke.addQuadCurve(to: CGPoint(x: 45.4, y: 36.6), control: CGPoint(x: 47.2, y: 32))
    stroke.addLine(to: CGPoint(x: 14.1, y: 37.4))
    stroke.addQuadCurve(to: CGPoint(x: 13.6, y: 28.5), control: CGPoint(x: 12.2, y: 33))
    ctx.addPath(stroke); ctx.setFillColor(color(0xFFD23F)); ctx.fillPath()

    ctx.setStrokeColor(color(0x1E1B16)); ctx.setLineCap(.round); ctx.setLineWidth(small ? 4 : 3.2)
    ctx.move(to: CGPoint(x: 18, y: 32.4)); ctx.addLine(to: CGPoint(x: 41, y: 32.4)); ctx.strokePath()
    ctx.move(to: CGPoint(x: 18, y: 44.6)); ctx.addLine(to: CGPoint(x: 47, y: 44.6)); ctx.strokePath()
    ctx.restoreGState()
}

func png(_ size: Int) -> Data {
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = CGFloat(size) / 1024
    ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: s, y: -s)
    draw(ctx, small: size <= 32)
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for size in [16, 32, 64, 128, 256, 512, 1024] { try png(size).write(to: URL(fileURLWithPath: "\(out)/icon_\(size).png")) }
let images = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)].map {
    "    { \"idiom\" : \"mac\", \"size\" : \"\($0.0)x\($0.0)\", \"scale\" : \"\($0.1)x\", \"filename\" : \"icon_\($0.0 * $0.1).png\" }"
}
try "{\n  \"images\" : [\n\(images.joined(separator: ",\n"))\n  ],\n  \"info\" : { \"author\" : \"xcode\", \"version\" : 1 }\n}\n"
    .write(toFile: "\(out)/Contents.json", atomically: true, encoding: .utf8)
print("wrote \(out)")
