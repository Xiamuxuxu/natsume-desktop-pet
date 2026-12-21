import Foundation

extension SpritePlay {
    var walkSample: SpriteSample {
        let lead = 0.20
        let neutral = SpriteFrame.neutral(stance)
        if elapsed < lead { return Self.tween(neutral,SpriteFrame(action,0),elapsed/lead,softness:1) }
        // Finish the last arm swing before coming to rest. A guided walk
        // continues around the same cycle until its target is reached.
        let close = lead + 2*Self.strideTime + Self.frameTimes[0] + Self.frameTimes[1]
        if duration.isFinite && elapsed >= close {
            return Self.tween(SpriteFrame(action,2),neutral,(elapsed-close)/(duration-close),softness:1)
        }
        var offset = (elapsed-lead).truncatingRemainder(dividingBy:Self.strideTime)
        for (column, seconds) in Self.frameTimes.enumerated() {
            if offset < seconds || column == 5 {
                let part = max(0,min(1,offset/seconds))
                return SpriteSample(frame:SpriteFrame(action,column),next:SpriteFrame(action,(column+1)%6),
                                    mix:Self.fade(part),travel:part*0.72+Self.ease(part)*0.28)
            }
            offset -= seconds
        }
        return SpriteSample(frame:neutral)
    }
}
