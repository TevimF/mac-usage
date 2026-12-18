import AppKit

/// The small menu icon only has room for about six distinct changes
/// above the minimum fill. Keep the panel's countdown independent.
struct CupState: Equatable {
    let fraction: Double
    let indefinite: Bool

    init(_ session: AwakeSession?, at date: Date) {
        indefinite = session != nil && session?.end == nil
        let remaining = session?.fraction(at: date) ?? 0
        fraction = remaining > 0 ? max(0.4, (remaining * 10).rounded() / 10) : 0
    }
}

enum CoffeeCupIcon {
    static let designSize: CGFloat = 24
    static let coffeeFill = NSColor(red: 0.851, green: 0.627, blue: 0.357, alpha: 1) // #D9A05B

    // Keep a visible band even at the menu bar's 1× resolution.
    static func liquidHeight(fraction: CGFloat, scale: CGFloat) -> CGFloat {
        guard fraction > 0 else { return 0 }
        let full = 6.8 * scale
        return min(full, max(2, full * fraction))
    }

    static func draw(in rect: CGRect, fraction: CGFloat, cupColor: NSColor, steam: Bool = false) {
        let scale = min(rect.width, rect.height) / designSize
        let offsetX = rect.minX + (rect.width - designSize * scale) / 2
        let offsetY = rect.minY + (rect.height - designSize * scale) / 2
        let strokeWidth = max(1.0, 1.6 * scale)

        // Design space is y-down (rim near the top, baseline at the
        // bottom); the NSImage context is y-up, so every point flips here.
        func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: offsetX + x * scale, y: offsetY + (designSize - y) * scale)
        }

        cupColor.setStroke()

        // A static pair of wisps identifies indefinite sessions.
        if steam {
            for x: CGFloat in [8.5, 12] {
                let path = NSBezierPath()
                path.move(to: p(x, 5.5))
                path.curve(to: p(x + 0.8, 1.8), controlPoint1: p(x - 1.3, 4), controlPoint2: p(x + 2, 3.5))
                path.lineCapStyle = .round
                path.lineWidth = max(1, 1.2 * scale)
                path.stroke()
            }
        }

        // Handle: a rounded loop on the right side of the cup wall.
        let handle = NSBezierPath()
        handle.move(to: p(15.5, 10))
        handle.curve(to: p(15.5, 15), controlPoint1: p(20.8, 10), controlPoint2: p(20.8, 15))
        handle.lineWidth = strokeWidth
        handle.lineCapStyle = .round
        handle.stroke()

        // Cup body: flat rim, near-straight walls, rounded base corners.
        let cup = NSBezierPath()
        cup.move(to: p(5, 8.5))
        cup.line(to: p(15.5, 8.5))
        cup.line(to: p(15.5, 14.1))
        cup.curve(to: p(11.3, 18.3), controlPoint1: p(15.5, 16.42), controlPoint2: p(13.62, 18.3))
        cup.line(to: p(9.2, 18.3))
        cup.curve(to: p(5, 14.1), controlPoint1: p(6.88, 18.3), controlPoint2: p(5, 16.42))
        cup.close()
        cup.lineWidth = strokeWidth
        cup.lineJoinStyle = .round

        // Coffee level: a separate, slightly inset path (not a fill of the
        // cup's own outline) so the liquid reads as sitting inside the cup
        // rather than the whole shape swapping color.
        if fraction > 0 {
            let level = NSBezierPath()
            level.move(to: p(6.4, 10.2))
            level.line(to: p(14.1, 10.2))
            level.line(to: p(14.1, 14.1))
            level.curve(to: p(11.2, 17), controlPoint1: p(14.1, 15.7), controlPoint2: p(12.8, 17))
            level.line(to: p(9.3, 17))
            level.curve(to: p(6.4, 14.1), controlPoint1: p(7.7, 17), controlPoint2: p(6.4, 15.7))
            level.close()
            coffeeFill.setFill()
            NSGraphicsContext.saveGraphicsState()
            let bottom = p(6.4, 17)
            NSBezierPath(rect: CGRect(origin: bottom, size: CGSize(
                width: 7.7 * scale, height: liquidHeight(fraction: fraction, scale: scale)
            ))).addClip()
            level.fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        cup.stroke()

        // Baseline instead of a saucer — the cup rests on a surface
        // without needing its own filled plate shape.
        let base = NSBezierPath()
        base.move(to: p(3.6, 21))
        base.line(to: p(17, 21))
        base.lineWidth = strokeWidth
        base.lineCapStyle = .round
        base.stroke()
    }
}
