import AppKit
import Accelerate

// Time and distance use the same continuous sequence. A repeated drawing
// never rewinds the path. Monotone Hermite slopes ease into a stationary foot.
private struct StrollCurve {
    let keys: [(Double,Double)]
    let slopes: [Double]

    init(_ keys: [(Double,Double)], stopAtEnds: Bool = false) {
        self.keys = keys
        let rates = zip(keys,keys.dropFirst()).map { a,b in (b.1-a.1)/(b.0-a.0) }
        let inner = zip(rates,rates.dropFirst()).map { a,b in
            a*b <= 0 ? 0 : 2*a*b/(a+b)
        }
        slopes = [stopAtEnds ? 0 : rates.first!] + inner + [stopAtEnds ? 0 : rates.last!]
    }

    func value(_ x: Double) -> Double {
        guard x > keys[0].0 else { return keys[0].1 }
        guard let i = keys.firstIndex(where: { $0.0 > x }) else { return keys.last!.1 }
        let a = keys[i-1], b = keys[i]
        let dt = b.0-a.0, t = (x-a.0)/dt, u = 1-t
        return a.1 + (b.1-a.1)*t*t*(3-2*t) + dt*t*u*(u*slopes[i-1]-t*slopes[i])
    }
}


/// One acceleration and one stop per walk. Only the camera compensation
/// while the cat jumps depends on the source drawing number.
struct StrollRoute {
    private static let pan = StrollCurve([
        (83,458),(150,458),(154,462),(159,480),(164,506),(170,531),
        (189,531),(250,90),(294,90),(299,75),(303,56),(308,34),
        (313,13),(318,5),(328,0)
    ],stopAtEnds:true)

    // Integral of smoothstep velocity, with a constant-speed middle.
    private static func progress(_ time: Double, duration: Double, start: Double, stop: Double) -> Double {
        let t = min(duration,max(0,time))
        let distance = duration - (start+stop)*0.5
        func ramp(_ x: Double) -> Double { x*x*x*(1-0.5*x) }
        if t < start { return start*ramp(t/start)/distance }
        if t > duration-stop { return 1-stop*ramp((duration-t)/stop)/distance }
        return (t-start*0.5)/distance
    }

    let origin: CGFloat
    let mirrored: Bool
    private let unit: CGFloat

    init(origin: CGFloat, width: CGFloat, range: ClosedRange<CGFloat>) {
        self.origin = min(range.upperBound,max(range.lowerBound,origin))
        let left = self.origin-range.lowerBound, right = range.upperBound-self.origin
        let scale = width/450
        mirrored = left < 531*scale && right > left
        unit = min(scale,(mirrored ? right : left)/531)
    }

    var extent: CGFloat { 531*unit }

    static func distance(at age: TimeInterval) -> CGFloat {
        let distance: Double
        let elapsed = age-8.98
        let walk = { (time:Double) in 458*Self.progress(time,duration:3.25,start:0.30,stop:0.40) }
        if age <= 3.25 {
            distance = walk(age)
        } else if (0...3.28).contains(elapsed) {
            distance = 531 - 441*Self.progress(elapsed,duration:3.28,start:0.40,stop:0.41)
        } else {
            distance = Self.pan.value(StrollClock.position(at:age))
        }
        return distance
    }

    func x(at age: TimeInterval) -> CGFloat {
        origin + (mirrored ? 1 : -1)*Self.distance(at:age)*unit
    }
}

