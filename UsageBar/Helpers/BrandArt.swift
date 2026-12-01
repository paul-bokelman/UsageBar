//
//  BrandArt.swift
//  UsageBar
//
//  Artwork drawn in code: the app icon (a glowing gauge on a dark squircle) and provider badges
//  built from the real Claude, OpenAI and Gemini marks (BrandLogos). Everything is vector, so it
//  is sharp at any size.
//
//  scripts/make-app-icon.swift compiles this file with BrandLogos.swift to export the app icon
//  PNGs, so the two depend on AppKit only.
//

import AppKit

nonisolated enum BrandArt {

    enum Mark {
        case claude, codex, gemini
    }

    // MARK: - Public

    /// A provider mark. `template` draws the bare glyph in black for menu bar template images;
    /// otherwise the glyph is inked on its colored rounded square.
    static func markImage(_ mark: Mark, size: CGFloat, template: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            if template {
                drawLogo(mark, in: ctx, rect: rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.04), ink: .color(NSColor.black.cgColor))
            } else {
                drawBadge(mark, in: ctx, rect: rect)
            }
            return true
        }
        image.isTemplate = template
        return image
    }

    /// The app icon on the macOS icon grid (824/1024 body, soft shadow): a dark squircle with a
    /// glowing gauge, after the system's dark icon style
    static func drawAppIcon(in ctx: CGContext, rect: CGRect) {
        let body = rect.insetBy(dx: rect.width * 100 / 1024, dy: rect.height * 100 / 1024)
        let radius = body.width * 0.2237
        let shape = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: rect.height * 0.012), blur: rect.width * 0.03,
                      color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.addPath(shape)
        ctx.setFillColor(Palette.slateBottom)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        fillGradient(ctx, colors: [Palette.slateTop, Palette.slateBottom], from: CGPoint(x: body.midX, y: body.minY), to: CGPoint(x: body.midX, y: body.maxY))
        drawGauge(in: ctx, rect: body)
        ctx.restoreGState()

        // Hairline rim, brighter along the top edge, like light catching glass
        ctx.saveGState()
        let rim = CGPath(roundedRect: body.insetBy(dx: rect.width * 0.002, dy: rect.width * 0.002), cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(rim.copy(strokingWithWidth: rect.width * 0.004, lineCap: .round, lineJoin: .round, miterLimit: 4))
        ctx.clip()
        fillGradient(ctx, colors: [CGColor(gray: 1, alpha: 0.28), CGColor(gray: 1, alpha: 0.04)], from: CGPoint(x: body.midX, y: body.minY), to: CGPoint(x: body.midX, y: body.maxY))
        ctx.restoreGState()
    }

    // MARK: - Palette

    private enum Palette {
        static let slateTop = rgb(0x3A3A40)
        static let slateBottom = rgb(0x17171A)
        static let needle = rgb(0xF4F1EC)
        static let claudeClay = rgb(0xD97757)
        /// OpenAI's brand purple (#412991), lifted at the top left for depth
        static let openAIPurple = [rgb(0x6A4BD8), rgb(0x412991)]
        static let googleBlue = rgb(0x4285F4)
        static let googleRed = rgb(0xEA4335)
        static let googleYellow = rgb(0xFBBC04)
        static let googleGreen = rgb(0x34A853)
        static let green = rgb(0x4CD07A)
        static let amber = rgb(0xF5B83D)
        static let red = rgb(0xF2574A)

        static func rgb(_ hex: UInt32) -> CGColor {
            CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
    }

    // MARK: - Badges

    /// White marks on each brand's color: Claude clay, OpenAI purple, Gemini's four-color blend
    private static func drawBadge(_ mark: Mark, in ctx: CGContext, rect: CGRect) {
        let shape = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.225, cornerHeight: rect.width * 0.225, transform: nil)
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        // Gemini's sparkle is thin at its tips, so it gets a little more room
        let inset = mark == .gemini ? 0.17 : 0.2
        let logo = rect.insetBy(dx: rect.width * inset, dy: rect.height * inset)
        switch mark {
        case .claude:
            ctx.setFillColor(Palette.claudeClay)
            ctx.fill(rect)
            drawLogo(.claude, in: ctx, rect: logo, ink: .color(CGColor(gray: 1, alpha: 1)))
        case .codex:
            fillGradient(ctx, colors: Palette.openAIPurple, from: CGPoint(x: rect.minX, y: rect.minY), to: CGPoint(x: rect.maxX, y: rect.maxY))
            drawLogo(.codex, in: ctx, rect: logo, ink: .color(CGColor(gray: 1, alpha: 1)))
        case .gemini:
            drawGeminiMesh(in: ctx, rect: rect)
            drawLogo(.gemini, in: ctx, rect: logo, ink: .color(CGColor(gray: 1, alpha: 1)))
        }
        ctx.restoreGState()
    }

    /// Gemini's current mark blends Google's four colors: blue across the right, red at the top,
    /// yellow at the left and green at the bottom
    private static func drawGeminiMesh(in ctx: CGContext, rect: CGRect) {
        ctx.setFillColor(Palette.googleBlue)
        ctx.fill(rect)
        let space = CGColorSpace(name: CGColorSpace.sRGB)
        let blobs: [(CGColor, CGFloat, CGFloat, CGFloat)] = [
            (Palette.googleRed, 0.32, 0.0, 0.62),
            (Palette.googleYellow, 0.0, 0.58, 0.55),
            (Palette.googleGreen, 0.42, 1.0, 0.6),
        ]
        for (color, x, y, radius) in blobs {
            guard let gradient = CGGradient(colorsSpace: space, colors: [color, color.copy(alpha: 0)!] as CFArray, locations: [0, 1]) else { continue }
            let center = CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
            ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: rect.width * radius, options: [])
        }
    }

    // MARK: - Logos

    private enum Ink {
        case color(CGColor)
        case gradient([CGColor])
    }

    private static func drawLogo(_ mark: Mark, in ctx: CGContext, rect: CGRect, ink: Ink) {
        let data: String = switch mark {
        case .claude: BrandLogos.claude
        case .codex: BrandLogos.openAI
        case .gemini: BrandLogos.gemini
        }
        let scale = rect.width / BrandLogos.viewBox
        var transform = CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale)
        guard let path = BrandLogos.path(data).copy(using: &transform) else { return }
        fill(path, ink: ink, in: ctx, rect: rect)
    }

    // MARK: - Gauge

    /// One gradient arc (green to amber to red) with a needle; slightly hand-drawn, nothing else
    private static func drawGauge(in ctx: CGContext, rect: CGRect) {
        let u = Unit(rect: rect)
        var rng = Seeded(0x6A06E)
        let (cx, cy) = (0.5, 0.6)
        let start = 200.0 * .pi / 180, end = -20.0 * .pi / 180
        let steps = 40
        let arc = smooth((0...steps).map { i in
            let angle = start + (end - start) * Double(i) / Double(steps)
            return u.polar(cx, cy, r: 0.3 + rng.next(-0.003, 0.003), angle: angle)
        })
        let band = arc.copy(strokingWithWidth: u.size(0.11), lineCap: .round, lineJoin: .round, miterLimit: 4)

        // Soft glow under the arc, then the arc itself
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: u.size(0.06), color: Palette.amber.copy(alpha: 0.45))
        ctx.addPath(band)
        ctx.setFillColor(Palette.amber)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(band)
        ctx.clip()
        fillGradient(ctx, colors: [Palette.green, Palette.amber, Palette.red], from: u.point(0.18, 0.5), to: u.point(0.82, 0.5))
        ctx.restoreGState()

        // Needle and hub
        let needleAngle = 62.0 * .pi / 180
        let needle = [u.polar(cx, cy, r: 0, angle: needleAngle), u.polar(cx, cy, r: 0.13, angle: needleAngle + 0.015), u.polar(cx, cy, r: 0.245, angle: needleAngle - 0.01)]
        stroke(smooth(needle), width: u.size(0.05), ink: .color(Palette.needle), in: ctx, rect: rect)
        fill(wobblyCircle(u, cx, cy, r: 0.07, rng: &rng), ink: .color(Palette.needle), in: ctx, rect: rect)
    }

    // MARK: - Sketch Primitives

    /// Maps unit coordinates (0...1, y down) into a rect
    private struct Unit {
        let rect: CGRect
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        /// Polar point with y up, so positive angles go counterclockwise from 3 o'clock
        func polar(_ cx: Double, _ cy: Double, r: Double, angle: Double) -> CGPoint {
            point(cx + r * cos(angle), cy - r * sin(angle))
        }
        func size(_ value: Double) -> CGFloat { rect.width * value }
    }

    /// Deterministic SplitMix64, so the wobble never changes between draws
    private struct Seeded {
        private var state: UInt64
        init(_ seed: UInt64) { state = seed }
        mutating func next(_ low: Double, _ high: Double) -> Double {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            z ^= z >> 31
            return low + (high - low) * Double(z >> 11) / Double(1 << 53)
        }
    }

    /// Catmull-Rom spline through the points
    private static func smooth(_ points: [CGPoint], closed: Bool = false) -> CGPath {
        let path = CGMutablePath()
        guard points.count > 1 else { return path }
        let count = points.count
        func p(_ i: Int) -> CGPoint {
            closed ? points[(i % count + count) % count] : points[min(max(i, 0), count - 1)]
        }
        path.move(to: points[0])
        let segments = closed ? count : count - 1
        for i in 0..<segments {
            let p0 = p(i - 1), p1 = p(i), p2 = p(i + 1), p3 = p(i + 2)
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        if closed { path.closeSubpath() }
        return path
    }

    private static func wobblyCircle(_ u: Unit, _ cx: Double, _ cy: Double, r: Double, rng: inout Seeded) -> CGPath {
        smooth((0..<10).map { i in
            u.polar(cx, cy, r: r * (1 + rng.next(-0.06, 0.06)), angle: Double(i) / 10 * 2 * .pi)
        }, closed: true)
    }

    // MARK: - Inking

    private static func stroke(_ path: CGPath, width: CGFloat, ink: Ink, in ctx: CGContext, rect: CGRect) {
        let outline = path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 4)
        fill(outline, ink: ink, in: ctx, rect: rect)
        // A second, thinner pass a hair off-register gives the uneven edge of a felt-tip pen
        var shift = CGAffineTransform(translationX: width * 0.22, y: width * 0.16)
        if let echo = path.copy(using: &shift) {
            fill(echo.copy(strokingWithWidth: width * 0.7, lineCap: .round, lineJoin: .round, miterLimit: 4), ink: ink, in: ctx, rect: rect)
        }
    }

    private static func fill(_ path: CGPath, ink: Ink, in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        ctx.addPath(path)
        switch ink {
        case .color(let color):
            ctx.setFillColor(color)
            ctx.fillPath()
        case .gradient(let colors):
            ctx.clip()
            fillGradient(ctx, colors: colors, from: CGPoint(x: rect.minX, y: rect.minY), to: CGPoint(x: rect.maxX, y: rect.maxY))
        }
        ctx.restoreGState()
    }

    private static func fillGradient(_ ctx: CGContext, colors: [CGColor], from: CGPoint, to: CGPoint) {
        guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil) else { return }
        ctx.drawLinearGradient(gradient, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}
