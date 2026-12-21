import Foundation

// Coordinates use the original 546 x 927 spring portrait. Ground anchors
// are in unmirrored scene space, independent of window origin and frame rate.
typealias InkPoint = SIMD2<Double>
func xy(_ x: Double, _ y: Double) -> InkPoint { InkPoint(x, y) }
func lerpInk(_ a: InkPoint, _ b: InkPoint, _ t: Double) -> InkPoint { a + (b - a) * t }
func stepInk(_ a: Double, _ b: Double, _ t: Double) -> Double {
    SpritePlay.ease((t - a) / (b - a))
}
func beatInk(_ t: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
    stepInk(a, b, t) * (1 - stepInk(c, d, t))
}
func lengthInk(_ a: InkPoint) -> Double { hypot(a.x, a.y) }
func rotateInk(_ a: InkPoint, _ r: Double) -> InkPoint {
    xy(a.x * cos(r) - a.y * sin(r), a.y * cos(r) + a.x * sin(r))
}

// The first swing begins with both feet under the pelvis. The last swing
// catches up to the final contact. Neither stance foot follows the torso.
struct SpringStep {
    var advance = 0.0, lift = 0.0, roll = 0.0, swing = 0.0
    init() {}
    mutating func settle(_ amount: Double) {
        advance *= amount
        lift *= amount
        roll *= amount
        swing *= amount
    }
    init(distance: Double, length: Double, count: Int, near: Bool, height: Double) {
        let q = max(0, min(Double(count), distance / length))
        let index = min(count - 1, Int(q))
        let u = q - Double(index)
        let moving = (index % 2 == 0) == near
        // Bring the inside foot across the resting gap on a three-quarter view.
        // The same world target is used for arrival, support and departure.
        let lane = (near ? 1.0 : -1.0) * min(0.24, 14 / length)
        if moving {
            let a = index <= 1 ? 0.0 : Double(index) - 0.5 + lane
            let b = index >= count - 2 ? Double(count) : Double(index) + 1.5 + lane
            let s = min(1, max(0, (u - 0.045) / 0.91))
            let arc = sin(.pi * s)
            advance = (a + (b - a) * SpritePlay.ease(s) - q) * length
            lift = height * arc * arc * (1.18 - 0.36 * s)
            roll = 0.37 * beatInk(u, 0, 0.28, 0.30, 0.72) - 0.155 * beatInk(u, 0.58, 0.83, 0.86, 1)
            swing = arc
        } else {
            let hold = index == 0 ? 0.0 : (index == count - 1 ? Double(count) : Double(index) + 0.5 + lane)
            advance = (hold - q) * length
        }
    }
}

