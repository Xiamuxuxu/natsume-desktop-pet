import AppKit
import simd

// The two fan outfits use local displacements. The illustrated sequences
// read their frames from the same bundle as the corresponding portraits.
struct SummerSequence {
    let look: Int
    let duration: Float
    let film: MotionFilm?
    var isFestival: Bool { film == .apple }
    let bundle: Bundle
    private let fan: SummerFan?

    init(look: Int, bundle: Bundle = .main) {
        precondition((0..<4).contains(look))
        self.look = look
        self.bundle = bundle
        film = [nil, nil, MotionFilm.apple, .water][look]
        duration = film?.duration ?? (look == 0 ? 3.8 : 4.6)
        fan = film == nil ? SummerFan(look: look) : nil
    }

    func pose(at time: Float) -> SummerPose? {
        guard let fan else { return nil }
        return SummerPose(look: look, time: time, duration: duration, fanTrack: fan)
    }
}

// Each sweep has a slow backswing and a quicker stroke towards the cheek.
// Keep the hands and the air they move on one timeline, including the pause
// to eat and the progressively smaller strokes before the nap.
struct SummerFan {
    struct Stroke {
        let start, turn, finish, reach: Float
        init(_ a:Float, _ b:Float, _ c:Float, _ length:Float) {
            start=a; turn=b; finish=c; reach=length
        }

        func angle(_ t:Float) -> Float {
            guard t > start, t < finish else { return 0 }
            let u = t < turn ? (t-start)/(turn-start) : (finish-t)/(finish-turn)
            return reach * idleEase(u)
        }

        func pressure(_ t:Float) -> Float {
            guard t > start, t < finish else { return 0 }
            let inward = t >= turn
            let length = inward ? finish-turn : turn-start
            let u = (t - (inward ? turn:start))/length
            let speed = 6*u*(1-u)*reach/length
            return min(1.3,speed * (inward ? 0.47:0.18))
        }
    }
    private let strokes:[Stroke]
    private let air:[SIMD3<Float>]
    private static let hz: Float = 120

    init(look:Int) {
        let track: [Stroke]
        switch look {
        case 0: track=[Stroke(0,0.77,1.37,1), Stroke(1.46,2.02,2.51,0.68), Stroke(2.58,3.07,3.49,0.53)]
        case 1: track=[Stroke(0,0.54,1.06,0.80), Stroke(1.20,1.78,2.63,0.23), Stroke(2.74,3.58,4.20,1)]
        case 2: track=[Stroke(0,0.80,1.44,0.83), Stroke(1.50,2.02,2.52,0.65), Stroke(2.62,3.35,3.85,1)]
        default: track=[Stroke(0,0.87,1.55,1), Stroke(1.65,2.48,3.12,0.68), Stroke(3.22,3.76,4.14,0.24)]
        }
        strokes=track
        // Integrate once at a fixed rate. A shorter fringe reacts first.
        // More distant strands follow, overshoot and settle under damping.
        let rate = SIMD3<Float>(22,17,14)
        let drag = SIMD3<Float>(0.52,0.49,0.47)
        let delay = SIMD3<Float>(0.033,0.078,0.13)
        let dt=1/Self.hz
        var x=SIMD3<Float>.zero, velocity=x
        var frames=[x]
        for tick in 1...Int(((track.last?.finish ?? 0)+1)*Self.hz) {
            let t=Float(tick)*dt
            var force=SIMD3<Float>.zero
            for stroke in track {
                for k in 0..<3 { force[k] += stroke.pressure(t-delay[k]) }
            }
            let spring=(force-x)*rate*rate
            velocity += (spring - 2*drag*rate*velocity)*dt
            x += velocity*dt
            frames.append(x)
        }
        air=frames
    }

    func sweep(_ t:Float) -> Float { strokes.reduce(0) { $0 + $1.angle(t) } }
    func breeze(_ t:Float) -> SIMD3<Float> {
        let index = max(0,t*Self.hz)
        let i = Int(index)
        guard i+1 < air.count else { return .zero }
        return air[i] + (air[i+1]-air[i])*(index-Float(i))
    }
}

// Root, tip and sweep of each painted lock, measured on the registered sheets.
// The force acts across each strand and is zero at the root. The forehead,
// eyes, ears and the woven brim are held outside the bending regions.
struct SummerHair {
    let fringe, side, back: UV

