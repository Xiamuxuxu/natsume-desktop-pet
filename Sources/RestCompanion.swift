import AppKit
import simd

/// Four paws have independent contact times. After the approach, the
/// front paws fold under the chin before the hindquarters take the weight.
struct RestCompanion {
    typealias V=RestPoint
    let t:Double
    let x,ground,phase,bob,fore,rear,relax,energy:Double
    static func travel(_ t:Double)->Double {
        let s=restUnit((t-2.85)/1.15)
        let cruise=69*(min(t,2.85)+1.15*s*(1-s*s*(1-0.5*s)))
        return cruise+restSmooth([(4.04,0),(4.72,6),(5.56,10),(6.62,15),(7.32,26),(7.93,40)],t)
    }
    static func line(_ t:Double)->Double { -13+15*restEase(4.9,7.97,t) }
    init(_ t:Double) {
        self.t=t
        x=757-Self.travel(t)
        ground=Self.line(t)
        fore=restEase(7.95,8.93,t)
        rear=restEase(8.49,9.50,t)
        relax=restEase(8.68,9.68,t)
        let approach=restEase(4.72,5.46,t)*(1-restEase(7.28,8.03,t))
        energy=1-restEase(3.23,4.13,t)+0.68*approach
        phase=t/0.88+0.13
        bob=(3.75*cos(4 * .pi * (phase-0.08))-1.05*sin(2 * .pi * phase))*energy
    }
    func paw(_ p:RestPaint,front:Bool,near:Bool) {
        let offset=(front ? 0.0:0.55)+(near ? 0:0.5)
        let u=phase+offset
        let step=u-floor(u)
        let stamp=(floor(u)-0.13-offset)*0.88
        let alpha=restEase(0.55,1,step)
        let stance=stamp+0.242
        let a=Self.travel(stance),b=Self.travel(stance+0.88)
        let px=Self.travel(t)-(a+(b-a)*alpha)
        let floor=Self.line(stance)+(Self.line(stance+0.88)-Self.line(stance))*alpha-ground
        let pads=restEase(7.58,8.03,t)
        let lift=pow(sin(Double.pi*restUnit((step-0.55)/0.45)),2)*energy
        let base=(front ? -33.0:70.0)+(near ? 4:-7)
        let tuck=front ? fore:rear
        let folding=front ? -20.0: -18.0
        let tx=base+px*(1-pads)+folding*tuck
        let ty=(near ? 0.0:-6)+floor*(1-pads)-(front ? 12.5:10.5)*lift
        let joint=V(base+(front ? -2:5),-45+bob+(front ? 16:14)*tuck)
        let toe=V(tx,ty)
        let bend=(front ? -8.0:11.0)*(0.16+0.84*lift)+tuck*(front ? 4:13)
        let knee=restMix(joint,toe,0.48)+V(bend,0)
        let w=front ? 12.8:16.0
        let foot=p.path(joint-V(w,0))
        foot.b(knee-V(w,7),knee-V(6,0),toe-V(9,6))
        foot.b(toe-V(13,0),toe-V(4,-0.4),toe+V(1,-0.7))
        foot.q(toe+V(7,0),toe+V(8,-5))
        foot.b(knee+V(13,5),knee+V(w,1),joint+V(w,-1))
        foot.closeSubpath()
        p.contact(V(tx,ty+1),13.5,3.3,(1-lift)*0.14)
        p.wash(foot,near ? 0xf9f7f2:0xe5e0df,near ? 0xf4f2ef:0xcac7c8,0x695955,1.32)
        for z in [-5.0,0.0] {p.arc(toe+V(z,-1),toe+V(z,-3),toe+V(z+1,-4),0x9d8d89,0.91)}
    }
    func draw(_ p:RestPaint) {
        let c=p.c
        c.saveGState()
        c.translateBy(x:x,y:ground)
        p.contact(V(3,1),123,7,0.12+rear*0.13)
        let breath=sin(t*3.32)
        let rise=bob+1.3*breath
        let settle=12*fore+11*rear
        let rearY=rise+20*rear
        let tailAngle=0.52*sin(6.19*t-0.4)*energy+0.29*sin(3.7*t)+1.44*rear
        let tail=V(89,-83+rearY)+V(28*sin(tailAngle+0.5),-29*cos(tailAngle+0.5))
        let tailBase=V(78,-76+rearY)
        let tailInk=0x6b5b57
        p.line(tailBase,tail,tailInk,25,0.9);p.line(tailBase,tail,0xf5f1ec,22.5,1)
        p.oval(tail,16.8,17.6,0xf2efed,1,tailInk,1.45)
        p.oval(tail+V(1,-3),14.6,13.4,0xfffefa,0.85)
        paw(p,front:false,near:false);paw(p,front:true,near:false)
        let left=V(-60,-76+rise+21*fore)
        let rump=V(100+rear*5,-69+rearY)
        let belly=V(23,-20+rise+19*rear)
        let body=p.path(left)
        body.b(V(-63,-128+rise+14*fore),V(13,-149+rise+6*rear),V(57,-126+rearY*0.5))
        body.q(V(99,-113+rearY),rump)
        body.b(rump+V(1,38),V(72,-17+rise+17*rear),belly)
        body.b(V(-40,-19+rise+15*fore),V(-63,-36+rise+21*fore),left)
        p.wash(body,0xfffcf8,0xf1eeec,0x685752,1.72)
        c.saveGState();c.addPath(body);c.clip()
        let shadow=p.path(V(-65,-69+rise+settle))
        shadow.b(V(-32,-18+rise+settle),V(80,-14+rise+settle),V(103,-78+rearY))
        shadow.line(V(108,10));shadow.line(V(-70,10));shadow.closeSubpath()
        p.fill(shadow,0xa69b9f,0.32)
        let patch=p.path(V(-12,-146+rise))
        patch.b(V(-7,-93+rise+14*fore),V(65,-79+rearY),V(88,-98+rearY))
        patch.line(V(91,-145+rearY));patch.closeSubpath()
        p.wash(patch,0xa29a8e,0x87817e,0,0)
        let ginger=p.path(V(-15,-98+rise+fore*12))
        ginger.b(V(13,-124+rise+fore*12),V(63,-133+rearY),V(93,-101+rearY))
        ginger.line(V(91,-146+rearY));ginger.line(V(-20,-147+rise));ginger.closeSubpath()
        p.wash(ginger,0xf9bf68,0xe79a4b,0,0)
        c.restoreGState()
        p.edge(body,0x685752,1.45)
        paw(p,front:false,near:true)
        paw(p,front:true,near:true)
        // Blend each limb into the flank without moving the toe.
        let cover=p.path(V(-51,-68+rise+17*fore))
        cover.q(V(-51,-38+rise+18*fore),V(-20,-34+rise+19*fore))
        cover.line(V(-8,-69+rise+13*fore));cover.closeSubpath();p.fill(cover,0xf6f3ef)
        let haunch=p.path(V(38,-44+rearY))
        haunch.b(V(50,-83+rearY),V(95,-73+rearY),V(94,-44+rearY))
        haunch.q(V(86,-16+rearY),V(47,-30+rearY));haunch.closeSubpath()
        p.fill(haunch,0xf4f1ee)
        p.arc(V(43,-42+rearY),V(50,-59+rearY),V(65,-59+rearY),0x93867f,1.0,0.38)
        let curl=restEase(8.68,9.45,t)
        if curl>0 {
            let ha=p.path(V(50,-47+rearY))
            ha.b(V(49,-27+rearY),V(30,-31+rearY),V(31,-22+rearY))
            ha.b(V(30,-14+rearY),V(83,-17+rearY),V(95,-48+rearY))
            p.fill(ha,0xf4f1ee,curl);p.edge(ha,0x81716c,1.6,curl)
        }
        let pitch=0.025*sin(.pi*2*phase-0.7)*energy+0.125*restEase(3.1,4.35,t)-0.17*fore
        let head=V(-44-9*fore-3*relax,-108+rise+33*fore+16*relax+energy*sin(phase*6.28)*1.1)
        c.translateBy(x:head.x,y:head.y);c.rotate(by:pitch)
        face(p)
        c.restoreGState()
    }
    private func face(_ p:RestPaint) {
        let c=p.c
        let ear=sin(3.2*t)*0.7+sin(.pi*restEase(4.15,4.55,t))*4.8
        let outline=0x675552
        let head=p.path(V(-49,-18))
        head.q(V(-49,-40),V(-36,-56+ear));head.q(V(-34,-60+ear),V(-15,-45))
        head.q(V(2,-48),V(20,-44));head.q(V(43,-58),V(49,-53))
        head.q(V(52,-45),V(46,-23))
        head.b(V(60,3),V(50,36),V(19,42))
        head.b(V(-21,52),V(-52,34),V(-54,10))
        head.q(V(-55,-6),V(-49,-18))
        p.oval(V(0,29),46,22,0x9f3830,1,0x6a3b35,1.45)
        p.wash(head,0xfffefa,0xf6f4f1,outline,1.65)
        c.saveGState();c.addPath(head);c.clip()
        let ginger=p.path(V(-33,-28));ginger.q(V(-28,-47),V(-10,-50))
        ginger.line(V(12,-53));ginger.line(V(4,-18));ginger.q(V(-39,-8),V(-33,-28))
        p.fill(ginger,0xeca95c)
        let grey=p.path(V(-15,-17));grey.q(V(-10,-41),V(0,-48));grey.line(V(24,-49))
        grey.b(V(11,-30),V(11,-13),V(-15,-17));p.fill(grey,0x8c8582)
        let contour=p.path(V(-54,2))
        contour.b(V(-35,49),V(27,53),V(52,2))
        contour.line(V(58,49));contour.line(V(-52,49));contour.closeSubpath()
        p.fill(contour,0xaa9391,0.15)
        let blush=0xe7aba3
        p.fill(p.area([V(-45,-31),V(-36,-49+ear),V(-28,-42)]),blush,0.80)
        p.fill(p.area([V(32,-37),V(46,-49),V(42,-27)]),blush,0.86)
        c.restoreGState()
        let shut=max(relax,sin(.pi*restEase(1.65,1.89,t)),sin(.pi*restEase(4.36,4.72,t)))
        for side in [-1.0,1.0] {
            let x=side>0 ? 4.0 : -38.0
            let w=side>0 ? 13.0 : 8.2
            let up=restEase(3.04,4.6,t)*(1-fore)
            let y=2-up*2.7
            let eye=p.path(V(x-w,y+2))
            eye.q(V(x,y-15+shut*10),V(x+w,y+1))
            eye.q(V(x,y+1-7*shut),V(x-w,y+2))
            p.fill(eye,0xfffcf1)
            c.saveGState();c.addPath(eye);c.clip()
            p.oval(V(x-w*0.32,y-2-up),w*0.34,8.4,0x4a403b)
            p.oval(V(x-w*0.42,y-5-up),1.3,1.5,0xffffff,0.91)
            c.restoreGState()
            p.edge(eye,0x453938,1.55)
            let mx=side>0 ? 26.0 : -48.0
            for i in 0...2 {
                let d=Double(i)
                p.arc(V(mx-4,d*6+1),V(mx,d*6+0.5),V(mx+4,d*7-2),0xb34039,2.0,0.8)
            }
        }
        let open=sin(.pi*restEase(1.14,3.91,t))*0.86+sin(.pi*restEase(5.43,6.84,t))*0.58
        let snout=V(-18,13)
        if open>0.01 {
            let mouth=p.path(snout-V(7,0));mouth.q(snout+V(0,28*open),snout+V(7,0))
            p.fill(mouth,0xdd8477);p.edge(mouth,0x68403c,1.2)
        }
        p.arc(V(-29,11),V(-26,19),snout,0x503c34,1.6,1)
        p.arc(snout,V(-9,19),V(-6,11),0x503c34,1.6,1)
        p.fill(p.area([V(-21,9),V(-15,9),snout]),0x8d5e51)
        let pendulum=0.29*sin(phase*2 * .pi-0.8)*energy+0.08*sin(4*t)
        let bell=V(-8+15*sin(pendulum),51-5*relax)
        p.oval(bell,9.4,9.8,0xd59b36,1,0x705035,1.6)
        p.oval(bell+V(-1.5,-3),6.6,5.2,0xffdd73)
        p.oval(bell+V(-3,-5),2.1,1.4,0xfff4cd)
        p.oval(bell+V(0,2),2.8,2.8,0x523d34)
        p.line(bell+V(0,3),bell+V(0,9),0x523d34,1.9,1)
    }
}
