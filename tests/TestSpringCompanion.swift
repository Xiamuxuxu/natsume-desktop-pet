// swiftc Sources/{Season,CatZone,IdleTiming,SpringCompanion}.swift tests/TestSpringCompanion.swift -o /tmp/test-companion && /tmp/test-companion
import Foundation

@main enum TestSpringCompanion {
    static func main() {
        for rate in [24,30,60,120] {
            var pet = SpringCompanion()
            var reactions = [SpringCompanion.Reaction]()
            for frame in 0...8*rate {
                let t = Double(frame)/Double(rate)
                let x = Float(min(1,max(0,(t-0.2)/0.45)))
                let cursor = UV(-0.08 + 0.17*x,0.15)
                let hit: SpringCompanion.Region = t < 0.20 ? .away : .hair
                if let r = pet.advance(at:t,cursor:cursor,over:hit,quiet:t,busy:false,canGreet:true) {
                    reactions.append(r.kind)
                    precondition(t < 0.70)
                }
            }
            precondition(reactions == [.pat])
            // Moving the artwork beneath a parked cursor never pets it.
            var still = SpringCompanion()
            for frame in 0...4*rate {
                let r = still.advance(at:Double(frame)/Double(rate),cursor:UV(0,0.1),
                                      over:frame<rate ? .away:.hair,quiet:2,busy:false,canGreet:true)
                precondition(r == nil)
            }
        }
        var pet = SpringCompanion()
        func visit(_ time:Double,_ x:Float,_ hit:SpringCompanion.Region,active:Bool=false,
                   greet:Bool=true) -> SpringCompanion.Reaction? {
            pet.advance(at:time,cursor:UV(x,0.1),over:hit,quiet:time,busy:active,canGreet:greet)?.kind
        }
        precondition(visit(0,0,.away) == nil)
        precondition(visit(28,0,.away,active:true) == nil)
        precondition(visit(29,0,.away,greet:false) == nil)
        precondition(visit(30,0,.away) == .hello)
        precondition(visit(30.1,0.15,.hair) == nil)
        precondition(visit(30.81,0.15,.hair) == .pat)
        precondition(pet.expression(at:31.2).blink > 0.95)
        precondition(visit(31.72,0.15,.hair) == nil)
        precondition(visit(34,0.26,.cat) == nil)
        precondition(visit(34.72,0.26,.cat) == .rub)
        precondition(visit(75,0.26,.cat) == nil)
        precondition(visit(90,0.1,.hair) == nil)
        precondition(visit(91,-0.1,.hair) == nil)
        var idle = IdleClock(durations:[4.2])
        _ = idle.advance(at:0,quiet:0,reduced:false)
        precondition(idle.advance(at:31,quiet:31,reduced:false,allowAutomatic:false) == nil)
        precondition(idle.advance(at:34,quiet:34,reduced:false) != nil)
        print("PASS: one stroke at 24–120 Hz, stationary cursor, greeting, immediate reply, cat, sleep and quiet time")
    }
}
