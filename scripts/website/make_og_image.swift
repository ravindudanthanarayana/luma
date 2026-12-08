// Draws the 1200×630 social preview image for the website.
// Usage: swift scripts/website/make_og_image.swift <icon_1024.png> <output.png>
import AppKit

let args = CommandLine.arguments
let icon = NSImage(contentsOfFile: args[1])!
let w = 1200, h = 630
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a) }

rgb(11, 11, 13).setFill(); NSRect(x: 0, y: 0, width: w, height: h).fill()
// A faint glow of the accent behind the icon.
let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [rgb(107, 158, 255, 0.22).cgColor, rgb(107, 158, 255, 0).cgColor] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 250, y: 315), startRadius: 0, endCenter: CGPoint(x: 250, y: 315),
                       endRadius: 330, options: [])
icon.draw(in: NSRect(x: 80, y: 145, width: 340, height: 340))

func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, _ y: CGFloat, kern: CGFloat = 0) {
    let attr = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                         .foregroundColor: color, .kern: kern])
    attr.draw(at: NSPoint(x: 470, y: y))
}
text("Luma", 30, .semibold, rgb(107, 158, 255), 430)
text("Your Mac isn’t slow.", 58, .bold, rgb(245, 245, 247), 335, kern: -1.2)
text("It’s just doing too much.", 58, .bold, rgb(245, 245, 247), 265, kern: -1.2)
text("A calmer Mac starts here.", 28, .regular, rgb(161, 161, 166), 190)
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
