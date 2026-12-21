import Foundation

extension SpritePlay {
    // Key times on a single reversible track: gather, launch, rise, touch
    // the hair, knead, lie down. Descent reads exactly the same artwork backwards.
    static func bridgeSample(at elapsed: Double, descending: Bool) -> SpriteSample {
        let time = max(0,min(bridgeDuration,descending ? bridgeDuration-elapsed : elapsed))
        let keys = [0.115,0.204,0.418,0.650,0.775,0.900]
        if time <= keys[0] { return SpriteSample(frame:SpriteFrame(.jumpUp,0)) }
        if time >= keys[5] { return SpriteSample(frame:SpriteFrame(.jumpUp,5)) }
        let i = keys.lastIndex(where: { $0 <= time })!
        let q = (time-keys[i])/(keys[i+1]-keys[i])
        // Frame 3 is already touching the hair. Keep the airborne cell until
        // the path is close enough to meet the paws in that drawing.
        let blend: Double
        switch i {
        case 2: blend = (q-0.77)/0.23
        case 3: blend = (q-0.22)/0.56
        default: blend = (q-0.34)/0.32
        }
        let u = min(1,max(0,blend))
        let fraction = u*u*(3-2*u)
        // During the leap the cat moves on every display tick, including
        // the time between exposure changes. Its feet never flash back to the floor.
        var position: CGPoint?
        if i < 3 {
            let s = (time-keys[0])/(keys[3]-keys[0])
            position = CGPoint(x:347-80*s+53*sin(.pi*s),y:630-510*s-842*s*(1-s))
        }
        let a = SpriteFrame(.jumpUp,i), b = SpriteFrame(.jumpUp,i+1)
        let path = i == 2 ? ease((q-0.42)/0.58) : ease(q)
        return descending ? SpriteSample(frame:b,next:a,mix:1-fraction,travel:1-path,flight:position)
                          : SpriteSample(frame:a,next:b,mix:fraction,travel:path,flight:position)
    }
}
