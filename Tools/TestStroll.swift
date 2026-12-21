// After ./build.sh run:
// swiftc -D SPRING_TRIAL -import-objc-header Sources/Raster/PetWarp.h Sources/*.swift Tools/TestStroll.swift /tmp/natsume-swift-cache/{PetWarp,SpringMotion}.o -o /tmp/test-stroll
// /tmp/test-stroll 夏目桌宠.app
import AppKit

@main enum TestStroll {
    @MainActor static func main() {
        precondition(abs(StrollClock.duration-21.2)<0.001)
        for rate in [24,30,48,60,120] {
            var previous = 0.0
            for tick in 0...Int(ceil(Double(rate)*StrollClock.motionDuration)) {
                let value = StrollClock.position(at:Double(tick)/Double(rate))
                precondition(value >= previous && value-previous <= 40/Double(rate))
                previous = value
            }
            precondition(previous == Double(StrollPose.last))
        }
        let outward = [0.43,1.025,1.62,2.215,2.85]
        let homeward = [9.46,10.02,10.58,11.14,11.70]
        for (t,f) in zip(outward+homeward,StrollPose.outwardContacts.map(Double.init)+StrollPose.homewardContacts) {
            precondition(abs(StrollClock.position(at:t)-f)<1e-7)
        }
        precondition(StrollPose.outwardContacts.map { StrollPose(Double($0)).index } == [158,174,190,206,224])
        precondition(StrollPose.homewardContacts.map { StrollPose(Double($0)).index } == [144,160,176,192,208])
        for width in [135.0,180,225] {
            for range: ClosedRange<CGFloat> in [-1450.0 ... -500.0, 0.0...1200.0, 0.0...125.0] {
                for origin in [range.lowerBound,range.upperBound,(range.lowerBound+range.upperBound)/2] {
                    let route = StrollRoute(origin:origin,width:width,range:range)
                    var previousX = origin
                    let direction:CGFloat = route.mirrored ? 1 : -1
                    for tick in 0...1100 {
                        let age = Double(tick)/60
                        
                        let x = route.x(at:age)
                        let delta = (x-previousX)*direction
                        precondition(range.contains(x) && abs(delta)<3.0)
                        precondition(age < 8.98 ? delta >= -1e-6 : delta <= 1e-6)
                        previousX = x
                    }
                    precondition(previousX == origin)
                    for segment in [0.4...2.8,9.4...11.8] {
                        let start = segment.lowerBound
                        let stride = route.x(at:start+1/60.0) - route.x(at:start)
                        precondition(abs(stride) > 0.2)
                        for tick in 1...Int((segment.upperBound-start)*60) {
                            let t = start + Double(tick)/60
                            precondition(abs(route.x(at:t)-route.x(at:t-1/60.0)-stride)<1e-6)
                        }
                    }
                    for contacts in [outward,homeward] {
                        let steps = contacts.map {route.x(at:$0)}
                        for (a,b) in zip(steps,steps.dropFirst()) {precondition(abs(b-a)>8)}
                    }
                }
            }
        }
        // Only the seasonal scheduler may start a walk.
        var clock = StrollClock()
        precondition(clock.advance(at: 300, reduced: false) == nil)
        clock.play(at: 301)
        precondition(clock.advance(at: 311, reduced: false) == 10)
        precondition(clock.advance(at: 322.1, reduced: false) != nil)
        precondition(clock.advance(at: 322.21, reduced: false) == nil)
        precondition(abs(clock.restUntil-327.21) < 0.00001)
        precondition(clock.advance(at: 800, reduced: false) == nil)
        clock.play(at: 801)
        precondition(clock.advance(at: 802, reduced: true) == nil && clock.start == nil)
        let pet = PetMotion()
        let now = ProcessInfo.processInfo.systemUptime
        pet.noteInteraction(at:now)
        for (dt,ready) in [(1.0,false),(15,true),(67,true),(68,false),(82,false),(94,false),(110,true),(600,true)] {
            precondition(pet.readyForAction(at:now+dt, duration:StrollClock.duration) == ready)
        }
        let bundle = Bundle(url:URL(fileURLWithPath:CommandLine.arguments[1]))!
        // A uniform path can hide a violently jumping sprite. Measure
        // actual rendered alpha on the screen, including sleeves and bag.
        let view = StrollRenderer(folder:bundle.resourceURL!.appendingPathComponent("Stroll"))!
        let track = StrollRoute(origin:800,width:450,range:0...1200)
        let surface = StrollRenderer.surface()!
        // Sample drawn artwork in source coordinates, independent of window placement.
        func rendered(_ age: Double) -> UnsafeMutablePointer<UInt32> {
            let image = view.image(at:StrollClock.position(at:age))!
            let box = CGRect(x:0,y:0,width:450,height:580)
            surface.clear(box)
            surface.draw(image.cgImage(forProposedRect:nil,context:nil,hints:nil)!,in:box)
            return surface.data!.assumingMemoryBound(to:UInt32.self)
        }
        // The pin stays on one temple as the eyes turn. Reject an extra
        // flower, a missing flower or a sudden move to the opposite side.
        var previousPin:Double?
        for tick in 179...282 {
            let p=rendered(Double(tick)/120)
            var total=0, count=0
            for y in 205...268 { for x in 22...160 {
                let pix=p[y*450+x]
                let red=Int(pix>>16 & 255),green=Int(pix>>8 & 255),blue=Int(pix&255)
                if pix>>24>200 && red>185 && red-green>26 && blue-green > -17 {
                    precondition(x<104,"A second hairpin appeared at tick \(tick)")
                    total+=x;count+=1
                }
            }}
            precondition(count>=4, "Lost the pin at tick \(tick)")
            let x=Double(total)/Double(count)
            if let previousPin {precondition(abs(x-previousPin)<6,"Hairpin jump at tick \(tick)")}
            previousPin=x
        }
        // A second exposure leaves a large translucent fringe behind the head and bag.
        var fringe = 0
        for tick in 195...413 {
            let p = rendered(Double(tick)/120)
            var count = 0
            for y in 0..<580 {
                for x in 0..<201 {
                    let alpha = p[y*450+x]>>24
                    if alpha>32 && alpha<224 {count += 1}
                }
            }
            fringe = max(fringe,count)
        }
        precondition(fringe < 3000,"Double exposure during turn: \(fringe)")
        print("Peak translucent pixels during turn",fringe)
        for home in [false,true] {
            var previous = [Double]()
            var slowest = 10.0
            for tick in (home ? 575...702 : 35...171) {
                autoreleasepool {
                    let t = Double(tick)/60
                    let image = view.image(at:StrollClock.position(at:t))!
                    let box = CGRect(x:0,y:0,width:450,height:580)
                    surface.clear(box)
                    surface.draw(image.cgImage(forProposedRect:nil,context:nil,hints:nil)!,in:box)
                    let p = surface.data!.assumingMemoryBound(to:UInt32.self)
                    func center(_ x:Range<Int>,_ y:Range<Int>)->Double {
                        var sum = 0, mass = 0
                        for j in y {
                            for i in x {
                                let alpha = Int(p[j*450+i]>>24)
                                sum += i*alpha
                                mass += alpha
                            }
                        }
                        return track.x(at:t)+Double(sum)/Double(mass)
                    }
                    let actor = home ? 95..<350 : 0..<200
                    let current = [center(actor,home ? 215..<307 : 88..<321),
                                   center(actor,344..<451),
                                   home ? center(actor,1..<182) : center(201..<450,390..<513)]
                    for (a,b) in zip(previous,current) {
                        let forward = (b-a)*(home ? 1 : -1)
                        slowest = min(slowest,forward)
                        precondition((0.8...3.8).contains(forward),"Motion discontinuity at tick \(tick), \(forward) px")
                    }
                    previous = current
                }
            }
            print("Minimum forward movement",home ? "home":"out",slowest)
            // Measure the rendered supporting sole during single support.
            // The old procedural walk is not a proxy for the new footage.
            for strike in (home ? homeward : outward) {
                var feet=[CGFloat]()
                for dt in [0.20,0.23,0.26,0.29] {
                    let t = strike + dt
                    let image=view.image(at:StrollClock.position(at:t))!
                    let box=CGRect(x:0,y:0,width:450,height:580)
                    surface.clear(box)
                    surface.draw(image.cgImage(forProposedRect:nil,context:nil,hints:nil)!,in:box)
                    let p=surface.data!.assumingMemoryBound(to:UInt32.self)
                    let range = home ? 95..<350 : 0..<200
                    var last=0, mass=0, sum=0
                    for y in (500...579).reversed() {
                        if last>0 && last-y>4 {break}
                        for x in range where p[y*450+x]>>24>128 {
                            if last==0 {last=y}
                            sum+=x
                            mass+=1
                        }
                    }
                    precondition((561...573).contains(last) && mass>10)
                    feet.append(track.x(at:t)+CGFloat(sum)/CGFloat(mass))
                }
                let drift=feet.max()!-feet.min()!
                precondition(drift<6,"Support drift at \(strike) was \(drift)")
            }
        }
        let clip = SpringStroll(bundle: bundle)!
        let context = CGContext(data:nil,width:450,height:580,bitsPerComponent:8,bytesPerRow:450*4,
            space: CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x:0,y:580)
        context.scaleBy(x:1,y:-1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:context,flipped:true)
        let bounds = CGRect(x:0,y:0,width:450,height:580)
        clip.play(at:1)
        var seen = Set<Int>()
        var halfFrames = Set<Int>()
        var files = Set<String>()
        var lastWalkPixels: [UInt32]?
        var consecutiveChanges = 0
        for tick in 0...Int(60*StrollClock.motionDuration) {
            autoreleasepool {
                let age = Double(tick)/60
                let timestamp = 1 + age
                clip.advance(at:timestamp,reduced:false)
                let i = clip.index
                let pose = StrollPose(StrollClock.position(at:timestamp-1))
                precondition(clip.active && i == pose.index,
                             "Mismatch at tick \(tick), frame \(i), active \(clip.active)")
                if clip.halfStep { halfFrames.insert(i) }
                else if pose.track == .original { seen.insert(i) }
                let newDrawing = files.insert(pose.file).inserted
                if age < StrollClock.entrance {return}
                let walking = age <= 2.85 || (9.46...11.70).contains(age)
                if !walking { lastWalkPixels = nil }
                guard walking || newDrawing else { return }
                context.clear(bounds)
                clip.draw(in:bounds)
                if walking {
                    // Draw in place to ensure that movement of the window
                    // cannot hide a repeated leg or body pose.
                    let rgba = context.data!.assumingMemoryBound(to:UInt32.self)
                    let sample = stride(from:450*200,to:450*570,by:31).map { rgba[$0] }
                    if let lastWalkPixels {
                        precondition(sample != lastWalkPixels, "Frozen drawing at tick \(tick)")
                        consecutiveChanges += 1
                    }
                    lastWalkPixels = sample
                }
                let pixels = context.data!.assumingMemoryBound(to:UInt8.self)
                var visible = 0
                for j in stride(from:3,to:450*580*4,by:40) where pixels[j] > 0 { visible += 1 }
                precondition((1000...18000).contains(visible), "Bad coverage on frame \(i)")
                if [60,120,180,200,222,237].contains(i) {
                    let together = pose.track == .walking || (pose.track == .original && (i < 100 || i > 220))
                    let cat = together ? CGPoint(x:305,y:470) : CGPoint(x:221,y:155)
                    let boy = together ? CGPoint(x:106,y:347) : CGPoint(x:201,y:287)
                    for scale in [0.75,1.0,1.25] {
                        let transform = CGAffineTransform(scaleX:scale*0.4,y:scale*0.4)
                        @MainActor func probe(_ p:CGPoint, _ target:PetMotion.Target) {
                            let result = clip.target(at:p.applying(transform),in:bounds.applying(transform))
                            precondition(result == target,"Frame \(i), point \(p), expected \(target), got \(String(describing: result))")
                        }
                        probe(.zero,.background)
                        probe(cat,.cat)
                        probe(boy,.natsume)
                    }
                }
            }
        }
        precondition(seen.isSuperset(of:32...141) && seen.isSuperset(of:162...239))
        precondition(halfFrames == Set(162...174))
        precondition(files == Set(StrollFilm.poses.map(\.file)))
        precondition(files.contains("Gait/236.png") && files.contains("Walk22/carry-214.png"))
        precondition(files.filter { $0.hasPrefix("Steps/") }.count == 13)
        precondition(consecutiveChanges >= 265)
        var prepared = 0
        let held = 1 + StrollClock.motionDuration
        for tick in 0...150 {
            clip.advance(at:held+Double(tick)/60,reduced:false)
            clip.prepareReturn(in:bounds) { prepared += 1 }
            precondition(clip.active && clip.index == 239 && clip.opacity == 1 && clip.portraitOpacity == 0)
        }
        precondition((4...6).contains(prepared))
        for tick in 1..<96 {
            let old = clip.opacity, returning = clip.portraitOpacity
            clip.advance(at:held+2.5+Double(tick)/60,reduced:false)
            clip.prepareReturn(in:bounds) {
                precondition(clip.portraitOpacity == 0)
                prepared += 1
            }
            precondition(clip.index == 239 && (0...0.022).contains(old-clip.opacity))
            precondition((0...0.022).contains(clip.portraitOpacity-returning))
            precondition(clip.opacity + clip.portraitOpacity > 0.5)
            precondition(min(clip.opacity,clip.portraitOpacity) < 0.27)
            autoreleasepool {
                context.clear(bounds)
                clip.draw(in:bounds) {
                    context.setFillColor(gray:0.5,alpha:1)
                    context.fill(CGRect(x:100,y:200,width:210,height:320))
                }
                let pixels = context.data!.assumingMemoryBound(to:UInt8.self)
                precondition(pixels[(450*340+150)*4+3] > 50)
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        clip.advance(at:22.21,reduced:false)
        precondition(!clip.active && clip.index == -1 && clip.portraitOpacity == 1)
        precondition(clip.resting(at:27.2) && !clip.resting(at:27.3))
        clip.play(at:24)
        clip.advance(at:43,reduced:false)
        precondition(clip.index == 239 && clip.opacity == 1)
        clip.cancel()
        clip.advance(at:500,reduced:false)
        precondition(!clip.active)
        clip.play(at:600)
        clip.advance(at:601.12,reduced:false)
        _ = clip.windowX(origin:0,width:180,range:0...900)
        precondition(clip.mirrored)
        precondition(clip.target(at:CGPoint(x:345,y:310),in:bounds) == .natsume)
        precondition(clip.target(at:CGPoint(x:135,y:495),in:bounds) == .cat)
        print("PASS: \(consecutiveChanges) distinct successive walk samples, five contacts in each direction, 24–120 Hz, left and right edges, three sizes, return to origin, mirrored clicks, \(files.count) timeline references, nap and fade, explicit playback and cancellation.")
    }
}
