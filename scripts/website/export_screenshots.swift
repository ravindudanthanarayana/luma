// Exports app screenshots for the website: flattened onto the page background (so the
// window's transparent rounded corners blend in), resized, and saved as JPEG.
// Usage: swift scripts/website/export_screenshots.swift <input.png> <output.jpg> <width>
import AppKit

let args = CommandLine.arguments
guard args.count == 4, let width = Double(args[3]), let source = NSImage(contentsOfFile: args[1]),
      let rep = source.representations.first else { fatalError("usage: <in.png> <out.jpg> <width>") }
let scale = width / Double(rep.pixelsWide)
let size = NSSize(width: width, height: (Double(rep.pixelsHigh) * scale).rounded())
let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
NSGraphicsContext.current?.imageInterpolation = .high
NSColor(srgbRed: 11 / 255, green: 11 / 255, blue: 13 / 255, alpha: 1).setFill()   // --bg in styles.css
NSRect(origin: .zero, size: size).fill()
source.draw(in: NSRect(origin: .zero, size: size))
NSGraphicsContext.restoreGraphicsState()
try! out.representation(using: .jpeg, properties: [.compressionFactor: 0.82])!.write(to: URL(fileURLWithPath: args[2]))
