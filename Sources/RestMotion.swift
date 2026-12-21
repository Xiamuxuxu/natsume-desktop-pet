import AppKit
import simd

typealias RestPoint = SIMD2<Double>
extension RestPoint {
    var cg:CGPoint { CGPoint(x:x,y:y) }
    var normal:Self { Self(-y,x) }
    var direction:Self { self/Swift.max(0.00001,simd_length(self)) }
}
@inline(__always) func restUnit(_ t:Double)->Double { min(1,max(0,t)) }
@inline(__always) func restEase(_ a:Double,_ b:Double,_ t:Double)->Double {
    let u=restUnit((t-a)/(b-a))
    return u*u*(3-2*u)
}
func restMix(_ a:RestPoint,_ b:RestPoint,_ t:Double)->RestPoint { a+(b-a)*t }
func restSmooth(_ keys:[(Double,Double)],_ time:Double)->Double {
    guard time>keys[0].0 else {return keys[0].1}
    guard let i=keys.firstIndex(where:{$0.0>time}) else {return keys.last!.1}
    let a=keys[i-1],b=keys[i],dt=b.0-a.0,u=(time-a.0)/dt
    func slope(_ j:Int)->Double {
        if j==0 || j==keys.count-1 {return 0}
        let v=keys[j],l=keys[j-1],r=keys[j+1]
        let f=(v.1-l.1)/(v.0-l.0),g=(r.1-v.1)/(r.0-v.0)
        return f*g>0 ? 2*f*g/(f+g):0
    }
    return a.1+(b.1-a.1)*u*u*(3-2*u)+dt*u*(1-u)*((1-u)*slope(i-1)-u*slope(i))
}

/// Coordinates in the fixed camera, floor at y=0. Positives face right.
/// The stance phase uses fixed world anchors. Foot roll is about the heel
/// on contact and the ball of the shoe before leaving the ground.
struct RestFoot {
    let sole:RestPoint
    let yaw,roll:Double
    let planted:Bool
    var pivot:Double {roll<0 ? -13:26}
    func at(_ x:Double,_ y:Double)->RestPoint {
        let k=cos(roll),s=sin(roll)
        return sole + RestPoint(yaw*(pivot+(x-pivot)*k-y*s),(x-pivot)*s+y*k)
    }
    var ankle:RestPoint {at(0,-17)}
    var floor:Double {sole.y}
}

struct RestMotion {
    typealias V=RestPoint
    struct Contact {
        let t:Double
        let x:Double
        let yaw:Double
        let height:Double
        let step:Double
        let pivot:Bool
        init(_ t:Double,_ x:Double,_ yaw:Double,_ height:Double,_ step:Double,_ pivot:Bool=false) {
            self.t=t; self.x=x; self.yaw=yaw; self.height=height; self.step=step; self.pivot=pivot
        }
    }
    static let positive:[Contact]=[
        Contact(-0.89,570,-1,0,0),Contact(0.31,450,-1,0,0.53),
        Contact(1.51,330,-1,0,0.53),Contact(2.71,210,-1,0,0.53),
        Contact(3.55,190,-0.81,0,0.27,true),Contact(4.50,196,0.65,-6,0.35,true),
        Contact(5.81,280,1,-6,0.76),Contact(9.54,347,1,-6,0.98,true)
    ]
    static let negative:[Contact]=[
        Contact(-1.49,608,-1,-6,0),Contact(-0.29,488,-1,-6,0.53),
        Contact(0.91,368,-1,-6,0.53),Contact(2.11,248,-1,-6,0.53),
        Contact(3.23,155,-0.96,-6,0.48),Contact(4.90,158,0.86,0,0.36,true),
        Contact(6.72,315,1,0,0.83),Contact(9.77,331,1,0,0.80,true)
    ]
    static func foot(_ t:Double,_ sign:Double)->RestFoot {
        let plus=sign>0
        let list=plus ? positive:negative
        let i=list.lastIndex(where:{$0.t<=t}) ?? 0
        let a=list[i]
        var x=a.x,y=a.height,f=a.yaw
        var roll = a.pivot ? 0 : -0.21*(1-restEase(a.t,a.t+0.123,t))
        var planted=true
        if i+1<list.count {
            let b=list[i+1],take=b.t-b.step
            let u=restUnit((t-take)/b.step)
            let stretch=b.t>9
            if stretch {
                let glide=restEase(0,1,u)
                x += (b.x-a.x)*glide
                roll += -0.39*restEase(0,0.72,u)+0.25*restEase(0.72,1,u)
                planted = u==0 || u==1
            } else {
                let stride=restEase(0,1,u)
                x += (b.x-a.x)*stride
                let lift=b.pivot ? 6.0 : (t>5 ? 20.0:18.0)
                y+=(b.height-a.height)*stride-lift*pow(sin(.pi*u),2)
                f+=(b.yaw-a.yaw)*restEase(0.08,0.93,u)
                if !b.pivot {
                    roll+=0.44*restEase(take-0.14,take+0.05,t)*(1-restEase(0.18,0.74,u))-0.21*restEase(0.62,1,u)
                }
                planted = u==0
            }
        } else if a.t>9 {roll = -0.14}
        return RestFoot(sole:V(x,y),yaw:f,roll:roll,planted:planted)
    }

