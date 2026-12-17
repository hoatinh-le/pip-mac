// Generates Pip's placeholder app icon (a blue triangle on a dark rounded square)
// into App/Assets.xcassets/AppIcon.appiconset.
// Usage (from the repo root): swift scripts/make-placeholder-icon.swift
import AppKit

let outputDirectory = "App/Assets.xcassets/AppIcon.appiconset"
let iconPixelSizes = [16, 32, 64, 128, 256, 512, 1024]

func makeIconPNG(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let context = CGContext(data: nil, width: pixelSize, height: pixelSize, bitsPerComponent: 8, bytesPerRow: 0,
                            space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

    // macOS icon grid: the rounded square fills ~80% of the canvas, centred.
    let squareInset = size * 0.1
    let squareRect = CGRect(x: squareInset, y: squareInset, width: size - 2 * squareInset, height: size - 2 * squareInset)
    let squarePath = CGPath(roundedRect: squareRect, cornerWidth: squareRect.width * 0.225, cornerHeight: squareRect.width * 0.225, transform: nil)
    context.addPath(squarePath)
    context.setFillColor(CGColor(red: 0.11, green: 0.11, blue: 0.13, alpha: 1))
    context.fillPath()

    // A cursor-like triangle pointing up-left, in Pip blue.
    let triangle = CGMutablePath()
    triangle.move(to: CGPoint(x: size * 0.34, y: size * 0.70))
    triangle.addLine(to: CGPoint(x: size * 0.70, y: size * 0.52))
    triangle.addLine(to: CGPoint(x: size * 0.46, y: size * 0.32))
    triangle.closeSubpath()
    context.addPath(triangle)
    context.setFillColor(CGColor(red: 0.24, green: 0.52, blue: 1.0, alpha: 1))
    context.fillPath()

    let image = context.makeImage()!
    let bitmap = NSBitmapImageRep(cgImage: image)
    return bitmap.representation(using: .png, properties: [:])!
}

for pixelSize in iconPixelSizes {
    let path = "\(outputDirectory)/\(pixelSize)-mac.png"
    try! makeIconPNG(pixelSize: pixelSize).write(to: URL(fileURLWithPath: path))
    print("wrote \(path)")
}
