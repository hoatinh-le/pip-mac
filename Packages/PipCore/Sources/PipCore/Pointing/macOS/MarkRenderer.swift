//
//  MarkRenderer.swift
//  PipCore (macOS only)
//
//  Draws set-of-marks chips (M3.5) onto a screenshot: a small dark rounded
//  tag with a white number at the top-left of each element, and a thin
//  outline around the element, so a vision model can say "#17".
//

#if canImport(AppKit)
import AppKit

public enum MarkRenderer {
    /// Returns the screenshot with chips drawn on it (JPEG), or nil if it can't decode it.
    public static func draw(_ setOfMarks: SetOfMarks, on imageData: Data, jpegQuality: Double = 0.8) -> Data? {
        guard let source = NSBitmapImageRep(data: imageData), let cgImage = source.cgImage else { return nil }
        let width = cgImage.width, height = cgImage.height
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        // Draw in top-left coordinates like the mark positions.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        let graphics = NSGraphicsContext(cgContext: context, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics

        let font = NSFont.systemFont(ofSize: 11, weight: .bold)
        let outline = NSColor(calibratedRed: 1, green: 0.1, blue: 0.6, alpha: 0.9)
        for mark in setOfMarks.marks {
            let elementRect = CGRect(x: mark.pixelX, y: mark.pixelY, width: mark.pixelWidth, height: mark.pixelHeight)
            outline.setStroke()
            let border = NSBezierPath(rect: elementRect)
            border.lineWidth = 1
            border.stroke()

            let text = "\(mark.number)" as NSString
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
            let textSize = text.size(withAttributes: attributes)
            let chip = CGRect(x: elementRect.minX, y: max(0, elementRect.minY - 2), width: textSize.width + 6, height: textSize.height + 1)
            outline.setFill()
            NSBezierPath(roundedRect: chip, xRadius: 3, yRadius: 3).fill()
            text.draw(at: CGPoint(x: chip.minX + 3, y: chip.minY), withAttributes: attributes)
        }
        NSGraphicsContext.restoreGraphicsState()

        guard let marked = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: marked).representation(using: .jpeg, properties: [.compressionFactor: jpegQuality])
    }
}
#endif
