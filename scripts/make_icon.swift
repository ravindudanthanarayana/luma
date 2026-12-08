// Draws the Luma app icon at 1024×1024 and writes it as PNG.
// The mark: an open ring of soft light with a single bright point resting in its opening:
// calm, clear, in control. Drawn on a charcoal tile so it reads in light and dark Docks and at 16 px.
// Usage: swift scripts/make_icon.swift <output.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let space = CGColorSpace(name: CGColorSpace.displayP3)!
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(colorSpace: space, components: [r, g, b, a])! }
let extend: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

// macOS icon grid: 824 pt rounded square centred in 1024, with a soft drop shadow.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0, 0, 0, 0.4))
ctx.addPath(tilePath); ctx.setFillColor(color(0.1, 0.1, 0.11)); ctx.fillPath()
ctx.restoreGState()

// Charcoal tile: a barely-there vertical shift in tone, like brushed graphite.
ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
let bg = CGGradient(colorsSpace: space, colors: [color(0.085, 0.085, 0.095), color(0.19, 0.19, 0.205)] as CFArray,
                    locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: extend)
ctx.restoreGState()

let center = CGPoint(x: 512, y: 512)
let radius: CGFloat = 238
let width: CGFloat = 92
// Opening centred at 45° (upper right), 62° wide: matches the in-app mark (Brand.swift).
let gapCenter: CGFloat = 45, gapWidth: CGFloat = 62
func rad(_ d: CGFloat) -> CGFloat { d * .pi / 180 }

// The ring: a single gentle sweep of light, warm white at the top fading into calm blue.
let ring = CGMutablePath()
ring.addArc(center: center, radius: radius, startAngle: rad(gapCenter + gapWidth / 2),
            endAngle: rad(gapCenter - gapWidth / 2 + 360), clockwise: false)
let stroked = ring.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
// Soft glow: the ring's own shape, blurred, beneath it.
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 70, color: color(0.42, 0.6, 1, 0.45))
ctx.addPath(stroked); ctx.setFillColor(color(0.5, 0.65, 1)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(stroked); ctx.clip()
let ringFill = CGGradient(colorsSpace: space,
                          colors: [color(1.0, 0.97, 0.92), color(0.66, 0.78, 1.0), color(0.36, 0.55, 0.98)] as CFArray,
                          locations: [0, 0.5, 1])!
ctx.drawLinearGradient(ringFill, start: CGPoint(x: 400, y: 790), end: CGPoint(x: 640, y: 230), options: extend)
ctx.restoreGState()

// The point of light in the opening, with a faint halo.
let dot = CGPoint(x: center.x + cos(rad(gapCenter)) * radius, y: center.y + sin(rad(gapCenter)) * radius)
ctx.saveGState()
let halo = CGGradient(colorsSpace: space, colors: [color(1, 0.96, 0.88, 0.55), color(1, 0.96, 0.88, 0)] as CFArray,
                      locations: [0, 1])!
ctx.drawRadialGradient(halo, startCenter: dot, startRadius: 0, endCenter: dot, endRadius: 120, options: [])
ctx.restoreGState()
let dotRadius: CGFloat = width * 0.62
ctx.addEllipse(in: CGRect(x: dot.x - dotRadius, y: dot.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2))
ctx.setFillColor(color(1, 0.975, 0.93)); ctx.fillPath()

// Hairline rim so the tile edge holds on dark backgrounds.
ctx.addPath(tilePath); ctx.setStrokeColor(color(1, 1, 1, 0.10)); ctx.setLineWidth(3); ctx.strokePath()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
