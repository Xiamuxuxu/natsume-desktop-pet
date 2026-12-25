import AppKit

/// Paints in the pet's flipped view, behind the character and its speech bubble.
struct SeasonalDrift {
    private let art: [Season: [NSImage]]
    private let start = ProcessInfo.processInfo.systemUptime

    init() {
        func images(_ names: [String]) -> [NSImage] {
            names.compactMap { name in
                guard let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Scenery"),
                      let image = NSImage(contentsOf: url), image.isValid else { return nil }
                return image
            }
        }
        art = [.spring: images(["petal", "petal", "blossom"]), .summer: images(["green-leaf"]),
               .autumn: images(["maple", "ginkgo"]), .winter: images(["snowflake", "snow", "snow"])]
    }

    func draw(_ season: Season, in bounds: CGRect, at time: TimeInterval, reducedMotion: Bool, wind: Float = 0) {
        guard let context = NSGraphicsContext.current?.cgContext, let shapes = art[season], !shapes.isEmpty else { return }
        let elapsed = reducedMotion ? 0 : max(0, time - start)
        let isSnow = season == .winter, isBreeze = season == .summer
        let count = isSnow ? 9 : (isBreeze ? 4 : 6)
        let field = bounds.insetBy(dx: 10, dy: 8)
        for i in 0..<count {
            let index = Double(i)
            let period = (isSnow ? 11.0 : 8.0) + Double(i % 4) * 1.3
            let phase = (elapsed / period + (index + 0.5) / Double(count)).truncatingRemainder(dividingBy: 1)
            let lane = (index * 0.618 + 0.13).truncatingRemainder(dividingBy: 1)
            let wave = phase * 2 * .pi + index * 1.7
            let sway = sin(wave * 1.5) * (isSnow ? 4 : 10)
            var x: CGFloat, y: CGFloat
            if isBreeze {
                x = field.minX + field.width * phase
                y = field.minY + field.height * (0.14 + 0.64 * lane + 0.12 * phase) + sway
            } else {
                x = field.minX + field.width * lane + sway
                y = field.minY + field.height * phase
            }
            if season == .spring && !reducedMotion {
                x += CGFloat(wind) * field.width * (0.10 + 0.035*Double(i%3))
                y -= CGFloat(wind) * 3
            }
            let shape = shapes[i % shapes.count]
            let side = (isSnow ? 4.2 : 7.4) + Double((i * 2) % 5)
            let scale = side / max(shape.size.width, shape.size.height)
            let w = shape.size.width * scale, h = shape.size.height * scale
            let opacity = min(1, min(phase, 1 - phase) * 12) * (0.75 + 0.08 * Double(i % 3))
            context.saveGState()
            context.translateBy(x: x, y: y)
            context.rotate(by: isSnow ? wave * 0.45 : sin(wave) * 0.85 + index)
            if !isSnow { context.scaleBy(x: 0.72 + 0.28 * cos(wave * 2), y: 1) }
            shape.draw(in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), from: .zero,
                       operation: .sourceOver, fraction: opacity, respectFlipped: true, hints: nil)
            context.restoreGState()
        }
    }

    func drawToy(_ season: Season, at point: CGPoint, opacity: CGFloat, angle: CGFloat, size: CGFloat) {
        guard let shape = art[season]?.first, let context = NSGraphicsContext.current?.cgContext else { return }
        let scale = size / max(shape.size.width, shape.size.height)
        let w = shape.size.width * scale, h = shape.size.height * scale
        context.saveGState()
        context.translateBy(x: point.x, y: point.y)
        context.rotate(by: angle)
        shape.draw(in: CGRect(x: -w/2, y: -h/2, width: w, height: h), from: .zero,
                   operation: .sourceOver, fraction: opacity, respectFlipped: true, hints: nil)
        context.restoreGState()
    }
}