struct SpringPerformance {
    var hips = xy(211, 607), shoulder = xy(207, 342)
    var chestRoll = 0.0, turn = 0.0, reach = 0.0, read = 0.0, page = 0.0, feed = 0.0
    var lid = 0.0, glance = 0.0, breeze = 0.0, gust = 0.0
    var stride = 0.0, sit = 0.0, sleep = 0.0, breath = 0.0, bagAngle = 0.0
    var near = SpringStep(), far = SpringStep(), pawA = SpringStep(), pawB = SpringStep()
    var cat = xy(458, 917), catTop = 0.0, catStretch = 0.0, catBend = 0.0
    var catLid = 0.0, catPat = 0.0, catAngle = 0.0, catWave = 0.0, catRun = 0.0
    var follow = 0.0, balance = 0.0
    var anticipation = 0.0, lookDown = 0.0
    var time: Double
    static let scale = 0.191
    init(_ play: SpritePlay, zoom: Double = 1) {
        let t = play.elapsed
        time = t
        let u = min(1, t / play.duration)
        var dip = 0.0, lean = 0.0, sway = 0.0, catUp = play.stance == .head ? 1.0 : 0
        let support = play.stance == .head
        var bounce = 0.0
        if play.resting {
            breath = 0.5 - 0.5 * cos(2 * .pi * t / 3.75)
            lid = beatInk(t.truncatingRemainder(dividingBy: 4.5), 2.16, 2.24, 2.27, 2.37)
            catWave = sin(2.2 * t) * 0.22
            catLid = beatInk(t.truncatingRemainder(dividingBy: 5.3), 1.6, 1.72, 1.84, 1.96)
        }
        if play.phase == .walking {
            let factor = Self.scale * zoom * play.screenScale
            let length = SpritePlay.walkSpeed * (SpritePlay.walkDuration - SpritePlay.rampTime) / factor
            let progress = play.walked / factor
            let count = play.duration.isFinite ? 5 : Int.max / 2
            let pace = length / 5
            let q = progress / pace
            let p = q * .pi
            let speed = play.speed / SpritePlay.walkSpeed
            let weightShift = sin(p)

            near = SpringStep(distance: progress, length: pace, count: count, near: true, height: 26)
            far = SpringStep(distance: progress, length: pace, count: count, near: false, height: 25)
            pawA = SpringStep(
                distance: progress, length: length / 9, count: play.duration.isFinite ? 9 : count, near: true,
                height: 19)
            pawB = SpringStep(
                distance: progress, length: length / 9, count: play.duration.isFinite ? 9 : count, near: false,
                height: 18)
            // Opposite shoulder leads. The stance knee yields just after contact.
            stride = -cos(p - 0.13) * speed
            follow = -cos(p - 0.49) * speed
            balance = support ? speed : 0
            sway = 7.8 * weightShift * speed
            dip = (2.8 + 5.5 * cos(2 * p - 0.64)) * speed
            lean = 5.2 * speed
            turn = 0.037 * stride
            bagAngle = 0.055 * sin(p - 0.92) * speed
            lid = beatInk(t, 1.79, 1.87, 1.89, 2.0)
            catRun = speed
            catWave = -cos(q * .pi * 1.8 - 0.3) * speed
            let tinyStep = q * .pi * 1.8
            catBend = -0.28 * pow(sin(tinyStep), 2) * speed
            catAngle = 0.038 * sin(tinyStep) * speed
            catLid = beatInk(t, 0.81, 0.92, 1.02, 1.15)
            if support { bounce = 3 * sin(2 * p - 0.42) * speed; catWave = stride * 0.45 }
        } else if play.phase == .gesture {
            switch play.action {
            case .sideIdle:
                reach = beatInk(u, 0.04, 0.35, 0.71, 0.97)
                let rub = sin(4 * .pi * stepInk(0.31, 0.75, u))
                catPat = reach * rub
                dip = 43 * beatInk(u, 0, 0.30, 0.74, 1) + 2 * catPat
                lean = 22 * reach
                lookDown = reach
                glance = reach
                cat.x -= 15 * reach
                catAngle = -0.105 * reach + 0.062 * catPat
                catLid = beatInk(u, 0.27, 0.38, 0.72, 0.83)
                catWave = reach * (0.5 + rub * 0.47)
                lid = beatInk(u, 0.42, 0.47, 0.50, 0.56)
            case .dango:
                feed = beatInk(u, 0.04, 0.34, 0.69, 0.97)
                dip = 90 * beatInk(u, 0, 0.31, 0.71, 1)
                lean = 20 * feed
                glance = feed
                lookDown = feed
                cat.x -= 14 * feed
                catBend = -0.5 * beatInk(u, 0.23, 0.41, 0.53, 0.67)
                catLid = beatInk(u, 0.46, 0.52, 0.70, 0.82)
                catPat = beatInk(u, 0.28, 0.43, 0.60, 0.74)
                catWave = sin(7 * .pi * u) * feed
                lid = beatInk(u, 0.55, 0.59, 0.61, 0.66)
            case .headRead:
                read = beatInk(u, 0.03, 0.24, 0.79, 0.98)
                page = stepInk(0.43, 0.59, u)
                lookDown = read * 0.67
                glance =
                    read
                    * (0.45 - 0.82 * stepInk(0.26, 0.42, u) + 0.82 * stepInk(0.53, 0.62, u) - 0.8
                        * stepInk(0.64, 0.80, u))
                lid = beatInk(u, 0.447, 0.467, 0.48, 0.503)
                catLid = beatInk(u, 0.27, 0.36, 0.78, 0.93)
                catWave = sin(2 * .pi * u)
                breath = sin(.pi * u) * sin(2 * .pi * u)
            case .breeze:
                gust = beatInk(u, 0, 0.14, 0.52, 0.94)
                breeze = beatInk(u, 0.12, 0.32, 0.49, 0.95) * (0.84 + 0.16 * sin(10 * .pi * u))
                lid = beatInk(u, 0.21, 0.28, 0.45, 0.58)
                catLid = beatInk(u, 0.24, 0.33, 0.59, 0.76)
                catWave = gust * sin(7 * .pi * u)
                lean = -8 * breeze
                sway = -4 * gust
                bagAngle = -0.072 * breeze
            default: break
            }
        } else if play.phase == .jump {
            let descending = play.action == .jumpDown
            let z = descending ? 1 - u : u
            let s = max(0, min(1, (z - 0.12) / 0.56))
            catUp = s
            catBend = beatInk(z, 0, 0.09, 0.105, 0.195) + 0.58 * beatInk(z, 0.61, 0.716, 0.75, 0.86)
            catStretch = beatInk(z, 0.12, 0.235, 0.42, 0.68)
            catAngle = -0.22 * sin(.pi * s)
            catTop = stepInk(0.43, 0.75, z)
            catPat = sin(4 * .pi * stepInk(0.72, 0.975, z))
            catWave = sin(.pi * s)
            anticipation = beatInk(z, 0.09, 0.38, 0.68, 0.99)
            dip = descending ? 12 * beatInk(u, 0, 0.19, 0.26, 0.56) : 16 * beatInk(u, 0.64, 0.728, 0.75, 0.96)
            lean = 9 * anticipation
            glance = 0.9 * beatInk(z, 0.02, 0.1, 0.4, 0.69)
            lid = beatInk(z, 0.64, 0.708, 0.77, 0.92)
            catLid = beatInk(z, 0.61, 0.71, 0.75, 0.93)
        } else if play.action == .nap {
            sit = SpritePlay.ease(play.sitting)
            sleep = stepInk(0.72, 1, sit)
            let fold = sin(.pi * sit)
            dip = 238 * sit
            sway = -77 * sit - 25 * fold
            lean = 40 * fold + 8 * sit
            lookDown = sit
            lid = sleep
            if play.phase == .sleeping {
                breath = 0.5 - 0.5 * cos(2 * .pi * t * SpritePlay.sleepFPS / 4)
            }
            catBend = 0.84 * sit
            cat.x += 23 * sit
            catLid = sleep
            catAngle = -0.09 * sit
        }
        // On a short or interrupted walk, draw the two heels back under the body as speed tapers.
        if play.phase == .walking && t > SpritePlay.rampTime && play.speed < SpritePlay.walkSpeed
            && (!play.duration.isFinite || play.duration - t > SpritePlay.rampTime)
        {
            let closing = SpritePlay.ease(play.speed / SpritePlay.walkSpeed)
            near.settle(closing); far.settle(closing); pawA.settle(closing); pawB.settle(closing)
        }
        hips += xy(sway, dip)
        chestRoll = 0.0032 * lean + 0.011 * stride
        shoulder += xy(0.59 * sway + lean + 2.9 * stride, dip * 0.84 - 3.0 * breath + 27 * sit)
        if play.phase != .jump { catTop = catUp }
        if catUp > 0 {
            let settle = xy(shoulder.x + 6, shoulder.y - 288 + bounce)
            cat = lerpInk(cat, settle, catUp)
            // Keep the rising cat beside the face until it clears the crown.
            cat.x += 170 * sin(.pi * catUp)
            cat.y -= 1140 * catUp * (1 - catUp)
        }
    }
}
