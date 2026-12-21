import AppKit
import simd

@main enum TestRest {
    @MainActor static func main() {
        let bundle=Bundle(url:URL(fileURLWithPath:CommandLine.arguments[1]))!
        let root=bundle.resourceURL!.appendingPathComponent("Stroll")
        let scene=RestScene(folder:root)!
        let canvas=StrollRenderer.surface()!
        let pixels=canvas.data!.assumingMemoryBound(to:UInt32.self)
        var previous:RestMotion?
        var left=450,right=0,bottom=0,top=580,contacts=0
        var longest=0.0
        for i in 0...600 {
            autoreleasepool {
                let t=Double(i)/60
                let m=RestMotion(t)
                if let prev=previous {
                    for s in [-1.0,1] {
                        let a=prev.foot(s),b=m.foot(s)
                        if t>=5 && t<=7 && !a.planted && b.planted {contacts+=1}
                        if a.planted && b.planted {
                            precondition(simd_distance(a.sole,b.sole)<0.00001)
                            if b.roll*a.roll>=0 {
                                let pivot=abs(a.roll)>abs(b.roll) ? a.pivot : b.pivot
                                precondition(simd_distance(a.at(pivot,0),b.at(pivot,0))<0.00001)
                            }
                        }
                        precondition(simd_distance(prev.knee(s),m.knee(s))<6)
                        precondition(simd_distance(prev.hand(s),m.hand(s))<8)
                        longest=max(longest,simd_distance(m.hand(s),m.shoulder(s)))
                    }
                }
                if (3.56...4.12).contains(t) {precondition(m.plus.planted && m.minus.planted)}
                if (7.0...8.5).contains(t) {precondition(m.plus.planted && m.minus.planted)}
                if t>=8.88 {precondition(abs(m.hand(-1).y+7)<0.000001)}
                let cat=RestCompanion(t)
                precondition(cat.fore+0.00001>=cat.rear)
                if t>9.7 {precondition(cat.rear==1 && cat.fore==1)}
                if i%2==0 {
                    _=scene.desktop(in:canvas,at:t)
                    var count=0
                    for y in 240..<580 {for x in 0..<450 where pixels[450*y+x]>>24>110 {
                        left=min(left,x);right=max(right,x);top=min(top,y);bottom=max(bottom,y);count+=1
                    }}
                    precondition(count>17000)
                }
                previous=m
            }
        }
        print("Extent",left,top,right,bottom,"max reach",longest,"post-turn contacts",contacts)
        precondition(contacts==2 && left>0 && right<449 && bottom<579)
        for (t,side) in [(0.31,1.0),(0.91,-1.0),(1.51,1.0),(2.11,-1.0),(2.71,1.0),(5.81,1.0),(6.72,-1.0)] {
            let m=RestMotion(t)
            let d=t<3 ? -1.0:1.0
            precondition((m.foot(side).sole.x-m.foot(-side).sole.x)*d>0)
            precondition((m.hand(side).x-m.shoulder(side).x)*d<0)
            precondition((m.hand(-side).x-m.shoulder(-side).x)*d>0)
            precondition(m.foot(side).roll<0 && abs(RestMotion(t+0.14).foot(side).roll)<0.001)
        }
        let clip=SpringStroll(bundle: bundle)!
        for start in [0.0,750.0] {
            clip.play(at:0,rest:true)
            var last=start
            for tick in 0...846 {
                let t=Double(tick)/60
                clip.advance(at:t,reduced:false)
                if tick<846 {
                    precondition(clip.playingRest && clip.active)
                    let x=clip.windowX(origin:start,width:180,range:0...900)
                    precondition(abs(x-last)<4 && (0...900).contains(x))
                    last=x
                    if (600...750).contains(tick) {precondition(clip.index==600 && clip.opacity==1)}
                    if tick==180 {
                        let a=RestMotion(t),cat=RestCompanion(t)
                        let bounds=CGRect(x:0,y:0,width:450,height:580)
                        func test(_ x:Double,_ y:Double,_ target:PetMotion.Target) {
                            let pos=CGPoint(x:clip.mirrored ? 450-x:x,y:y)
                            precondition(clip.target(at:pos,in:bounds)==target)
                        }
                        test(81,567+(a.neck.y-51)*0.745,.natsume)
                        test(81+(cat.x-a.hip.x)*0.745,567-56,.cat)
                        test(5,27,.background)
                    }
                }
            }
            precondition(!clip.active && abs(last-start)<0.01)
        }
        clip.play(at:50,rest:true)
        clip.advance(at:51,reduced:true)
        precondition(!clip.active)
        clip.play(at:52)
        clip.advance(at:53,reduced:false)
        precondition(!clip.playingRest && clip.active)
        clip.cancel()
        print("PASS landed heels, opposing arms, 2 steps, braced sitting, paws first, both edges, hit testing, hold, reduced motion, old action")
    }
}
