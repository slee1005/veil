import AppKit

let destination = CommandLine.arguments[1]

func drawIcon(size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                 isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(size) / 1024
    let transform = NSAffineTransform()
    transform.scale(by: scale)
    transform.concat()
    let tile = NSBezierPath(roundedRect: NSRect(x: 50, y: 50, width: 924, height: 924), xRadius: 216, yRadius: 216)
    NSGradient(starting: NSColor(srgbRed: 0.12, green: 0.20, blue: 0.22, alpha: 1),
               ending: NSColor(srgbRed: 0.035, green: 0.07, blue: 0.085, alpha: 1))!.draw(in: tile, angle: -70)
    let back = NSBezierPath(roundedRect: NSRect(x: 244, y: 310, width: 574, height: 430), xRadius: 48, yRadius: 48)
    NSColor(srgbRed: 0.62, green: 0.92, blue: 0.81, alpha: 0.12).setFill()
    back.fill()
    NSColor(srgbRed: 0.60, green: 0.95, blue: 0.80, alpha: 0.35).setStroke()
    back.lineWidth = 6
    back.stroke()
    let front = NSBezierPath(roundedRect: NSRect(x: 202, y: 262, width: 574, height: 430), xRadius: 48, yRadius: 48)
    NSGradient(starting: NSColor(srgbRed: 0.62, green: 0.96, blue: 0.82, alpha: 1),
               ending: NSColor(srgbRed: 0.26, green: 0.68, blue: 0.59, alpha: 1))!.draw(in: front, angle: -65)
    let slash = NSBezierPath()
    slash.move(to: NSPoint(x: 380, y: 558))
    slash.line(to: NSPoint(x: 469, y: 398))
    slash.line(to: NSPoint(x: 598, y: 583))
    slash.lineWidth = 38
    slash.lineCapStyle = .round
    slash.lineJoinStyle = .round
    NSColor(srgbRed: 0.045, green: 0.105, blue: 0.115, alpha: 0.9).setStroke()
    slash.stroke()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

func lengthBytes(_ value: Int) -> Data {
    var bigEndian = UInt32(value).bigEndian
    return withUnsafeBytes(of: &bigEndian) { Data($0) }
}

// Modern ICNS elements contain PNG images. Write the container directly so the
// build doesn't depend on iconutil's background IconServices process.
var elements = Data()
for (type, pixels) in [("icp4", 16), ("icp5", 32), ("icp6", 64), ("ic07", 128),
                       ("ic08", 256), ("ic09", 512), ("ic10", 1024),
                       ("ic11", 32), ("ic12", 64), ("ic13", 256), ("ic14", 512)] {
    let png = drawIcon(size: pixels)
    elements.append(Data(type.utf8))
    elements.append(lengthBytes(png.count + 8))
    elements.append(png)
}
var icon = Data("icns".utf8)
icon.append(lengthBytes(elements.count + 8))
icon.append(elements)
try icon.write(to: URL(fileURLWithPath: destination))
guard NSImage(contentsOfFile: destination) != nil else {
    fatalError("Generated icon could not be decoded")
}
