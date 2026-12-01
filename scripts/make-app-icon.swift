// Renders the app icon from BrandArt into the asset catalog.
//
//   swiftc -O -parse-as-library UsageBar/Helpers/BrandArt.swift UsageBar/Helpers/BrandLogos.swift scripts/make-app-icon.swift -o /tmp/make-app-icon
//   /tmp/make-app-icon UsageBar/Resources/Assets.xcassets/AppIcon.appiconset [preview.png]
//
// With a second argument it also writes a preview sheet of the icon and every mark.

import AppKit

func render(pixels: Int, height: Int? = nil, _ draw: (CGContext, CGRect) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: height ?? pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let ctx = context.cgContext
    // BrandArt draws y-down
    ctx.translateBy(x: 0, y: CGFloat(height ?? pixels))
    ctx.scaleBy(x: 1, y: -1)
    draw(ctx, CGRect(x: 0, y: 0, width: pixels, height: height ?? pixels))
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func write(_ rep: NSBitmapImageRep, to path: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

@main
struct MakeAppIcon {
    static func main() {
        let args = CommandLine.arguments
        let iconset = args[1]
        for pixels in [16, 32, 64, 128, 256, 512, 1024] {
            write(render(pixels: pixels) { BrandArt.drawAppIcon(in: $0, rect: $1) }, to: "\(iconset)/\(pixels).png")
        }

        if args.count > 2 {
            let cell = 256, columns = 7
            let sheet = render(pixels: cell * columns, height: cell + 96) { ctx, rect in
                ctx.setFillColor(CGColor(gray: 0.5, alpha: 1))
                ctx.fill(rect)
                BrandArt.drawAppIcon(in: ctx, rect: CGRect(x: 0, y: 0, width: cell, height: cell))
                let marks: [BrandArt.Mark] = [.claude, .codex, .gemini]
                for (i, mark) in marks.enumerated() {
                    for (j, template) in [false, true].enumerated() {
                        let frame = CGRect(x: cell * (1 + i * 2 + j) + 32, y: 32, width: cell - 64, height: cell - 64)
                        let image = BrandArt.markImage(mark, size: frame.width, template: template)
                        NSGraphicsContext.saveGraphicsState()
                        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
                        image.draw(in: frame)
                        NSGraphicsContext.restoreGraphicsState()
                    }
                }
                // Small sizes, as the menu bar and sidebar draw them
                for (i, mark) in [BrandArt.Mark.claude, .codex, .gemini].enumerated() {
                    for (j, template) in [false, true].enumerated() {
                        let frame = CGRect(x: 32 + (i * 2 + j) * 48, y: cell + 40, width: 32, height: 32)
                        NSGraphicsContext.saveGraphicsState()
                        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
                        BrandArt.markImage(mark, size: 32, template: template).draw(in: frame)
                        NSGraphicsContext.restoreGraphicsState()
                    }
                }
            }
            write(sheet, to: args[2])
        }
    }
}
