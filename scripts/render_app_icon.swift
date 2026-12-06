// Renders SENDUP/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
// Usage: swift scripts/render_app_icon.swift
// Placeholder mark derived from the logo ("UP" on the mint→green plate) until the designer supplies a final icon.
import AppKit
import ImageIO
import CoreText

// SENDUP app icon: navy field + mint→green skewed plate + navy heavy-italic "UP" (from the logo mark).
let size: CGFloat = 1024
let navy = NSColor(srgbRed: 0x11/255, green: 0x18/255, blue: 0x2B/255, alpha: 1)
let mint = NSColor(srgbRed: 0xA8/255, green: 0xF5/255, blue: 0xD1/255, alpha: 1)
let green = NSColor(srgbRed: 0x00/255, green: 0xE8/255, blue: 0x78/255, alpha: 1)

// Opaque RGB context: App Store icons must not contain an alpha channel.
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// Full-bleed navy (iOS applies the rounded mask itself)
ctx.setFillColor(navy.cgColor)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

// Skewed plate, like the logo's gradient block behind "UP"
let plateW: CGFloat = 640, plateH: CGFloat = 420
ctx.saveGState()
ctx.translateBy(x: size / 2, y: size / 2)
ctx.concatenate(CGAffineTransform(a: 1, b: 0, c: 0.32, d: 1, tx: 0, ty: 0))  // italic shear
let plate = CGPath(roundedRect: CGRect(x: -plateW / 2, y: -plateH / 2, width: plateW, height: plateH),
                   cornerWidth: 72, cornerHeight: 72, transform: nil)
ctx.addPath(plate)
ctx.clip()
let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [mint.cgColor, green.cgColor] as CFArray, locations: [0, 1])!
// 110° CSS ≈ left → right, slightly downward
ctx.drawLinearGradient(gradient, start: CGPoint(x: -plateW / 2, y: plateH * 0.18),
                       end: CGPoint(x: plateW / 2, y: -plateH * 0.18), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
ctx.restoreGState()

// "UP" — SF Pro heavy, sheared to match the plate
let font = NSFont.systemFont(ofSize: 330, weight: .black)
let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: navy, .kern: -8]
let text = NSAttributedString(string: "UP", attributes: attrs)
let line = CTLineCreateWithAttributedString(text)
let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
ctx.saveGState()
ctx.translateBy(x: size / 2, y: size / 2)
ctx.concatenate(CGAffineTransform(a: 1, b: 0, c: 0.22, d: 1, tx: 0, ty: 0))
ctx.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
CTLineDraw(line, ctx)
ctx.restoreGState()

let iconDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../SENDUP/Resources/Assets.xcassets/AppIcon.appiconset").standardized
let output = CommandLine.arguments.count > 1 ? URL(fileURLWithPath: CommandLine.arguments[1])
    : iconDir.appendingPathComponent("AppIcon-1024.png")
let url = output as CFURL
let dest = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
let contents = """
{
  "images" : [
    { "filename" : "AppIcon-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}

"""
try! contents.write(to: iconDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("wrote", output.path)