    init(_ look:Int, _ p:UV) {
        func tuft(_ root:UV, _ tip:UV, _ width:Float, _ travel:UV) -> UV {
            let axis = tip-root
            let delta = p-root
            let along = simd_dot(delta,axis)/simd_length_squared(axis)
            guard along > 0 else { return .zero }
            let across = delta-axis*min(1,along)
            let weight = idleEase(along)*exp(-1.32*simd_length_squared(across)/(width*width))
            // Favour bending across the lock, preserving its length.
            let axial = axis * (simd_dot(travel,axis)/simd_length_squared(axis))
            return (travel-0.54*axial)*weight
        }
        func edge(_ x:Float,_ a:Float,_ b:Float) -> Float { idleEase((x-a)/(b-a)) }
        let x=p.x, y=p.y
        switch look {
        case 0:
            let bang = tuft([245,115],[209,202],38,[9,-11]) + tuft([270,125],[300,201],36,[8,-6])
            fringe = bang*edge(y,210,177) + tuft([173,163],[146,244],52,[-12,-15])*edge(x,187,162)
            side = tuft([194,164],[178,259],35,[-7,-12])*edge(x,188,174)
                 + tuft([227,96],[148,112],52,[-8,-13])
            back = tuft([390,139],[430,223],58,[14,-15])
                 + tuft([378,169],[352,260],36,[6,-6])*edge(x,341,362)*edge(x,382,356)
                 + tuft([302,82],[237,65],42,[7,-10])
        case 1:
            let bang = tuft([210,111],[205,210],36,[9,-10]) + tuft([270,124],[304,211],38,[6,-9])
            fringe = bang*edge(y,216,184) + tuft([151,147],[109,219],52,[-12,-12])
            side = tuft([155,154],[132,262],39,[-8,-9])*edge(x,150,127)
                 + tuft([170,178],[179,262],31,[-6,-9])*edge(x,189,170)*edge(x,153,174)
            back = tuft([314,96],[366,111],55,[12,-13]) + tuft([342,145],[387,193],53,[14,-11])
                 + tuft([356,162],[349,256],36,[9,-7])*edge(x,337,356)
        case 2:
            // Wind enters from the right in the straw-hat portrait.
            let below = edge(y,161-0.29*x,187-0.29*x)
            let bang = tuft([217,113],[190,174],37,[-10,-8]) + tuft([251,113],[268,158],33,[-6,-5])
            fringe = below*(tuft([298,110],[328,178],42,[10,-10])*edge(x,293,311)
                      + bang*edge(y,174,150))
            side = below*tuft([157,142],[146,230],35,[-10,-6])*edge(x,154,132)
            back = below*(tuft([119,167],[97,245],40,[-10,-10])
                    + tuft([166,215],[157,272],35,[-9,-6])*edge(y,296,271))
        default:
            let bang = tuft([211,118],[216,187],33,[7,-9]) + tuft([258,109],[304,184],36,[7,-7])
            fringe = bang*edge(y,191,167) + tuft([170,148],[146,218],44,[-11,-12])*edge(x,185,157)
            side = tuft([181,141],[174,225],34,[-6,-8])*edge(x,184,166)
                 + tuft([225,77],[171,88],49,[-10,-12])
            back = tuft([363,138],[405,207],53,[12,-10])
                 + tuft([356,168],[341,242],37,[7,-6])*edge(x,331,349)*edge(x,371,348)
                 + tuft([353,233],[346,292],30,[8,-6])*edge(y,258,287)
        }
    }

    func displacement(_ wind:SIMD3<Float>) -> UV {
        fringe*wind.x + side*wind.y + back*wind.z
    }
}

// The gaze leads the turn. Only the second portrait takes a bite, and
// only the sleepy portrait lets the eyelids close for a sustained rest.
struct SummerPose {
    let fan, bite:CGFloat
    let kick, flower, tail, catLids, weight: Float
    let sway, nod, inhale, feet, toes, munch, lick, catBreath, lift: Float
    let wind:SIMD3<Float>
    let gaze, down, lids, chew, brow:Float
    let smile:Float

