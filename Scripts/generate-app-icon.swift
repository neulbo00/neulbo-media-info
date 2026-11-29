#!/usr/bin/swift
import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let source = root.appendingPathComponent("Sources/NeulboMediaInfo/Resources/AppIcon.svg")
let output = root.appendingPathComponent("Sources/NeulboMediaInfo/Assets.xcassets/AppIcon.appiconset")
let manager = FileManager.default

guard let image = NSImage(contentsOf: source), let sourceRep = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Unable to load AppIcon.svg with AppKit.\n", stderr)
    exit(1)
}

try manager.createDirectory(at: output, withIntermediateDirectories: true)

let renditions: [(size: Int, filename: String)] = [
    (16, "AppIcon-16.png"),
    (32, "AppIcon-16-2x.png"),
    (32, "AppIcon-32.png"),
    (64, "AppIcon-32-2x.png"),
    (128, "AppIcon-128.png"),
    (256, "AppIcon-128-2x.png"),
    (256, "AppIcon-256.png"),
    (512, "AppIcon-256-2x.png"),
    (512, "AppIcon-512.png"),
    (1024, "AppIcon-512-2x.png")
]
for rendition in renditions {
    let size = rendition.size
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        fputs("Unable to allocate icon bitmap at \(size).\n", stderr)
        exit(1)
    }

    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    image.draw(in: NSRect(x: 0, y: 0, width: size, height: size),
               from: NSRect(origin: .zero, size: image.size),
               operation: .copy,
               fraction: 1.0)
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()

    let filename = "AppIcon-\(size).png"
    let destination = output.appendingPathComponent(filename)
    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        fputs("Unable to encode icon bitmap at \(size).\n", stderr)
        exit(1)
    }
    try data.write(to: destination)
}

let images = [
    (16, "AppIcon-16.png", "1x"), (16, "AppIcon-16-2x.png", "2x"),
    (32, "AppIcon-32.png", "1x"), (32, "AppIcon-32-2x.png", "2x"),
    (128, "AppIcon-128.png", "1x"), (128, "AppIcon-128-2x.png", "2x"),
    (256, "AppIcon-256.png", "1x"), (256, "AppIcon-256-2x.png", "2x"),
    (512, "AppIcon-512.png", "1x"), (512, "AppIcon-512-2x.png", "2x")
]
let entries = images.map { size, filename, scale in
    """
    { "filename": "\\(filename)", "idiom": "mac", "scale": "\\(scale)", "size": "\\(size)x\\(size)" }
    """
}.joined(separator: ",\\n    ")
let json = """
{
  "images": [
    \\(entries)
  ],
  "info": { "author": "xcode", "version": 1 }
}
"""
try json.write(to: output.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Generated macOS AppIcon asset catalog.")