/// Keep the joined walk close to the cadence of video22. The pauses are in the exchange and
/// reading poses. The cat loses upward speed at the crown and drops faster
/// on the way back down. The final hold and portrait return are independent.
struct StrollClock {
    // Original 0.47 drawing positions, paired with Reference047.lzfse.
    private static let originalBeats = StrollCurve([
        (0,0),(0.43,8),(1.025,24),(1.62,40),(2.215,56),(2.85,74),
        (3.19,82),(3.355,84),(3.5,87),(4.10,99),(4.57,105),(5.26,119),
        (6.38,133),(6.96,144),(7.10,147),(7.17,149),(7.61,164),
        (7.90,171),(8.90,185),(9.46,195),(10.02,207),(10.58,219),(11.14,231),
        (11.70,243),(12.14,251),(12.19,252),(12.235,252.5),(12.31,253),
        (12.36,254),(12.88,261),(13.66,273),(15.24,292),
        (15.60,299),(15.76,303),(16.07,313),(16.46,320),(17.10,329)
    ])
    private static let beats = StrollCurve([
        (0,0),(0.43,8),(1.025,24),(1.62,40),(2.215,56),(2.85,74),
        (3.13,83),(3.235,86),(3.445,87),(3.59,89),(4.10,101),(4.57,107),(5.26,121),
        (6.38,135),(6.96,146),(7.10,149),(7.17,151),(7.61,166),
        (7.90,173),(8.47,181),(8.88,187),(9.20,191),(9.46,195),
        (10.02,207),(10.58,219),(11.14,231),(11.70,243),(11.94,247.5),
        (12.10,251),(12.26,253),(12.7,259),(12.98,263),(13.66,273),(15.24,292),
        (15.60,299),(15.76,303),(16.07,313),(16.46,320),(17.10,329)
    ])
    static let motionDuration = beats.keys.last!.0
    static let entrance: TimeInterval = 0.60
    static let finalHold: TimeInterval = 2.5
    static let returnStart = motionDuration + finalHold
    static let returnDuration: TimeInterval = 1.6
    static let duration = returnStart + returnDuration
    static let rest: TimeInterval = 5
    private(set) var start: TimeInterval?
    private(set) var restUntil = -Double.infinity

    static func position(at age: TimeInterval, originalWalk: Bool = false) -> Double {
        return min(Double(StrollPose.last), (originalWalk ? originalBeats : beats).value(age))
    }

    mutating func play(at now: TimeInterval) {
        start = now
        restUntil = -.infinity
    }

    mutating func cancel() {
        start = nil
        restUntil = -.infinity
    }

    mutating func advance(at now: TimeInterval, reduced: Bool, length: TimeInterval = StrollClock.duration) -> TimeInterval? {
        if reduced { cancel(); return nil }
        guard let start else { return nil }
        let age = max(0, now - start)
        if age < length { return age }
        self.start = nil
        restUntil = now + Self.rest
        return nil
    }
}

@MainActor final class SpringStroll {
    private let renderer: StrollRenderer
    private let restScene:RestScene?
    private lazy var restCanvas=StrollRenderer.surface()
    private(set) var playingRest=false
    private var motionEnd:TimeInterval {playingRest ? RestScene.duration:StrollClock.motionDuration}
    private var returnStart:TimeInterval {motionEnd+StrollClock.finalHold}
    var decodeWaits: Int { renderer.decodeWaits }
    private(set) var age: TimeInterval = 0
    var extent: CGFloat { route?.extent ?? 0 }
    private var clock = StrollClock()
    private var frame: NSImage?
    private var route: StrollRoute?
    private(set) var position: Double = 0
    var mirrored: Bool { route?.mirrored == true }
    private(set) var halfStep = false
    private(set) var index = -1
    private(set) var opacity: CGFloat = 0
    private(set) var portraitOpacity: CGFloat = 1
    private(set) var returnProgress: CGFloat = 0
    private var transition: CGFloat = 0
    private var lastPreparation = -Double.infinity
    var active: Bool { clock.start != nil }
    func resting(at now: TimeInterval) -> Bool { now < clock.restUntil }
    init?(bundle: Bundle = .main, originalWalk: Bool = false) {
        guard let first = bundle.url(forResource: "000", withExtension: "png", subdirectory: "Stroll") else { return nil }
        guard let renderer = StrollRenderer(folder:first.deletingLastPathComponent(), originalWalk: originalWalk) else { return nil }
        self.renderer = renderer
        self.restScene = RestScene(folder:first.deletingLastPathComponent())
    }

    func play(at now: TimeInterval, rest:Bool=false) {
        playingRest = rest && restScene != nil
        route = nil
        clock.play(at: now)
    }