    init(look:Int, time t:Float, duration:Float, fanTrack:SummerFan) {
        func rise(_ a:Float,_ b:Float) -> Float { idleEase((t-a)/(b-a)) }
        func event(_ start:Float,_ up:Float,_ down:Float,_ end:Float) -> Float {
            rise(start,up)*(1-rise(down,end))
        }
        func pulse(_ start:Float,_ peak:Float,_ end:Float) -> Float {
            event(start,peak,peak,end)
        }
        let fade = rise(0,0.23)*(1-rise(duration-0.37,duration))
        weight = fade
        let sweep=fanTrack.sweep(t)
        let follow=fanTrack.sweep(t-0.065)
        let air=fanTrack.breeze(t)*(1-rise(duration-0.19,duration))
        // Limit displacement on a fast return so strands keep their curvature.
        wind = air * 0.82 / (1 + 0.22 * simd_abs(air))
        let reach:Float = [-0.64,-0.54,0.49,-0.46][look]
        fan=CGFloat(reach*sweep)
        lift=follow
        let breath = sin(2.42*t + Float(look)*0.6)
        let leaves = 0.050*sin(t*2.76) + 0.020*sin(t*4.78-0.34)
        flower=leaves*fade + (look==2 ? 0.051:-0.055)*air.z
        var yaw:Float=0, dip:Float=0, mouth:Float=0, chewAmount:Float=0
        var nibble:Float=0, taste:Float=0, paw:Float=0, nap:Float=0
        var eyelid:Float=0, grin:Float=0, stretch:Float=0, toe:Float=0, lazy:Float=0
        var catLook:Float=0
        switch look {
        case 0:
            let watch = event(0.54,0.85,2.66,3.12)
            let turn = event(0.69,1.38,2.44,3.43)
            let notice = pulse(1.78,2.09,2.52)
            gaze = 1.18*watch
            down = 1.12*watch-0.21*notice
            brow = notice
            yaw = 0.059*turn-0.012*notice
            dip = 5.8*turn - 3.9*notice
            stretch = 0.092*sin(4.10*t-0.23) + 0.027*turn
            toe = -0.068*sin(4.10*t-0.81)
            // Sensei pauses over the watermelon and looks back.
            catLook = event(0.94,1.09,2.26,2.44)
            nibble = pulse(0.08,0.54,0.94) + 0.76*pulse(2.27,2.59,2.98)
                    + pulse(2.99,3.39,3.76)
        case 1:
            let lookDown=event(0.54,0.86,2.36,2.92)
            mouth=event(0.87,1.61,1.94,2.67)
            let lean=event(1.07,1.69,1.96,2.63)
            let biteDown=pulse(1.62,1.88,2.23)
            chewAmount=pulse(2.25,2.46,2.69) + 0.68*pulse(2.71,2.91,3.19)
            gaze = 0.80*lookDown - 0.59*mouth
            down = 1.08*lookDown
            brow = -0.37*biteDown
            eyelid = 0.075*biteDown
            yaw = 0.029*lean - 0.020*pulse(2.38,2.84,3.61)
            dip = 6.3*lean + 3.6*biteDown + 1.3*chewAmount
            catLook=event(1.52,1.67,2.60,2.81)
            paw=event(0.15,0.87,1.43,2.12)+0.65*pulse(2.60,3.37,4.17)
            nibble=0.84*pulse(0.37,0.75,1.23)+pulse(1.42,1.82,2.26)+0.66*pulse(2.36,2.65,3.06)
        case 2:
            let watch=event(0.42,0.76,2.81,3.35)
            let tilt=event(0.63,1.37,2.56,3.79)
            let curious=pulse(1.72,2.00,2.56)
            gaze=1.05*watch
            down=1.15*watch
            brow=0.72*curious
            yaw=0.071*tilt-0.020*curious
            dip=5.1*tilt-2.1*curious
            grin=event(0.32,1.15,2.66,3.82)
            taste=pulse(0.30,0.59,0.88)+pulse(0.91,1.16,1.40)
                  + pulse(2.16,2.46,2.81)+0.84*pulse(2.87,3.16,3.44)
            nibble=event(0.17,0.61,1.26,1.66) + event(2.06,2.41,3.16,3.83)
            paw=pulse(0.64,1.47,2.55) + 0.53*pulse(2.59,3.05,3.94)
        default:
            nap=event(0.57,1.73,3.17,4.28)
            gaze=0.44*event(0.11,0.55,0.97,1.30)
            down=0.80*event(0.15,0.82,1.39,1.75)
            brow = -0.54*nap
            eyelid=event(0.78,1.39,3.37,4.12)
            grin=nap
            yaw = -0.052*nap
            dip = 8.6*nap + 2.5*pulse(2.32,2.92,3.60)
            lazy = 0.97*pulse(0,0.93,1.93)+0.55*pulse(1.97,2.83,3.95)
            toe = 0.044*sin(3.55*t-0.60)*(1-0.55*nap)
        }
        lids=eyelid
        smile=grin + 0.46*chewAmount
        bite=CGFloat(mouth)
        chew=chewAmount
        catLids=catLook
        sway = yaw + 0.009*fade*breath - 0.005*air.y
        nod = dip - 1.25*air.x
        inhale = fade * (2.3*breath + 0.49*sin(t*5.03) + 0.92*nap)
        feet=stretch*fade
        toes=toe*fade
        kick=lazy
        tail=paw
        munch=nibble
        lick=taste
        catBreath = fade * (1+sin((look==3 ? 2.85:3.65)*t-0.76))*0.5
    }
}


