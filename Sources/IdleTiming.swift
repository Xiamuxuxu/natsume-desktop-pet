import Foundation

func idleEase(_ value: Float) -> Float {
    let t = min(1, max(0, value))
    return t * t * (3 - 2 * t)
}

/// Each channel leaves and arrives at its keyframes with zero velocity.
struct IdleCurve {
    private let knots: [UV]

    init(_ knots: [UV] = []) { self.knots = knots }

    func value(at age: Float) -> Float {
        guard var left = knots.first, age >= left.x else { return 0 }
        for right in knots.dropFirst() {
            if age < right.x {
                let t = idleEase((age - left.x) / (right.x - left.x))
                return left.y + (right.y - left.y) * t
            }
            left = right
        }
        return left.y
    }

    static func hold(_ start: Float, _ arrive: Float, _ leave: Float, _ end: Float) -> Self {
        Self([[start, 0], [arrive, 1], [leave, 1], [end, 0]])
    }

    static func pulse(_ start: Float, _ peak: Float, _ end: Float) -> Self {
        Self([[start, 0], [peak, 1], [end, 0]])
    }
}

struct IdleClock {
    let durations: [Float]
    private var active: (index: Int, start: TimeInterval)?
    private var next: TimeInterval?
    private var nextIndex = 0
    private var requested: Int?
    var busy: Bool { active != nil || requested != nil }

    init(durations: [Float]) { self.durations = durations }

    mutating func invite(restart: Bool = false, index: Int = 0) {
        if restart { active = nil }
        if active?.index != index { requested = index }
    }

    mutating func advance(at now: TimeInterval, quiet: TimeInterval, reduced: Bool, allowAutomatic: Bool = true) -> (index: Int, age: Float)? {
        if next == nil { next = now + Double.random(in: 6...9) }
        guard quiet < 89, !reduced else {
            active = nil
            requested = nil
            return nil
        }
        if let active {
            let age = Float(max(0, now - active.start))
            if age < durations[active.index] { return (active.index, age) }
            self.active = nil
            next = now + Double.random(in: 11...18)
        }
        let index = requested ?? nextIndex
        let canFinishBeforeSleep = quiet + TimeInterval(durations[index]) < 89
        guard requested != nil || (allowAutomatic && quiet > 5 && canFinishBeforeSleep && now >= (next ?? .infinity)) else { return nil }
        requested = nil
        active = (index, now)
        nextIndex = (index + 1) % durations.count
        return (index, 0)
    }
}