    func windowX(origin: CGFloat, width: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        guard active else { return origin }
        if route == nil { route = StrollRoute(origin:origin,width:width,range:range) }
        if playingRest,let route {
            let displacement=RestScene.displacement(min(age,motionEnd))
            let progress=1-restEase(0.12,0.89,returnProgress)
            let x=origin+(route.mirrored ? 1 : -1)*(route.extent/531)*displacement*progress
            return min(range.upperBound,max(range.lowerBound,x))
        }
        let x = route?.x(at:age) ?? origin
        return min(range.upperBound,max(range.lowerBound,x))
    }

    func cancel() {
        clock.cancel()
        clear()
    }

    private func clear() {
        playingRest = false
        route = nil
        renderer.reset()
        age = 0
        position = 0
        frame = nil
        index = -1
        halfStep = false
        opacity = 0
        portraitOpacity = 1
        returnProgress = 0
        transition = 0
        lastPreparation = -.infinity
    }

    func advance(at now: TimeInterval, reduced: Bool) {
        guard let age = clock.advance(at: now, reduced: reduced,
                                      length:returnStart+StrollClock.returnDuration) else {
            if frame != nil { clear() }
            return
        }
        func ease(_ value: Double) -> Double {
            let t = min(1, max(0, value))
            return t*t*(3-2*t)
        }
        // The seated and standing faces are at different heights. Stagger
        // their fades so they never compete at full contrast.
        returnProgress = max(0, (age-returnStart)/StrollClock.returnDuration)
        transition = max(1-age/StrollClock.entrance, returnProgress)
        opacity = 1-ease(transition/0.75)
        portraitOpacity = ease((transition-0.25)/0.75)
        let previousAge=self.age
        self.age = age
        if playingRest,let restScene,let c=restCanvas {
            if age>=motionEnd && previousAge>=motionEnd && frame != nil {return}
            position=min(age,motionEnd)
            index=Int(position*60)
            halfStep=false
            frame=restScene.desktop(in:c,at:position)
            return
        }
        position = StrollClock.position(at: age, originalWalk: renderer.originalWalk)
        let pose = StrollPose(position, poses: renderer.poses)
        guard let image = renderer.image(at:position) else {
            cancel()
            return
        }
        frame = image
        index = pose.index
        halfStep = pose.halfStep
    }

    private lazy var fadeSource = StrollRenderer.surface()
    private lazy var fadeResult = StrollRenderer.surface()

    // Resume the portrait at idle cadence just before the nap ends. Keep
    // its eyes and layered artwork live until the fade takes over drawing it.
    var returning: Bool { age >= returnStart-0.16 }

    func prepareReturn(in bounds: CGRect, portrait: () -> Void) {
        guard returning, portraitOpacity == 0, age-lastPreparation >= 0.030,
              let c = fadeSource else { return }
        lastPreparation = age
        c.clear(CGRect(x:0,y:0,width:450,height:580))
        c.saveGState()
        c.translateBy(x:0,y:580)
        c.scaleBy(x:450/bounds.width,y:-580/bounds.height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:c,flipped:true)
        portrait()
        NSGraphicsContext.restoreGraphicsState()
        c.restoreGState()
    }

