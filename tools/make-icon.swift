import AppKit

// Draws the app icon: a white handset on a green square (iOS rounds the corners itself).
//   swiftc tools/make-icon.swift -o make-icon && ./make-icon out.png
let size = 1024
let space = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let top = CGColor(red: 0.30, green: 0.85, blue: 0.39, alpha: 1)
let bottom = CGColor(red: 0.12, green: 0.62, blue: 0.27, alpha: 1)
let gradient = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
let config = NSImage.SymbolConfiguration(pointSize: 560, weight: .regular)
let base = NSImage(systemSymbolName: "phone.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
// white: draw the symbol as a mask over a white fill
let white = NSImage(size: base.size, flipped: false) { rect in
    base.draw(in: rect)
    NSColor.white.set()
    rect.fill(using: .sourceAtop)
    return true
}
let s = white.size
white.draw(in: NSRect(x: (CGFloat(size) - s.width) / 2, y: (CGFloat(size) - s.height) / 2,
                      width: s.width, height: s.height))
NSGraphicsContext.restoreGraphicsState()

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
