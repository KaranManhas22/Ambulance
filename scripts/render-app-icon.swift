import CoreGraphics
import ImageIO
import Foundation
import UniformTypeIdentifiers

// Reproducible, opaque App Store icon using the app's existing ECG mark.
let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: size * 4, space: colorSpace,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let gradient = CGGradient(colorsSpace: colorSpace, colors: [
    CGColor(red: 1, green: 0.12, blue: 0.36, alpha: 1),
    CGColor(red: 0.86, green: 0.02, blue: 0.15, alpha: 1)
] as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size),
                           end: CGPoint(x: size, y: 0), options: [])
context.setFillColor(CGColor(gray: 1, alpha: 0.08))
context.fillEllipse(in: CGRect(x: 130, y: 130, width: 764, height: 764))
context.move(to: CGPoint(x: 207, y: 510))
for point in [CGPoint(x: 350, y: 510), CGPoint(x: 411, y: 664),
              CGPoint(x: 499, y: 337), CGPoint(x: 578, y: 584),
              CGPoint(x: 632, y: 510), CGPoint(x: 817, y: 510)] {
    context.addLine(to: point)
}
context.setLineWidth(47)
context.setLineCap(.round)
context.setLineJoin(.round)
context.setStrokeColor(CGColor(gray: 1, alpha: 1))
context.strokePath()

guard CommandLine.arguments.count == 2 else { fatalError("Pass the output PNG path") }
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("Could not write app icon") }
print("Rendered opaque 1024 × 1024 app icon")
