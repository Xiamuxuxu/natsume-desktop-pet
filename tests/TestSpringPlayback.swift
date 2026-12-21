// swiftc -O Sources/{SpritePlay,SpringPose,SpringStride,SpringCat}.swift tests/TestSpringPlayback.swift -o /tmp/test-spring && /tmp/test-spring
import Foundation

private struct Playback {
    var play = SpritePlay(available:Set(SpriteAction.allCases),automatic:false)
    var now = 0.0
    var x: CGFloat = 0
    var range: ClosedRange<CGFloat> = -100000...100000
    var scale: CGFloat = 1
    let fps: Double
    init(_ fps:Double = 60) {
        self.fps=fps
        advance()
    }
    mutating func advance(down: Bool = false, reduced: Bool = false, asleep: Bool = false) {
        now += 1/fps
        let old=x
        x=play.tick(at:now,origin:x,range:range,pixelsPerPoint:scale,
                    interaction:down,asleep:asleep,reduced:reduced)
        precondition(range.contains(x))
        precondition(abs(x-old)*scale <= 42/fps+0.0051)
        let sample=play.sample
        precondition((0...5).contains(sample.frame.column) && (0...1).contains(sample.mix))
    }
    mutating func wait(_ seconds: Double) {
        for _ in 0..<Int((fps*seconds).rounded()) { advance() }
    }
    mutating func collect(_ phase: SpritePlay.Phase) -> [Int] {
        var frames = [Int]()
        let start=now
        while play.phase == phase {
            let sample=play.sample
            let column=sample.dominant.column
            if sample.dominant.row == (phase == .jump ? .jumpUp : play.action),
               frames.last != column { frames.append(column) }
            advance()
            precondition(now-start < 17)
        }
        return frames
    }
}

@main private enum TestSpringPlayback {
    static let forward=Array(0...5), reverse=Array((0...5).reversed())
    static func verifyBridges(_ fps: Double) {
        var r=Playback(fps)
        r.play.request(.headRead)
        precondition(r.collect(.jump) == forward)
        precondition(r.play.action == .headRead && r.play.stance == .head)
        precondition(r.collect(.gesture) == forward)
        r.play.request(.sideIdle)
        precondition(r.collect(.jump) == reverse)
        precondition(r.play.action == .sideIdle && r.play.stance == .side)
        precondition(r.collect(.gesture) == forward + [0])  // Rest is sideIdle 0.
        // A different request midair must land first, then reverse exactly once.
        r.play.request(.headWalk)
        r.wait(0.31)
        r.play.request(.dango)
        while r.play.action == .jumpUp { r.advance() }
        precondition(r.collect(.jump) == reverse)
        precondition(r.play.action == .dango)
        for i in 0...960 {
            let t=Double(i)/1000
            let a=SpritePlay.bridgeSample(at:t,descending:false)
            let b=SpritePlay.bridgeSample(at:0.96-t,descending:true)
            if let p=a.flight, let q=b.flight {
                precondition(hypot(p.x-q.x,p.y-q.y)<0.001)
            }
        }
    }

    static func verifySleep(_ fps:Double) {
        var r=Playback(fps)
        r.play.request(.nap)
        precondition(r.collect(.enteringNap) == [0,1,2])
        let start=r.now
        var columns=[Int]()
        while r.play.phase == .sleeping {
            let sample=r.play.sample
            precondition(sample.frame.row == .nap)
            if columns.last != sample.frame.column { columns.append(sample.frame.column) }
            r.advance()
            precondition(r.now-start <= 15.1)
        }
        precondition((8...15).contains(r.now-start))
        precondition(columns.count%4==0 && columns.enumerated().allSatisfy {
            $0.element == [3,4,5,4][$0.offset%4]
        })
        precondition(abs(Double(columns.count)/2.2 - (r.now-start)) <= 1/fps+0.001)
        precondition(r.collect(.waking) == [4,2,1,0])
        precondition(r.play.resting && r.play.stance == .side)
        r.play.request(.nap)
        r.wait(0.5)
        precondition(r.play.sample.dominant == SpriteFrame(.nap,1))
        r.wait(0.27)
        precondition(r.play.sample.dominant == SpriteFrame(.nap,2))
        r.wait(1.2)
        let wakingFrom = r.play.sample.dominant.column
        r.play.request(.headWalk)
        precondition(r.collect(.waking) == [wakingFrom,2,1,0])
        r.wait(0.2)
        precondition(r.collect(.jump) == forward && r.play.action == .headWalk)
    }

    static func verifyEvents(_ fps:Double) {
        for kind in [SpriteAction.dango,.breeze] {
            var r=Playback(fps)
            r.play.request(kind)
            if kind == .breeze { precondition(r.collect(.jump)==forward) }
            precondition(!r.play.request(kind))
            precondition(r.collect(.gesture)==forward)
            precondition(r.play.phase == .idle && r.play.stance == kind.stance)
            precondition(r.play.remainingCooldown(kind) >= 31.9)
            r.wait(30.5)
            precondition(!r.play.request(kind))
            r.wait(1.6)
            precondition(r.play.request(kind))
            r.wait(0.25)
            r.play.request(kind == .dango ? .headRead : .nap)
            precondition(r.collect(.gesture)==forward && r.play.resting)
            r.wait(0.18)
            precondition(r.play.phase == .jump)
        }
    }

