import AppKit

struct WinterArtwork {
    let scene: NSImage, breath: NSImage

    init?(bundle: Bundle) {
        func load(_ name: String) -> NSImage? {
            bundle.url(forResource: "winter-3-\(name)", withExtension: "png", subdirectory: "Motions")
                .flatMap { NSImage(contentsOf: $0) }
        }
        guard let scene = load("scene"), let breath = load("breath") else {
            return nil
        }
        self.scene = scene
        self.breath = breath
    }
}

struct WinterGesture {
    private enum Action: Int, CaseIterable { case crouch, warmHands, watchSnow }
    static let durations: [Float] = [5.2, 2.25, 2.6]

    struct Frame {
        var crouch: Float = 0
        var reach: Float = 0
        var reply: Float = 0
        var rub: Float = 0
        var look: Float = 0
        var puff: Float = 0
        var cloudOpacity: Float = 1
    }

    static func frame(index: Int, age: Float) -> Frame {
        guard let action = Action(rawValue: index) else { return Frame() }
        func ramp(_ a: Float, _ b: Float) -> Float { idleEase((age - a) / (b - a)) }
        func pulse(_ a: Float, _ b: Float, _ c: Float) -> Float {
            ramp(a, b) * (1 - ramp(b, c))
        }
        var frame = Frame()
        switch action {
        case .crouch:
            frame.crouch = ramp(0.30, 1.66) * (1 - ramp(3.58, 5.04))
            let arm = ramp(0.84, 1.95) * (1 - ramp(3.05, 3.83))
            frame.reach = arm * (0.81 + 0.19 * pulse(1.72, 2.07, 2.37)
                                     + 0.13 * pulse(2.43, 2.73, 3.04))
            frame.reply = pulse(1.93, 2.26, 2.57) + 0.77 * pulse(2.59, 2.90, 3.34)
            frame.puff = ramp(0.20, 1.50) * (1 - ramp(4.12, 5.05))
            frame.cloudOpacity = 1 - ramp(0.57, 1.50) * (1 - ramp(4.14, 5.05))
        case .warmHands:
            frame.rub = 0.66 * sin(age * 10) * ramp(0, 0.35) * (1 - ramp(1.58, 2.07))
            frame.puff = pulse(0.32, 1.2, 2.2)
            frame.cloudOpacity = 1 - 0.7 * frame.puff
        case .watchSnow:
            frame.look = -0.027 * ramp(0.12, 0.69) * (1 - ramp(1.53, 2.51))
        }
        return frame
    }
}

// Lower the original torso as a unit, with the transition confined to the coat hem,
// trousers and boot cuffs. Coordinates are normalized to the original winter illustration.
struct WinterRig {
    static let headDrop: Float = 0.041
    private static let hem: Float = 0.708
    private static let boots: Float = 0.842
    private let drop: Float
    private let offer: Float

    init(crouch: Float, reach: Float) {
        drop = Self.headDrop * crouch
        offer = reach * 0.008
    }

    func displacement(at point: UV) -> UV {
        let weight = idleEase((Self.boots - point.y) / (Self.boots - Self.hem - drop))
        let vertical = drop * weight
        let hand = (point - UV(0.445, 0.433 + vertical)) / UV(0.134, 0.076)
        let cuff = idleEase(1 - hand.x * hand.x - hand.y * hand.y)
        return UV(offer * cuff, vertical + 0.32 * offer * cuff)
    }
}
