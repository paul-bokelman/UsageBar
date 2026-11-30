//
//  BrandArt.swift
//  UsageBar
//
//  Hand-drawn style artwork, drawn in code: the app icon (a glowing gauge on a dark squircle) and loose,
//  felt-tip interpretations of the Claude, Codex and Gemini marks. Everything is vector and
//  seeded, so it is sharp at any size and draws the same wobble every time.
//
//  scripts/make-app-icon.swift compiles this file on its own to export the app icon PNGs,
//  so it depends on AppKit only.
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
                // The glyph alone sits within ~12% margins; enlarge it to fill the canvas
                let grown = rect.insetBy(dx: -rect.width * 0.11, dy: -rect.height * 0.11)
                drawGlyph(mark, in: ctx, rect: grown, ink: .color(NSColor.black.cgColor))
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
        static let ink = rgb(0x2D2622)
        static let cream = rgb(0xFBF3E6)
        static let slateTop = rgb(0x3A3A40)
        static let slateBottom = rgb(0x17171A)
        static let needle = rgb(0xF4F1EC)
        static let claudeTop = rgb(0xE0845F)
        static let claudeBottom = rgb(0xC9623F)
        static let codexTop = rgb(0x6F7BFF)
        static let codexBottom = rgb(0x5B3FE0)
        static let geminiTop = rgb(0xFFFFFF)
        static let geminiBottom = rgb(0xEEF0F8)
        static let geminiInk = [rgb(0x4796E3), rgb(0x9177C7), rgb(0xCA6673)]
        static let green = rgb(0x4CD07A)
        static let amber = rgb(0xF5B83D)
        static let red = rgb(0xF2574A)

        static func rgb(_ hex: UInt32) -> CGColor {
            CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
    }

    // MARK: - Badges

    private static func drawBadge(_ mark: Mark, in ctx: CGContext, rect: CGRect) {
        let shape = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.225, cornerHeight: rect.width * 0.225, transform: nil)
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        let top = CGPoint(x: rect.midX, y: rect.minY), bottom = CGPoint(x: rect.midX, y: rect.maxY)
        switch mark {
        case .claude:
            fillGradient(ctx, colors: [Palette.claudeTop, Palette.claudeBottom], from: top, to: bottom)
            drawGlyph(.claude, in: ctx, rect: rect, ink: .color(Palette.cream))
        case .codex:
            fillGradient(ctx, colors: [Palette.codexTop, Palette.codexBottom], from: top, to: bottom)
            drawGlyph(.codex, in: ctx, rect: rect, ink: .color(Palette.cream))
        case .gemini:
            fillGradient(ctx, colors: [Palette.geminiTop, Palette.geminiBottom], from: top, to: bottom)
            drawGlyph(.gemini, in: ctx, rect: rect, ink: .gradient(Palette.geminiInk))
        }
        ctx.restoreGState()
    }

    // MARK: - Glyphs

    private enum Ink {
        case color(CGColor)
        case gradient([CGColor])
    }

    private static func drawGlyph(_ mark: Mark, in ctx: CGContext, rect: CGRect, ink: Ink) {
        let u = Unit(rect: rect)
        switch mark {
        case .claude:
            // A loose starburst: uneven rays around a small inked core
            var rng = Seeded(0xC1A0DE)
            let rays = 11
            for i in 0..<rays {
                let angle = Double(i) / Double(rays) * 2 * .pi + 0.35 + rng.next(-0.1, 0.1)
                let length = (i % 2 == 0 ? 0.35 : 0.27) * (1 + rng.next(-0.07, 0.07))
                let points = (0...3).map { step -> CGPoint in
                    let r = 0.06 + (length - 0.06) * Double(step) / 3
                    return u.polar(0.5, 0.5, r: r, angle: angle + rng.next(-0.04, 0.04))
                }
                stroke(smooth(points), width: u.size(0.072), ink: ink, in: ctx, rect: rect)
            }
            fill(wobblyCircle(u, 0.5, 0.5, r: 0.085, rng: &rng), ink: ink, in: ctx, rect: rect)

        case .codex:
            // A blossom-shaped cloud with a terminal prompt in it
            var rng = Seeded(0xC0DE)
            let outline = (0..<84).map { i -> CGPoint in
                let angle = Double(i) / 84 * 2 * .pi
                let r = 0.345 + 0.042 * cos(6 * angle + 0.4) + rng.next(-0.004, 0.004)
                return u.polar(0.5, 0.5, r: r, angle: angle)
            }
            stroke(smooth(outline, closed: true), width: u.size(0.058), ink: ink, in: ctx, rect: rect)
            let chevron = [u.point(0.355 + rng.next(-0.01, 0.01), 0.405), u.point(0.465, 0.5 + rng.next(-0.01, 0.01)), u.point(0.36, 0.6)]
            stroke(sketchPolyline(chevron), width: u.size(0.064), ink: ink, in: ctx, rect: rect)
            stroke(smooth([u.point(0.52, 0.61), u.point(0.59, 0.605), u.point(0.655, 0.612)]), width: u.size(0.064), ink: ink, in: ctx, rect: rect)

        case .gemini:
            // A four-point sparkle, filled and then outlined a little off-register
            var rng = Seeded(0x6E31)
            let sparkle = sparklePath(u, inset: 0.12, pinch: 0.07, rng: &rng)
            fill(sparkle, ink: ink, in: ctx, rect: rect)
            let offRegister = sparklePath(u, inset: 0.125, pinch: 0.075, rng: &rng)
            stroke(offRegister, width: u.size(0.03), ink: ink, in: ctx, rect: rect)
        }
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

    /// Straight-ish segments with a slight bow, joined at sharp corners
    private static func sketchPolyline(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.move(to: points[0])
        for (a, b) in zip(points, points.dropFirst()) {
            let mid = CGPoint(x: (a.x + b.x) / 2 + (b.y - a.y) * 0.04, y: (a.y + b.y) / 2 - (b.x - a.x) * 0.04)
            path.addQuadCurve(to: b, control: mid)
        }
        return path
    }

    private static func wobblyCircle(_ u: Unit, _ cx: Double, _ cy: Double, r: Double, rng: inout Seeded) -> CGPath {
        smooth((0..<10).map { i in
            u.polar(cx, cy, r: r * (1 + rng.next(-0.06, 0.06)), angle: Double(i) / 10 * 2 * .pi)
        }, closed: true)
    }

    /// Four-point sparkle traced point by point, so the tips round off like a felt-tip line
    private static func sparklePath(_ u: Unit, inset: Double, pinch: Double, rng: inout Seeded) -> CGPath {
        let tips = [(0.5, inset), (1 - inset, 0.5), (0.5, 1 - inset), (inset, 0.5)]
        let controls = [(0.5 + pinch, 0.5 - pinch), (0.5 + pinch, 0.5 + pinch), (0.5 - pinch, 0.5 + pinch), (0.5 - pinch, 0.5 - pinch)]
        var points: [CGPoint] = []
        for i in 0..<4 {
            let (a, c, b) = (tips[i], controls[i], tips[(i + 1) % 4])
            for step in 0..<9 {
                let t = Double(step) / 9
                let x = (1 - t) * (1 - t) * a.0 + 2 * (1 - t) * t * c.0 + t * t * b.0
                let y = (1 - t) * (1 - t) * a.1 + 2 * (1 - t) * t * c.1 + t * t * b.1
                points.append(u.point(x + rng.next(-0.007, 0.007), y + rng.next(-0.007, 0.007)))
            }
        }
        return smooth(points, closed: true)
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
