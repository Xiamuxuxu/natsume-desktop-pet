import Foundation

extension SpritePlay {
    static func ease(_ value: Double) -> Double {
        let u = max(0,min(1,value))
        return u*u*(3-2*u)
    }

    static func fade(_ fraction: Double) -> Double { ease((fraction-0.8)*5) }

    // Position runs for the whole interval. Ink changes only after the
    // corresponding contours have moved into alignment.
    static func tween(_ a: SpriteFrame, _ b: SpriteFrame, _ u: Double,
                      softness: Double = 0.54) -> SpriteSample {
        let x = max(0,min(1,u))
        if a == b { return SpriteSample(frame:a) }
        return SpriteSample(frame:a,next:b,mix:ease((x-0.20)/0.60),
                            travel:x+(ease(x)-x)*softness)
    }

    var sample: SpriteSample {
        switch phase {
        case .idle,.edgePause:
            return SpriteSample(frame:.neutral(stance))
        case .walking: return walkSample
        case .jump: return Self.bridgeSample(at:elapsed,descending:action == .jumpDown)
        case .gesture:
            // Exposure sheet. Poses change on the acting beat, not at the
            // midpoint of a dissolve. Secondary motion runs between beats.
            let cues: [Double]
            switch action {
            case .headRead: cues = [0,0.165,0.295,0.532,0.594,0.668]
            case .breeze: cues = [0,0.154,0.274,0.435,0.552,0.805]
            case .dango: cues = [0,0.148,0.402,0.527,0.614,0.735]
            default: cues = [0,0.135,0.294,0.472,0.603,0.852]
            }
            let t = elapsed/duration
            let index = action == .sideIdle && t >= 0.963 ? 0 : cues.lastIndex { $0 <= t } ?? 0
            return SpriteSample(frame:SpriteFrame(action,index))
        case .enteringNap: return napStep(elapsed/duration)
        case .sleeping:
            let position = min(elapsed,duration-1e-7) * Self.sleepFPS
            let index = Int(position+1e-9)
            let loop = Self.sleepOrder
            let frame = SpriteFrame(.nap,loop[index%loop.count])
            let part = position-Double(index)
            if index == 0 && part < 0.48 {
                let s = Self.tween(SpriteFrame(.nap,2),frame,part/0.48,softness:1)
                return SpriteSample(frame:frame,next:s.frame,mix:1-s.mix,travel:1-(s.travel ?? 1))
            }
            if Double(index+1) >= duration*Self.sleepFPS-1e-8 { return SpriteSample(frame:frame) }
            let u = index == 0 ? (part-0.48)/0.52 : part
            return Self.tween(frame,SpriteFrame(.nap,loop[(index+1)%loop.count]),u,
                              softness: index%2 == 0 ? 0.94 : 0.38)
        case .waking:
            let open = 0.15
            if elapsed < open, let from = previousFrame {
                return Self.tween(from,SpriteFrame(.nap,2),elapsed/open,softness:1)
            }
            return napStep(1-(elapsed-open)/(duration-open))
        }
    }

    // One descent curve passes through the bent knees without stopping.
    // Match velocity across the keys using the registered head heights.
    private func napStep(_ u: Double) -> SpriteSample {
        let travel = Self.ease(u)
        let bend = 0.71
        if travel < bend { return Self.tween(SpriteFrame(.nap,0),SpriteFrame(.nap,1),travel/bend,softness:0) }
        return Self.tween(SpriteFrame(.nap,1),SpriteFrame(.nap,2),(travel-bend)/(1-bend),softness:0)
    }
}