    static func verifyWalk(_ fps:Double) {
        precondition(abs(SpritePlay.frameTimes.reduce(0,+)-6.0/5.5)<1e-9)
        precondition(abs(SpritePlay.frameTimes[2]/SpritePlay.frameTimes[1]-1.30/0.78)<1e-8)
        precondition(SpritePlay.fade(0.80)==0 && abs(SpritePlay.fade(0.90)-0.5)<1e-7)
        for kind in [SpriteAction.headWalk,.sideWalk] {
            var a=Playback(fps)
            a.play.request(kind)
            if kind == .headWalk { precondition(a.collect(.jump)==forward) }
            let start=a.now
            precondition(a.collect(.walking)==forward + forward + [0,1,2])
            precondition(abs(a.now-start-3.0) < 1/fps+0.001)
            precondition(abs(a.x - 42*(3.0-0.28)) < 0.15)
            precondition(a.play.speed == 0 && a.play.phase == .idle)
        }
        for scale in [1.0,2] {
            var r=Playback(fps)
            r.scale=scale
            r.range=0...100
            r.play.guide(to:140)
            r.wait(0.1)
            precondition(r.play.speed>0 && r.play.speed<42)
            r.wait(0.55)
            let x=r.x
            r.wait(1)
            precondition(abs((r.x-x)*scale-42)<0.01)
            var slowed=false
            while r.play.phase == .walking {
                r.advance()
                if r.play.speed>0 && r.play.speed<30 { slowed=true }
                precondition(r.now<7)
            }
            precondition(slowed && r.x==100 && r.play.phase == .edgePause)
            let reached=r.now
            r.play.request(.headRead)
            while r.play.phase == .edgePause {
                precondition(r.play.facing==1 && r.play.resting && r.x==100)
                r.advance()
                precondition(r.now-reached<1.6)
            }
            precondition(abs(r.now-reached-1.5) <= 1/fps+0.001)
            precondition(r.play.facing == -1 && r.play.phase == .jump)
        }
        var r=Playback(fps)
        r.play.guide(to:80)
        r.wait(0.65)
        let frozen=r.x
        for _ in 0..<20 { r.advance(down:true); r.advance(reduced:true) }
        precondition(frozen==r.x)
        r.play.guide(to:-5)
        r.wait(2.5)
        precondition(r.x == -5 && r.play.facing == -1)
    }

    static func opening() {
        var r=Playback()
        r.play.setAutomatic(true)
        for action in [SpriteAction.sideWalk,.sideIdle,.dango] {
            let t=r.now
            while r.play.resting {
                r.advance()
                precondition(r.now-t < (action == .sideWalk ? 4.3 : 1.1))
            }
            precondition(r.play.action == action)
            _=r.collect(r.play.phase)
        }
        var manual=Playback()
        manual.play.setAutomatic(true)
        while manual.play.resting { manual.advance() }
        manual.wait(0.8)
        precondition(manual.play.request(.headRead))
        manual.wait(0.5)
        precondition(manual.play.action == .jumpUp)
        manual.wait(1)
        precondition(manual.play.action == .headRead && manual.play.phase == .gesture)
    }

    static func automatic() {
        var r=Playback()
        r.play.setAutomatic(true)
        var observed=Set<SpriteAction>()
        var lastEvent = [SpriteAction:Double]()
        var lastStance=SpriteStance.side
        var quietWakes=0
        for i in 0..<(60*1800) {
            let previous=r.play.phase, kind=r.play.action
            r.advance(asleep:i>90*60)
            if r.play.stance != lastStance {
                precondition(previous == .jump && kind.destination == r.play.stance)
                lastStance=r.play.stance
            }
            if previous == .gesture && kind.oneShot && r.play.phase != previous { lastEvent[kind]=r.now }
            if previous == .sleeping && r.play.phase == .waking && i>90*60 { quietWakes+=1 }
            if r.play.phase != previous && !r.play.resting {
                let next=r.play.action
                observed.insert(next)
                precondition(next.stance == r.play.stance)
                if let end=lastEvent[next] { precondition(r.now-end>=30) }
            }
        }
        precondition(quietWakes>0 && observed==Set(SpriteAction.allCases))
    }
    static func main() {
        for fps in [30.0,60,120] {
            verifyBridges(fps)
            verifySleep(fps)
            verifyEvents(fps)
            verifyWalk(fps)
        }
        opening()
        automatic()
        print("Passed 30/60/120 Hz, cross-stance commands, nap phases, one-shots, walk timing, speed, both screen scales, edge pause, 30 min autonomous playback")
    }
}
