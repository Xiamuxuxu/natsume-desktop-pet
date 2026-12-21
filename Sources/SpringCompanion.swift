import Foundation
import simd

/// Cursor positions and distances are measured in portrait heights, so the
/// same stroke works at every window size and refresh rate.
struct SpringCompanion {
    enum Region { case away, hair, cat }
    enum Reaction { case pat, rub, hello }
    struct Reply {
        let kind: Reaction
        let line: String
    }
    struct Expression {
        var tilt: Float = 0
        var blink: Float = 0
        var nod: Float = 0
        var heart: Float = 0
        var cat: Float = 0
    }

    private var previous: UV?
    private var region = Region.away
    private var arrived: TimeInterval?
    private var lastMovement = -Double.infinity
    private var distance: Float = 0
    private var answered = false
    private var lastReaction = -Double.infinity
    private var lastHello = -Double.infinity
    private var reaction: Reaction?
    private var side: Float = 1
    private var contactSide: Float = 1
    private var greeted = false
    private var nextGreeting = Double.random(in: 19...27)
    private var patIndex = 0, helloIndex = 0, rubIndex = 0

    mutating func resetPose() {
        resetContact()
        reaction = nil
    }

    func greetingActive(at now: TimeInterval) -> Bool {
        reaction == .hello && now-lastHello < 2.2
    }

    private mutating func resetContact() {
        previous = nil
        arrived = nil
        region = .away
        lastMovement = -Double.infinity
        distance = 0
        answered = false
    }

    mutating func advance(at now: TimeInterval, cursor: UV?, over hit: Region, quiet: TimeInterval,
                          busy: Bool, canGreet: Bool) -> Reply? {
        if quiet < 1 { greeted = false }
        if quiet >= 89 {
            resetContact()
            reaction = nil
            return nil
        }
        let delta = cursor.flatMap { p in previous.map { simd_distance(p,$0) } } ?? 0
        previous = cursor
        if delta > 0.0005 && hit != .away {
            if now - lastMovement > 0.35 { distance = 0 }
            lastMovement = now
        }
        if hit != region || cursor == nil {
            region = hit
            arrived = nil
            distance = 0
            answered = false
        }
        if hit != .away, let cursor {
            // A pose moving beneath a parked pointer is not a stroke.
            if arrived == nil && delta > 0.0005 {
                arrived = now
                contactSide = cursor.x < 0 ? -1 : 1
            } else if delta > 0.0005 && delta < 0.10 {
                distance += delta
            }
            if let arrived {
                let dwell = !answered && now-arrived >= 0.68 && now-lastMovement <= 0.85
                let brush = now-arrived > 0.105 && distance > (answered ? 0.14 : 0.083) && now-lastMovement < 0.12
                if (brush || dwell) && (reaction == .hello || now-lastReaction >= 1.6) {
                    side = contactSide
                    answered = true
                    distance = 0
                    let kind: Reaction = hit == .cat ? .rub : .pat
                    reaction = kind
                    lastReaction = now
                    if kind == .rub {
                        let phrases = ["喵～再挠一下。","唔，这边也要。","呼噜，呼噜……"]
                        defer { rubIndex += 1 }
                        return Reply(kind:kind,line:phrases[rubIndex % phrases.count])
                    }
                    let phrases = ["嗯……好舒服。","有点痒呢。","再陪我一会儿吧。"]
                    defer { patIndex += 1 }
                    return Reply(kind:kind,line:now-lastHello < 7 ? "嗯，你在啊。" : phrases[patIndex % phrases.count])
                }
            }
        }
        // One invitation per quiet spell. It never resets the sleep timer.
        guard canGreet, !busy, !greeted, quiet >= nextGreeting, quiet < 78,
              now-lastMovement > 1.8, now-lastHello > 75 else { return nil }
        greeted = true
        nextGreeting = Double.random(in: 27...44)
        reaction = .hello
        lastHello = now
        lastReaction = now
        side = helloIndex.isMultiple(of: 2) ? -1 : 1
        let phrases = ["歇一会儿吧，我陪你。","在忙吗？我在这儿。","一起看看窗外吧。"]
        defer { helloIndex += 1 }
        return Reply(kind:.hello,line:phrases[helloIndex % phrases.count])
    }

    func expression(at now: TimeInterval) -> Expression {
        let t = Float(now-lastReaction)
        guard let reaction, t >= 0, t < 2.2 else { return Expression() }
        func rise(_ a: Float, _ b: Float) -> Float { idleEase((t-a)/(b-a)) }
        func hold(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
            rise(a,b)*(1-rise(c,d))
        }
        var result = Expression()
        switch reaction {
        case .pat:
            result.blink = hold(0.04,0.20,0.67,1.00)
            result.nod = hold(0,0.32,0.42,0.94) - 0.18*hold(0.81,1.06,1.09,1.38)
            result.tilt = side * 0.090 * hold(0.02,0.40,0.72,1.44)
            result.heart = rise(0.12,1.46)
        case .rub:
            result.cat = hold(0.03,0.33,0.71,1.09)
            result.tilt = 0.037*hold(0.09,0.46,0.85,1.45)
        case .hello:
            result.nod = hold(0.22,0.48,0.50,0.93)
            result.blink = hold(0.26,0.38,0.46,0.65)
            result.tilt = side * 0.071 * hold(0,0.49,1.21,2.06)
        }
        return result
    }
}
