import Foundation

// The next interval is sampled once per gesture, independent of the display frame rate.
struct EyeMotion {
    private var blinkStart: TimeInterval?
    private var glanceStart: TimeInterval?
    private var direction: Float = 1
    private(set) var closure: Float = 0
    private(set) var glance: Float = 0

    // Let an in-flight blink finish, but keep a scheduled one out of the
    // pause immediately following a scripted expression.
    mutating func deferNextBlink(at now: TimeInterval, until end: TimeInterval) {
        if let blinkStart, blinkStart >= now, blinkStart < end {
            self.blinkStart = end + Double.random(in: 0.1...1.2)
        }
    }

    private func ease(_ value: TimeInterval) -> Float {
        let t = Float(min(1, max(0, value)))
        return t*t*(3-2*t)
    }

    mutating func advance(at now: TimeInterval) {
        if blinkStart == nil { blinkStart = now + Double.random(in: 2.5...5.5) }
        let blinkAge = now - blinkStart!
        switch blinkAge {
        case ..<0: closure = 0
        case 0..<0.085: closure = ease(blinkAge / 0.085)
        case 0.085..<0.125: closure = 1
        case 0.125..<0.29: closure = 1 - ease((blinkAge - 0.125) / 0.165)
        default:
            closure = 0
            blinkStart = now + Double.random(in: 3.6...8.2)
        }

        if glanceStart == nil { glanceStart = now + Double.random(in: 2...6) }
        let age = now - glanceStart!
        switch age {
        case ..<0: glance = 0
        case 0..<0.23: glance = direction * ease(age/0.23)
        case 0.23..<0.81: glance = direction
        case 0.81..<1.23: glance = direction * (1-ease((age-0.81)/0.42))
        default:
            glance = 0
            direction = Bool.random() ? -1 : 1
            glanceStart = now + Double.random(in: 4...9)
        }
    }
}