// Influences in the four native Looks image coordinate systems. The same
// mesh used for breathing and hit testing carries the whole performance.
struct SummerVertex {
    private let hair:SummerHair
    private let head, torso, unit:Float
    private let tilt, cheek, eyelid, brow, forearm, left, right, flower, tail, lick, meal, chest:UV
    private let size:UV

    init(_ look:Int, at uv:UV, size:UV) {
        self.size=size
        let p=uv*size
        let x=p.x, y=p.y
        func ramp(_ a:Float,_ b:Float,_ t:Float)->Float { idleEase((t-a)/(b-a)) }
        func area(_ a:Float,_ b:Float,_ w:Float,_ h:Float)->Float {
            let d=(p-UV(a,b))/UV(w,h)
            return idleEase((1-simd_length_squared(d))*1.3)
        }
        func turn(_ a:Float,_ b:Float)->UV { UV(b-y,x-a) }
        // Map only the hair guides into the portrait, never rescale its art.
        let origin:[UV]=[[60,53],[78,67],[10,6],[98,49]]
        let scale:Float=[0.640,0.674,0.75,0.856][look]
        unit=1/scale
        hair=SummerHair(look,origin[look]+p*scale)
        let collar:[UV]=[[326,433],[252,376],[267,366],[194,292]]
        let neck=collar[look]
        head=ramp(neck.y+58,neck.y-20,y)
        tilt=turn(neck.x,neck.y)*head
        torso=max(head,ramp(0.71,0.50,uv.y)*ramp(0.10,0.28,uv.x)*ramp(0.8,0.62,uv.x))
        let arches:[UV]=[[243,212],[229,207],[217,203],[143,145]]
        let a=arches[look]
        brow = UV(0,-3*unit*area(a.x,a.y,34*unit,16*unit))
        cheek = look==1 ? UV(2.7,2.0)*area(350,322,41,41) + UV(0,2)*area(288,360,68,42) : .zero
        let paws:[UV]=[[526,650],[518,596],[476,799],[253,596]]
        let q=paws[look]
        let face=area(q.x,q.y,92*unit,88*unit)
        let wrist:[UV]=[[113,551],[213,600],[438,468],[31,391]]
        let w=wrist[look]
        forearm=UV(3,-9)*unit*area(w.x,w.y,70*unit,65*unit)
        if look<2 {
            let fruit = area(q.x-14,q.y+65,77*unit,48*unit)
            meal=(turn(q.x,q.y+53)*0.032+UV(0,6*unit))*face - UV(1,9*unit)*fruit
            eyelid=UV(0,-4*unit)*face + UV(1.5,0)*area(q.x-47,q.y-22,34,15)
            chest=UV((x-q.x)*0.012,-3*unit)*face
            lick = .zero
        } else if look==2 {
            lick=UV(-3.7,6.4)*area(449,823,21,23)
            meal=UV(-1.8,-5.2)*area(476,774,107,92)
            chest=UV(0,-5.8)*area(562,724,120,106)
            eyelid = .zero
        } else {
            meal = .zero
            lick = .zero
            eyelid = .zero
            chest=UV((x-318)*0.016,-7.2)*area(341,591,177,104)+UV(1,-1.6)*face
        }
        switch look {
        case 0:
            left=turn(146,781)*(ramp(734,827,y)*ramp(203,157,x))
            right=turn(276,797)*(ramp(770,853,y)*ramp(152,193,x)*ramp(386,331,x))
            flower = .zero
            tail = .zero
        case 1:
            left = .zero
            right = .zero
            flower=turn(139,719)*area(64,705,111,97)
            tail=UV(5,-18)*area(612,721,44,57)
        case 2:
            left = .zero
            right = .zero
            flower=turn(547,676)*area(552,559,111,152)
            tail=UV(6,-19)*area(623,700,54,49)
        default:
            // A gentle arc keeps the two overlapping flip-flops in depth order.
            left=turn(85,547)*(0.102*ramp(511,622,y)*ramp(169,129,x))
            right=turn(144,572)*(0.42*ramp(561,635,y)*ramp(174,122,x))
            flower = .zero
            tail = .zero
        }
    }

    func offset(_ v:SummerPose) -> UV {
        var d=tilt*v.sway + UV(0,(head*v.nod+torso*v.inhale)*unit)
        d += hair.displacement(v.wind)*unit
        d += brow*v.brow + cheek*v.chew
        d += forearm*v.lift + left*(v.feet+v.kick) + right*v.toes
        d += meal*v.munch + eyelid*v.catLids + chest*v.catBreath
        d += flower*v.flower + tail*v.tail + lick*v.lick
        return d/size
    }
}
