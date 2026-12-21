import AppKit
import simd

/// Watercolour washes sit inside a fine umber outline. The shapes are built
/// in joint coordinates, so creases travel with the fabric and shoes.
struct RestPaint {
    typealias V=RestPoint
    let c:CGContext
    init(_ c:CGContext) { self.c=c;c.setLineCap(.round);c.setLineJoin(.round) }
    static let space=CGColorSpace(name:CGColorSpace.sRGB)!
    func color(_ rgb:Int,_ a:Double=1)->CGColor {
        CGColor(srgbRed:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255,alpha:a)
    }
    func path(_ p:V)->CGMutablePath {let v=CGMutablePath();v.move(to:p.cg);return v}
    func area(_ pts:[V])->CGMutablePath {
        let p=path(pts[0]);for v in pts.dropFirst(){p.line(v)};p.closeSubpath();return p
    }
    func fill(_ p:CGPath,_ rgb:Int,_ a:Double=1){
        c.addPath(p); c.setFillColor(color(rgb,a));c.fillPath()
    }
    func edge(_ p:CGPath,_ ink:Int=0x604d40,_ width:Double=1.5,_ a:Double=0.85){
        c.setStrokeColor(color(ink,a));c.setLineWidth(width);c.addPath(p);c.strokePath()
    }
    func line(_ p:V,_ end:V,_ ink:Int=0x604d40,_ width:Double=1.2,_ a:Double=0.66){
        let v=path(p);v.line(end);edge(v,ink,width,a)
    }
    func arc(_ p:V,_ control:V,_ end:V,_ ink:Int=0x604d40,_ width:Double=1.1,_ a:Double=0.65){
        let v=path(p);v.q(control,end);edge(v,ink,width,a)
    }
    func oval(_ p:V,_ w:Double,_ h:Double,_ rgb:Int,_ a:Double=1,_ outline:Int?=nil,_ width:Double=1.2) {
        let shape=CGPath(ellipseIn:CGRect(x:p.x-w,y:p.y-h,width:w*2,height:h*2),transform:nil)
        fill(shape,rgb,a)
        if let outline {edge(shape,outline,width)}
    }
    func wash(_ p:CGPath,_ top:Int,_ bottom:Int,_ outline:Int=0x654f3f,_ width:Double=1.5,_ alpha:Double=0.85) {
        let b=p.boundingBoxOfPath
        c.saveGState()
        c.addPath(p);c.clip()
        let grad=CGGradient(colorsSpace:Self.space,colors:[color(top),color(bottom)] as CFArray,locations:[0,1])!
        c.drawLinearGradient(grad,start:CGPoint(x:b.minX,y:b.minY),end:CGPoint(x:b.midX+0.29*b.width,y:b.maxY),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
        if width>0 {edge(p,outline,width,alpha)}
    }
    func contact(_ point:V,_ w:Double,_ h:Double,_ opacity:Double) {
        guard opacity>0.001 else{return}
        c.saveGState()
        c.translateBy(x:point.x,y:point.y)
        c.scaleBy(x:w,y:h)
        let g=CGGradient(colorsSpace:Self.space,colors:[color(0x674939,opacity),color(0x7d6555,opacity*0.58),color(0x826957,0)] as CFArray,locations:[0,0.53,1])!
        c.drawRadialGradient(g,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:1,options:[])
        c.restoreGState()
    }
    func tone(_ a:Int,_ b:Int,_ t:Double)->Int {
        var rgb=0
        for index in [0,8,16] {
            let l=(a>>index)&255,r=(b>>index)&255
            rgb |= Int((Double(l)+Double(r-l)*t).rounded())<<index
        }
        return rgb
    }
    func shoe(_ f:RestFoot, near:Double){
        let amount=abs(f.yaw)
        let side=f.yaw<0 ? -1.0:1.0
        // The toe box foreshortens continuously through the frontal pose.
        let w=15.0+8.0*amount
        let mid=7*f.yaw
        let angle=atan2(sin(f.roll)*f.yaw,cos(f.roll))
        c.saveGState()
        c.translateBy(x:f.sole.x+f.yaw*f.pivot,y:f.sole.y)
        c.rotate(by:angle)
        c.translateBy(x:mid-f.yaw*f.pivot,y:0)
        func q(_ x:Double,_ y:Double)->V { V(x*w/23,y) }
        let s=path(q(-22,-3))
        s.b(q(-23,-12),q(-22,-19),q(-15,-21))
        s.q(q(-6,-23),q(3,-20))
        s.q(q(14,-18),q(20,-12))
        s.q(q(24,-9),q(22,-4))
        s.q(q(22,-1),q(18,-0.8))
        s.q(q(1,0),q(-19,-0.8));s.q(q(-22,-1),q(-22,-3));s.closeSubpath()
        wash(s,tone(0x86634f,0x9e7657,near),tone(0x59463d,0x6c5041,near),0x4e382c,1.55)
        let sole=path(q(-22,-5.4));sole.q(q(0,-3),q(22,-5.4));sole.q(q(23,-1),q(18,-0.8))
        sole.q(q(1,0.1),q(-19,-0.8));sole.q(q(-22,-1),q(-22,-5.4))
        fill(sole,0x503d34,0.86);edge(sole,0x493226,0.98)
        arc(q(-19,-3.6),q(-1,-1.6),q(20,-3.6),0xd7b69c,0.84,0.58)
        arc(q(-17,-10),q(1+side*7,-4),q(18,-10),0x493124,1.0,0.71)
        let saddle=path(q(-11*side,-17))
        saddle.q(q(0,-11),q(10*side,-15))
        saddle.line(q(14*side,-11));saddle.q(q(0,-7),q(-10*side,-13));saddle.closeSubpath()
        fill(saddle,0x825e48,0.88);edge(saddle,0x4d362b,0.95)
        arc(q(5,-14),q(12,-15),q(16,-11),0xffdfbc,1.25,0.34)
        c.restoreGState()
    }
    func leg(_ m:RestMotion,_ side:Double) {
        let near=restEase(0.5,-0.5,side*m.pelvisYaw)
        let a=m.socket(side), k=m.knee(side),foot=m.foot(side),h=foot.ankle
        let thigh=(k-a).direction,shin=(h-k).direction
        let r=thigh.normal, s=shin.normal
        let cuff=h+shin*1.7
        let shade=tone(0x6c5547,0x876e59,near)
        let top=tone(0xb9a690,0xd4c5ae,near),base=tone(0xa38c78,0xc5b29b,near)
        let outline=0x675244
        // The outline runs continuously across each knee. Near a deep fold
        // the outside follows the kneecap and the inside tucks under it.
        let joint=(r+s).direction
        let p=path(a+r*18-thigh*3)
        p.q(a+r*20+thigh*24,k+r*16-thigh*7)
        p.q(k+joint*19,k+s*15+shin*9)
        p.q((k+cuff)*0.5+s*13,cuff+s*15-shin*6)
        p.line(cuff+s*16-shin*2)
        p.q(cuff+shin*5,cuff-s*15)
        p.line(cuff-s*14-shin*5)
        p.q((k+cuff)*0.5-s*16,k-s*15+shin*7)
        p.q(k-joint*19,k-r*16-thigh*6)
        p.q(a-r*20+thigh*25,a-r*18-thigh*3)
        p.b(a-r*16-thigh*18,a+r*16-thigh*18,a+r*18-thigh*3);p.closeSubpath()
        shoe(foot,near:near)
        wash(p,top,base,outline,1.65)
        c.saveGState();c.addPath(p);c.clip()
        let v=path(a-r*25-thigh*16)
        v.q(a-r*8+thigh*15,k-r*10-thigh*5);v.line(k+s*6+shin)
        v.line(k-s*10+shin*7);v.q((k+cuff)*0.5-s*8,cuff-s*9)
        v.line(cuff-s*23+shin*5);v.line(k-s*26);v.closeSubpath();fill(v,shade,0.35)
        let fold=path(k+r*16-thigh*8)
        fold.q(k+thigh*0.5,k+shin*10+s*13);fold.line(k+shin*3+s*5);fold.closeSubpath();fill(fold,shade,0.48)
        arc(k+shin*8+s*14,k+shin*4+s*7,k+shin*4+s*3,shade,1.13,0.75)
        arc(k+shin*12+s*14,k+shin*12+s*10,k+shin*7+s*6,shade,0.83,0.54)
        arc(k-r*13-thigh*8,k-r*7-thigh*6,k-r*5-thigh*2,shade,1.07,0.65)
        fill(area([cuff-s*18-shin*9,cuff+s*11-shin*6,cuff-s*8-shin*4]),shade,0.48)
        arc(a+r*11+thigh*8,(a+k)*0.5+r*10,k+r*11-thigh*8,0xf5e0c4,1.24,0.46)
        arc(k-s*9+shin*9,(k+cuff)*0.5-s*10,cuff-s*10-shin*10,outline,0.78,0.46)
        arc(cuff-s*12-shin*15,cuff-shin*9,cuff+s*5-shin*9,shade,1.24,0.63)
        arc(cuff-s*14-shin*6,cuff+shin*0.6,cuff+s*13-shin*5,outline,0.87,0.66)
        c.restoreGState()
        if m.seat>0.35 {
            let t=restEase(0.35,0.9,m.seat)
            arc(a+r*14+thigh*4,a+thigh*12,a-r*4+thigh*19,outline,1.17,t*0.61)
        }
    }
    func bag(_ m:RestMotion)->V {
        let sway=m.lag*4.4-3*m.hair
        let loose=restEase(7.8,9.08,m.t)
        return m.body(51-14*m.chestYaw+sway,-3-2.5*m.lag)+V(-6*loose,-5*loose)
    }
    func satchel(_ m:RestMotion) {
        let b=bag(m)
        c.saveGState()
        c.translateBy(x:b.x,y:b.y)
        c.rotate(by:-0.2+m.lag*0.10+0.05*m.hair+0.06*m.seat)
        c.scaleBy(x:1-0.26*restEase(-0.3,0.8,m.chestYaw),y:1.0-0.10*m.seat)
        let box=CGPath(roundedRect:CGRect(x:-25,y:-24,width:51,height:46),cornerWidth:6,cornerHeight:6,transform:nil)
        wash(box,0x997358,0x78563f,0x584030,1.7)
        let lid=path(V(-25,-19))
        lid.q(V(-25,-26),V(-18,-25));lid.line(V(20,-25));lid.q(V(27,-25),V(26,-17))
        lid.line(V(25,-2));lid.q(V(2,4),V(-24,0));lid.closeSubpath()
        wash(lid,0xad8664,0x987251,0x674830,1.45)
        arc(V(-21,3),V(3,7),V(23,1),0x4c382e,1.5,0.48)
        arc(V(-17,-21),V(4,-23),V(22,-21),0xf6d6ac,1.0,0.64)
        for i in 0...10 {let x=Double(i)*3.8-19;line(V(x,17),V(x+1.8,17),0xf3d4aa,0.75,0.64)}
        let latch=CGPath(roundedRect:CGRect(x:-4,y:-4,width:11,height:10),cornerWidth:2,cornerHeight:2,transform:nil)
        fill(latch,0x6f533c);edge(latch,0xe4c38a,1.4)
        line(V(1.5,-2),V(1.5,3),0xf6dfaf,1.4,0.9)
        c.restoreGState()
    }
    func torso(_ m:RestMotion) {
        let yaw=m.chestYaw, turn=restEase(-0.69,0.69,yaw)
        let center=yaw*14
        let flop=m.lag*2.9
        let w=m.shoulderWidth
        let bunch=restEase(7.6,9.1,m.t)
        func q(_ x:Double,_ y:Double)->V {m.body(x,y)}
        let waist=path(q(-34,-15))
        waist.q(q(-35,12+6*bunch),q(-23,11+6*bunch));waist.q(q(0,8+10*bunch),q(29,9+3*bunch));waist.q(q(36,-3),q(29,-17));waist.closeSubpath()
        wash(waist,0xc6b69f,0xb29c83,0x695346,1.5)
        let shirt=path(q(-w,-93))
        shirt.q(q(0,-131),q(w,-93));shirt.line(q(33,-4))
        shirt.q(q(center,7),q(-34,-4));shirt.closeSubpath();wash(shirt,0xfff7e9,0xeee5d9,0x795f52,1.4)
        let skin=area([q(-13,-127),q(14,-127),q(center*0.6+9,-99),q(center,-84),q(center*0.5-10,-101)])
        wash(skin,0xcb937e,0xfcdcc4,0x896858,1.2)
        arc(q(center,-89),q(center*0.7+3,-57),q(center*0.8,-3),0x8b7265,0.95,0.7)
        for y in [-73.0,-52,-31,-11] {oval(q(center+2,y),1.7,1.6,0xa28d79,0.88)}
        for z in [-1.0,1.0] {
            let hem=8.5+m.hair*1.3+z*flop*0.7-bunch*1.8
            let front=center*0.7
            let panel=path(q(z*12,-108))
            panel.q(q(z*w,-110),q(z*(w+5),-88))
            panel.q(q(z*33,-53),q(z*(37+4*bunch)+flop,-26))
            panel.line(q(z*(40+3*bunch)+flop,hem-10))
            panel.line(q(z*(39+3*bunch)+flop,hem))
            panel.q(q(z*29+flop,hem+3),q(front+z*(16+6*bunch)+flop,hem+0.7))
            panel.q(q(center+z*9+flop,-26),q(center+z*8,-57))
            panel.q(q(center+z*6,-85),q(z*12,-108));panel.closeSubpath()
            wash(panel,z<0 ? 0xceD7b7:0xc2ccae,0xa3b192,0x5d614f,1.4)
            c.saveGState();c.addPath(panel);c.clip()
            let shade=path(q(z*32,-92))
            shade.q(q(z*27,-61),q(z*21,-52));shade.line(q(z*31,-59))
            shade.line(q(z*24,-29));shade.q(q(z*35,-21),q(z*29,hem))
            shade.line(q(z*51,hem+6));shade.line(q(z*52,-101));shade.closeSubpath()
            fill(shade,0x5e725b,0.24)
            arc(q(center+z*12,-70),q(front+z*11,-39),q(front+z*(21+6*bunch)+flop,hem),0x65705a,1.0,0.8)
            arc(q(z*47,hem-10),q(z*30,hem-7),q(front+z*10,hem-9),0x62715a,1.2)
            for i in 0...9 {
                let x=flop+z*(Double(i)*3.6+12)
                line(q(x,hem-7),q(x+0.3,hem+1),0x63705c,0.9,0.49)
            }
            arc(q(z*37,-24),q(z*31,-22),q(z*27,-15),0x576b56,1.2,0.63)
            arc(q(z*36,-19),q(z*33,-21),q(z*27,-18),0x576b56,0.86,0.61)
            let pocket=path(q(z*36,-37))
            pocket.line(q(z*22+front*0.5,-34));pocket.line(q(z*23+front*0.5,-30));pocket.line(q(z*37,-33))
            edge(pocket,0x748065,1.1)
            c.restoreGState()
            let collar=area([q(z*12,-111),q(center,-93),q(center+z*8,-83),q(z*19,-102)])
            wash(collar,0xf9efe1,0xd7cabe,0x877064,1.0)
            if z<0 {for y in [-68.0,-49,-29,-10] {
                oval(q(center+z*(11+(-y<35 ? 3:0)),y),1.9,2.3,0x67654e)
            }}
        }
        let buckle=bag(m)
        let end=buckle+V(-14,-17)
        let start=q(-22,-106)
        let bow=q(10+6*turn,-57)
        for (size,color,alpha) in [(11.0,0x584232,0.94),(8.1,0x966e54,1.0),(5.7,0xb88b66,0.63)] {
            arc(start,bow,end,color,size,alpha)
        }
        let clasp=restMix(end,bow,0.20)
        let v=(end-bow).direction
        let slide=area([clasp+v.normal*6-v*4,clasp-v.normal*6-v*4,clasp-v.normal*6+v*4,clasp+v.normal*6+v*4])
        edge(slide,0x5c412e,2.1);edge(slide,0xddbb87,0.85)
    }
}
extension CGMutablePath {
    func line(_ end:RestPoint){addLine(to:end.cg)}
    func q(_ a:RestPoint,_ end:RestPoint){addQuadCurve(to:end.cg,control:a.cg)}
    func b(_ a:RestPoint,_ b:RestPoint,_ end:RestPoint){addCurve(to:end.cg,control1:a.cg,control2:b.cg)}
}

extension RestPaint {
    func arm(_ m:RestMotion,_ side:Double){
        let a=m.shoulder(side),hand=m.hand(side)
        let support=side<0 ? restEase(8.04,8.79,m.t):0.0
        let rest=side>0 ? restEase(7.94,9.1,m.t):0.0
        let wrist=hand+V(-side*2,-10+support*4+rest*3)
        let bend=13.0+rest*11+support*(-9+8*m.load)
        let k=(a+wrist)*0.5+V(-m.chestYaw*bend+side*4+rest*22,2-0.3*bend+rest*12)
        let u=(k-a).direction,r=u.normal
        let q=(wrist-k).direction,s=q.normal
        let fabric=path(a-r*13-u*3)
        fabric.b(a-r*12-u*24,a+r*12-u*20,a+r*14-u*4)
        fabric.q(a+u*15+r*13,k+r*14-u*3)
        fabric.q(k+r*17,k+s*13+q*8)
        fabric.q(wrist+s*16-q*12,wrist+s*12-q*6)
        fabric.line(wrist+s*11)
        fabric.q(wrist+q*3,wrist-s*10)
        fabric.line(wrist-s*12-q*6)
        fabric.q(wrist-s*14-q*15,k-s*14+q*8)
        fabric.q(k-r*16,k-r*13-u*6)
        fabric.q(a-r*16+u*15,a-r*13-u*3)
        fabric.closeSubpath()
        let outline=0x565b48
        let rear=restEase(-0.5,0.5,side*m.chestYaw)
        let palm=path(wrist+s*9-q*3)
        if support>0 {
            let bend=restEase(8.14,8.78,m.t)
            func finger(_ x:Double,_ y:Double,_ tx:Double,_ ty:Double)->V {
                restMix(hand+V(x,y),hand+V(tx,ty),bend)
            }
            palm.q(finger(-12,-1,-11,-3),finger(-9,6,-17,3))
            palm.q(finger(-8,12,-20,7),finger(-4,9,-15,6))
            palm.q(finger(-2,12,-10,7),finger(1,9,-6,6))
            palm.q(finger(4,11,0,7),finger(6,6,6,6))
            palm.q(finger(10,6,13,6),finger(8,-1,11,1))
        } else {
            palm.q(hand+V(-12,1),hand+V(-7,6))
            palm.q(hand+V(-6,10),hand+V(-3,8))
            palm.q(hand+V(0,12),hand+V(2,8))
            palm.q(hand+V(6,11),hand+V(7,6))
            palm.q(hand+V(10,6),hand+V(9,-2))
        }
        palm.line(wrist-s*8-q*3);palm.closeSubpath()
        wash(palm,0xe0b69b,0xffe1c2,0x805d49,1.3)
        if support>0.45 {
            arc(hand+V(-8,2),hand+V(-11,4),hand+V(-11,6),0x9e735d,0.85)
            arc(hand+V(-2,3),hand+V(-6,5),hand+V(-6,6),0x9e735d,0.85)
        } else {
            for x in [-3.0,2] {arc(hand+V(x,3),hand+V(x+1,6),hand+V(x,8),0x956e54,0.85)}
            arc(hand+V(-7,-2),hand+V(-4,0),hand+V(-6,3),0x966b52,0.95)
        }
        wash(fabric,tone(0xcad5b6,0xb5c4a5,rear),tone(0xb0be9e,0x9eaa8b,rear),outline,1.45)
        c.saveGState();c.addPath(fabric);c.clip()
        let shady=path(a-r*16-u*7)
        shady.q(a-r*10+u*19,k-r*7-u*4)
        shady.line(k+s*6+q*4);shady.line(k-s*9+q*6)
        shady.q(wrist-s*5-q*9,wrist-s*10);shady.line(wrist-s*18)
        shady.line(k-s*23);shady.closeSubpath();fill(shady,0x75836c,0.34)
        arc(k-r*13-u*8,k-r*7-u*5,k-s*6+q*2,0x576b56,1.16,0.62)
        arc(k-r*9+q*8,k-r*3+q*5,k-r*6+q*5,0x576b56,1.10,0.70)
        arc(k+r*13-u*3,k+r*7-u*7,k-s*2+q*4,outline,1.1,0.53)
        arc(k+s*11+q*6,k+s*10+q*12,k+s*6+q*15,outline,0.96,0.55)
        arc(wrist+s*13-q*8,wrist-q*12,wrist-s*12-q*8,outline,1.0,0.71)
        for j in -3...3 {
            let point=wrist+s*(3.3*Double(j))
            line(point-q*8,point,0x626b55,0.84,0.63)
        }
        arc(a+r*7-u*8,a+r*13+u*11,k+r*10-u*11,0xfffbe0,1.45,0.36)
        c.restoreGState()
    }
    func actor(_ m:RestMotion,_ head:RestPortrait) {
        let near=m.chestYaw<0 ? 1.0 : -1.0
        let front=m.pelvisYaw<0 ? 1.0 : -1.0
        contact(V(m.hip.x,2),68,6.5,0.10+m.seat*0.08)
        for sign in [-1.0,1.0] {
            let f=m.foot(sign)
            contact(V(f.sole.x+f.yaw*6,sign*m.pelvisYaw>0 ? -5:1),32,4.8,
                    0.20*restEase(-24,0,f.sole.y))
        }
        leg(m,-front)
        arm(m,-near)
        leg(m,front)
        torso(m)
        satchel(m)
        if m.seat>0.25 {
            // Let the hems settle against the bent thighs.
            let w=restEase(0.25,0.87,m.seat)
            arc(m.body(-32,0),m.body(-17,6),m.body(-10,-5),0x67715e,1.1,w*0.55)
        }
        let appearance = restEase(0.32,0.045,abs(m.chestYaw))
        if appearance>0 {
            c.saveGState()
            c.setAlpha(appearance)
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            arm(m,-near)
            c.endTransparencyLayer()
            c.restoreGState()
        }
        arm(m,near)
        head.draw(self,m)
    }
}