    let t:Double
    let hip:V
    let plus,minus:RestFoot
    let chestYaw,pelvisYaw,look,lean,seat:Double
    let swing,lag,hair,breath:Double
    var reach:Double {restEase(7.46,8.72,t)}
    var load:Double {restEase(8.56,8.80,t)*(1-restEase(8.85,9.55,t))}
    var walk:Double {1-restEase(3,3.6,t)+restEase(5,5.52,t)*(1-restEase(6.5,7,t))}
    init(_ t:Double) {
        self.t=t
        plus=Self.foot(t,1)
        minus=Self.foot(t,-1)
        let phase=(t-0.31)/0.60
        let fall=restUnit((t-3)/0.55)
        let forward=100*(min(t,3)+0.55*fall*(1-fall*fall*(1-0.5*fall)))
        let go=1-restEase(2.94,3.57,t)
        let turn=restEase(3.62,4.51,t)
        let torso=restEase(3.92,4.87,t)
        let pelvis=restEase(4.08,4.94,t)
        let shift=restSmooth([(3.52,0),(4.1,-6),(4.52,9),(4.96,1),(5.3,8),
                              (5.81,48),(6.27,94),(6.74,124),(7,126.5),
                              (7.38,124),(8.13,107),(8.69,79),(9.09,64),(9.52,65)],t)
        let bob=go*(5.1*cos(.pi*2*(phase-0.089))+0.45*cos(.pi*phase))
        let lower=restSmooth([(2.96,0),(3.24,3),(3.61,-1.9),(3.95,0),(4.22,-2),
                              (4.48,2.4),(4.74,-1.8),(4.96,0),(5.17,1.5),(5.43,-4),
                              (5.87,6),(6.30,-5.4),(6.76,4.2),(7,-0.3),
                              (7.34,5),(7.85,25),(8.33,57),(8.74,87),
                              (9.08,104),(9.25,102.6),(9.63,103.9),(10,103.6)],t)
        hip=V(500-forward+shift,-124+bob+lower)
        chestYaw = -0.69+torso*1.38-0.14*restEase(7.6,9.7,t)
        pelvisYaw = -0.78+pelvis*1.58
        look=turn
        seat=restEase(7.09,9.09,t)
        lean=restSmooth([(0,-0.056),(2.95,-0.05),(3.36,-0.028),(3.75,0.012),
                         (4.52,0.04),(5,0.046),(5.5,0.091),(6.79,0.035),(7,0.01),
                         (7.9,0.32),(8.44,0.47),(8.8,0.36),(9.14,0.09),(9.55,-0.045),(10,-0.025)],t)
        let opp=(minus.sole.x-plus.sole.x+22)*0.46
        let newStep=restEase(5.01,5.28,t)*(1-restEase(6.74,7.2,t))
        swing=opp*go+restSmooth([(5.04,0),(5.78,-34),(6.19,-5),(6.70,29),(7.15,0)],t)*newStep
        lag=sin(.pi*phase-0.79)*go+sin((t-5.14)*3.53)*newStep
        hair=sin(2*Double.pi*(phase-0.13))*go+sin(6.94*(t-5.4))*newStep
        breath=sin(2.80*t-0.35)
    }
    func foot(_ side:Double)->RestFoot {side>0 ? plus:minus}
    func socket(_ side:Double)->V {hip+V(side*(16-6*abs(pelvisYaw)),side*3*pelvisYaw)}
    func knee(_ side:Double)->V {
        let a=socket(side), b=foot(side).ankle
        let v=b-a, d=simd_length(v)
        let forward=pelvisYaw+side*0.11*(1-abs(pelvisYaw))
        let r=56.0*56.0-d*d*0.25
        let bend=sqrt(10+0.5*(r+hypot(r,30)))
        let depth=forward*(1-seat)+seat*0.97
        return (a+b)*0.5-v.normal.direction*(bend*depth)+V(side*3.5*(1-abs(depth)),0)
    }
    var neck:V {hip+V(111*sin(lean),-111*cos(lean)+1.2*breath+2.8*load)}
    var shoulderWidth:Double {38-8.5*abs(chestYaw)}
    func body(_ x:Double,_ y:Double)->V {
        hip+V(x*cos(lean)-y*sin(lean),x*sin(lean)+y*cos(lean)+(-y/111)*(1.2*breath+2.8*load))
    }
    func shoulder(_ side:Double)->V {
        body(side*shoulderWidth,-90+side*chestYaw*4+max(0,-side)*reach*(6+load*9))
    }
    func hand(_ side:Double)->V {
        let a=shoulder(side)
        let b=side*swing
        let outer=side*12
        let relax=a+V(outer+b,95-b*b/245+2*lag*side)
        if side<0 {
            let aim = V(206,-7)
            let back=restSmooth([(7.12,0),(7.8,-22),(8.33,-40),(8.54,-54),(8.75,-62)],t)
            let free=a+V(outer+0.82*back,94-0.0047*back*back)
            let down=restEase(8.53,8.88,t)
            return restMix(restMix(relax,free,restEase(7.1,7.8,t)),aim,down)
        }
        let k=knee(1)
        let balance=a+V(-3+14*sin(.pi*seat),89-13*sin(.pi*seat))
        let rest=k+V(13,-11)
        return restMix(restMix(relax,balance,restEase(7.02,7.9,t)),rest,restEase(8.10,9.34,t))
    }
}