    func draw(in bounds: CGRect, portrait: () -> Void = {}) {
        func composite() {
            if portraitOpacity > 0, let c = NSGraphicsContext.current?.cgContext {
                c.saveGState()
                c.setAlpha(portraitOpacity)
                c.beginTransparencyLayer(auxiliaryInfo:nil)
                portrait()
                c.endTransparencyLayer()
                c.restoreGState()
            }
            if opacity > 0, let c = NSGraphicsContext.current?.cgContext {
                c.saveGState()
                if mirrored {
                    c.translateBy(x:2*bounds.midX,y:0)
                    c.scaleBy(x:-1,y:1)
                }
                frame?.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: opacity,
                            respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
                if mirrored { drawBookTitle(in:c, bounds:bounds) }
                c.restoreGState()
            }
        }

        // Soften the silhouettes only while they cross. The seasonal scenery
        // remains sharp and moving on the desktop behind both poses.
        let radius = Int((11 * pow(sin(.pi * transition), 2)).rounded())
        guard radius > 0 else { composite(); return }
        let w = 450, h = 580
        guard let source = fadeSource, let softened = fadeResult else { composite(); return }
        source.clear(CGRect(x:0,y:0,width:w,height:h))
        source.saveGState()
        defer {source.restoreGState()}
        source.translateBy(x:0,y:CGFloat(h))
        source.scaleBy(x:CGFloat(w)/bounds.width,y:-CGFloat(h)/bounds.height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:source, flipped:true)
        composite()
        NSGraphicsContext.restoreGraphicsState()
        // vImage borrows the backing memory from the bitmap contexts.
        defer { withExtendedLifetime(source) {} }
        var src = vImage_Buffer(data:source.data, height:vImagePixelCount(h), width:vImagePixelCount(w), rowBytes:source.bytesPerRow)
        var dst = vImage_Buffer(data:softened.data, height:src.height, width:src.width, rowBytes:softened.bytesPerRow)
        let size = UInt32(2*radius+1)
        guard vImageTentConvolve_ARGB8888(&src,&dst,nil,0,0,size,size,nil,vImage_Flags(kvImageEdgeExtend)) == kvImageNoError,
              let result = softened.makeImage() else { composite(); return }
        NSImage(cgImage:result,size:.zero).draw(in:bounds,from:.zero,operation:.sourceOver,
                                             fraction:1,respectFlipped:true,hints:nil)
    }

    // The path reverses on the left edge of the screen. Reflect just the
    // ink on the moving book label a second time so it is still readable.
    private static let titleX = StrollCurve([
        (178,245),(181,251),(185,256),(189,259),(203,258),(206,255),
        (210,239),(214,221),(218,204),(222,188),(225,179),(227,171)
    ])
    private static let titleY = StrollCurve([
        (178,438),(185,442),(189,446),(204,447),(218,452),(223,456),(227,477)
    ])
    private func drawBookTitle(in c: CGContext, bounds: CGRect) {
        guard position>=267, (178...227).contains(index), let frame else { return }
        let x = Self.titleX.value(position-89), y = Self.titleY.value(position-89)
        let width: CGFloat = index < 184 ? 10 : (index > 220 ? 12 : 15)
        let height: CGFloat = index > 220 ? 26 : 34
        c.translateBy(x:bounds.minX,y:bounds.minY)
        c.scaleBy(x:bounds.width/450,y:bounds.height/580)
        c.clip(to:CGRect(x:x-width/2,y:y-height/2,width:width,height:height))
        c.translateBy(x:2*x,y:0)
        c.scaleBy(x:-1,y:1)
        frame.draw(in:CGRect(x:0,y:0,width:450,height:580),from:.zero,
                   operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
    }

    func target(at point: CGPoint, in bounds: CGRect) -> PetMotion.Target? {
        guard let frame, opacity > portraitOpacity else { return nil }
        let point = mirrored ? CGPoint(x:2*bounds.midX-point.x,y:point.y) : point
        let probe = CGRect(origin: point, size: CGSize(width: 1, height: 1))
        guard frame.hitTest(probe, withDestinationRect: bounds, context: nil, hints: nil, flipped: true)
        else { return .background }
        // The cat moves from the right of the pair to the top, then back.
        // Boundaries are in the baked 450 x 580 artwork, after stabilization.
        let x = (point.x-bounds.minX)*450/bounds.width
        let y = (point.y-bounds.minY)*580/bounds.height
        if playingRest {
            return RestScene.cat(at:position,x:x) ? .cat:.natsume
        }
        let cat: Bool
        if position < 87 { return x>211 ? .cat : .natsume }
        if (195..<251).contains(position) { return y<222 || (x>273 && y<253) ? .cat : .natsume }
        switch index {
        case ..<100: cat = x > 211
        case 100..<109: cat = x > 200 || (x > 164 && y < 195)
        case 109..<115: cat = y < 187 || (x > 219 && y < 280)
        case 115..<209: cat = y < 209 || (x > 273 && y < 253)
        case 209..<215: cat = y < 217 || (x > 262 && y < 322)
        case 215..<225: cat = x > 258
        default: cat = x > 221
        }
        return cat ? .cat : .natsume
    }
}
