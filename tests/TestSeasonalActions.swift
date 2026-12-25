// Run with bash scripts/TestSeasonalActions.sh after building the app.
import AppKit

@main enum TestSeasonalActions {
    static func timing() {
        let ranges = [30...90, 120...300, 360...720, 900...1800]
        var waits = Set<Int>()
        var draws = 0
        for season in Season.allCases {
            var schedule = SeasonalActions(season: season, hasStroll: true)
            let count = 5
            precondition(schedule.choices.count == count)
            precondition(schedule.choices.contains(.watermelonGuard) == (season == .summer))
            precondition(!SeasonalActions(season: season, hasStroll: false).choices.contains(.stroll))
            var last: SeasonalActions.Action?
            var lastBand: Int?
            var now = 0.0
            for _ in 0..<1000 {
                var round = [SeasonalActions.Action]()
                for _ in 0..<count {
                    precondition(schedule.advance(at: now, enabled: true, ready: true) == nil)
                    let deadline = schedule.due!
                    let wait = Int(deadline - now)
                    waits.insert(wait)
                    let band = ranges.firstIndex { $0.contains(wait) }!
                    precondition(lastBand != band)
                    lastBand = band
                    precondition(schedule.advance(at: deadline-0.01, enabled: true, ready: true) == nil)
                    precondition(schedule.advance(at: deadline, enabled: true, ready: false) == nil)
                    precondition(schedule.due == deadline)
                    let next = schedule.advance(at: deadline+5, enabled: true, ready: true)!
                    precondition(schedule.due == nil && last != next && !round.contains(next))
                    round.append(next)
                    draws += 1
                    last = next
                    now = deadline + 30
                }
                precondition(round.contains(.winterSpirit) == (season == .winter))
                precondition(round.contains(.sweep) == (season == .autumn))
                precondition(round.contains(.stroll) == (season == .spring))
                precondition(round.contains(.watermelonGuard) == (season == .summer))
                for i in 0..<4 { precondition(round.contains(.look(i))) }
            }
            _ = schedule.advance(at: now, enabled: true, ready: false)
            precondition(schedule.advance(at: now+5000, enabled: false, ready: true) == nil && schedule.due == nil)
        }
        precondition(waits.min()! <= 35 && waits.max()! >= 1780)
        var winter = SeasonalActions(season: .winter, hasStroll: false)
        winter.record(.winterSpirit, at: 10)
        let spiritReady = 10 + 217.0 / 24 + 120
        precondition(winter.spiritReadyAt == spiritReady)
        for _ in 0..<100 { precondition(winter.draw(at: spiritReady - 0.01) != .winterSpirit) }
        precondition((0..<10).contains { _ in winter.draw(at: spiritReady) == .winterSpirit })
        precondition(!SeasonalActions(season: .winter, hasStroll: false, hasSpirit: false).choices.contains(.winterSpirit))
        var fall = SeasonalActions(season: .autumn, hasStroll: true)
        fall.record(.sweep, at: 10)
        let ready = 10 + 121.0 / 24 + 120
        precondition(fall.sweepReadyAt == ready)
        for _ in 0..<100 { precondition(fall.draw(at: ready - 0.01) != .sweep) }
        precondition((0..<10).contains { _ in fall.draw(at: ready) == .sweep })
        precondition(!SeasonalActions(season: .autumn, hasStroll: true, hasSweep: false).choices.contains(.sweep))
        var summer = SeasonalActions(season: .summer, hasStroll: true)
        summer.record(.watermelonGuard, at: 10)
        let deadline = 10 + SeasonalStory.duration(for: .watermelon) + 120
        precondition(summer.watermelonReadyAt == deadline)
        for _ in 0..<100 { precondition(summer.draw(at: deadline - 0.01) != .watermelonGuard) }
        precondition((0..<10).contains { _ in summer.draw(at: deadline) == .watermelonGuard })
        precondition(!SeasonalActions(season: .summer, hasStroll: true, hasWatermelon: false).choices.contains(.watermelonGuard))
        print(draws, "scheduled actions, delay range in seconds", waits.min()!, waits.max()!)
    }

    @MainActor static func summerOutfits() {
        let box = NSRect(origin: .zero, size: PetView.storySize)
        let window = NSWindow(contentRect: box, styleMask: .borderless, backing: .buffered, defer: false)
        let pet = PetView(frame: box)
        window.contentView = pet
        let actor = pet.motion
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let cats = [CGPoint(x:0.78,y:0.60), CGPoint(x:0.79,y:0.56),
                    CGPoint(x:0.72,y:0.80), CGPoint(x:0.62,y:0.74)]
        let raster = CGContext(data:nil,width:1010,height:600,bitsPerComponent:8,bytesPerRow:4040,
                               space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        raster.translateBy(x:0,y:600)
        raster.scaleBy(x:2,y:-2)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(cgContext:raster,flipped:true)
        defer { NSGraphicsContext.restoreGraphicsState() }
        func capture(_ t:TimeInterval) -> Data {
            actor.animate(at:t,canGreet:false,allowIdleAction:false)
            raster.clear(pet.bounds)
            actor.draw()
            return Data(bytes:raster.data!,count:raster.bytesPerRow*raster.height)
        }
        var peakChange=0
        func click(_ point: CGPoint) {
            func event(_ type: NSEvent.EventType) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: pet.convert(point, to: nil), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
            }
            pet.mouseDown(with: event(.leftMouseDown))
            pet.mouseUp(with: event(.leftMouseUp))
        }
        pet.setAutomaticActions(false)
        UserDefaults.standard.set(0, forKey: "lastLook.summer")
        pet.wear(.summer)
        for i in 0..<4 {
            precondition(pet.lookIndex == i && actor.summer?.look == i)
            precondition(actor.outfitAge == (reduced ? nil : 0))
            click(CGPoint(x:actor.imageRect.midX, y:actor.imageRect.minY + actor.imageRect.height * 0.22))
        }
        precondition(pet.lookIndex == 0)
        pet.setAutomaticActions(true)
        pet.wearLook(2, remember:false)
        precondition(pet.lookIndex == 2 && pet.actions?.immediate == false)
        precondition(UserDefaults.standard.integer(forKey:"lastLook.summer") == 0)
        pet.setAutomaticActions(false)
        for zoom: CGFloat in [0.75, 1, 1.25] {
            pet.setFrameSize(NSSize(width:box.width*zoom, height:box.height*zoom))
            for i in 0..<4 {
                pet.wearLook(i)
                guard let clip = actor.summer, clip.look == i else { preconditionFailure("Summer outfit") }
                if reduced { precondition(actor.outfitAge == nil); continue }
                precondition(actor.outfitAge == 0)
                let rect = actor.imageRect
                func point(_ x:CGFloat, _ y:CGFloat) -> CGPoint {
                    CGPoint(x:rect.minX + x * rect.width, y:rect.minY + y * rect.height)
                }
                let cat = point(cats[i].x, cats[i].y)
                let start = ProcessInfo.processInfo.systemUptime
                actor.inviteCat(at:start)
                precondition(actor.needsContinuousDrawing)
                if clip.isFestival {
                    precondition(i == 2 && clip.duration == 6)
                    precondition(Season.summer.lookTitles[i] == "苹果糖与烟花")
                    precondition(MotionFrames(.apple) != nil)
                    // The apple at rest is part of the portrait, not a stray spark.
                    precondition(actor.target(at:point(0.674,0.29)) == .natsume)
                    precondition(actor.target(at:point(0.542,0.86)) == .background)
                    let first = capture(start)
                    let active = capture(start+1.93)
                    precondition(first != active)
                    precondition(actor.target(at:point(0.858,0.16)) == .background)
                    precondition(actor.target(at:point(0.642,0.26)) == .natsume)
                    if let path = ProcessInfo.processInfo.environment["NATSUME_TEST_FRAMES"] {
                        for (label, age) in [("rest",0.0),("rise",1.93),("blink",3.93),("sky",4.38),("end",6.1)] {
                            _ = capture(start+age)
                            let png = NSBitmapImageRep(cgImage:raster.makeImage()!).representation(using:.png, properties:[:])!
                            try! png.write(to:URL(fileURLWithPath:path).appendingPathComponent("festival-\(zoom)-\(label).png"))
                        }
                    }
                    actor.inviteCat(at:start)
                }
                if i == 3 {
                    precondition(clip.film == .water && clip.duration == 10)
                    precondition(Season.summer.lookTitles[i] == "掌心逗小妖怪")
                    precondition(MotionFrames(.water) != nil)
                    let first = capture(start)
                    let paw = point(0.495,0.655)
                    let seated = point(0.62,0.93)
                    precondition(actor.target(at:point(0.54,0.46)) == .natsume)
                    precondition(actor.target(at:paw) == .background)
                    precondition(actor.target(at:seated) == .cat)
                    let raised = capture(start + 3.20)
                    precondition(raised != first)
                    precondition(actor.target(at:paw) == .cat)
                    precondition(actor.target(at:point(0.665,0.618)) == .cat)
                    precondition(actor.target(at:point(0.538,0.56)) == .natsume)
                    precondition(actor.target(at:seated) == .background)
                    let landed = capture(start + 3.90)
                    precondition(landed != raised && landed != first)
                    precondition(actor.target(at:paw) == .background)
                    precondition(actor.target(at:seated) == .cat)
                    if let path = ProcessInfo.processInfo.environment["NATSUME_TEST_FRAMES"] {
                        for (label,age) in [("rest",0.0),("raise",3.2),("fall",224.0/60),("land",3.90),("sulk",4.25),("laugh",8.06),("end",10.1)] {
                            _ = capture(start+age)
                            let png = NSBitmapImageRep(cgImage:raster.makeImage()!).representation(using:.png, properties:[:])!
                            try! png.write(to:URL(fileURLWithPath:path).appendingPathComponent("water-\(zoom)-\(label).png"))
                        }
                    }
                    actor.inviteCat(at:start)
                }
                for portion in [0.0,0.14,0.21,0.46,0.62,0.83,0.94] {
                    let age = Double(clip.duration)*portion
                    actor.animate(at:start + age, canGreet:false, allowIdleAction:false)
                    precondition(abs(Double(actor.outfitAge!) - age) < 0.0001)
                    precondition(actor.target(at:cat) == .cat)
                    precondition(actor.target(at:point(0.48,0.22)) == .natsume)
                    precondition(actor.target(at:point(0.01,0.01)) == .background)
                }
                // Tiny time steps straddling the end detect a one-frame reset
                // without mistaking ordinary breathing for a portrait swap.
                let end=start+Double(clip.duration)
                let before=capture(end-0.00001)
                precondition(actor.outfitAge != nil)
                let after=capture(end+0.00001)
                let changed=zip(before,after).reduce(0) { $0 + (abs(Int($1.0)-Int($1.1))>8 ? 1:0) }
                peakChange=max(peakChange,changed)
                precondition(changed<100 && actor.imageRect==rect && pet.lookIndex==i)
                precondition(actor.outfitAge == nil && !actor.needsContinuousDrawing)
                pet.wearLook(i)
                precondition(actor.outfitAge == 0)
                click(cat)
                precondition(pet.lookIndex == i && actor.outfitAge != nil && !pet.bubble.isHidden)
            }
        }
        pet.playWithCat()
        pet.wear(.autumn)
        precondition(actor.summer == nil && actor.film == MotionFilm.autumnLook(pet.lookIndex))
        print("PASS summer continuity at 3 sizes, peak abrupt channel changes",peakChange)
    }

    @MainActor static func watermelonGuard() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: PetView.storySize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        let pet = PetView(frame: NSRect(origin: .zero, size: PetView.storySize))
        window.contentView = pet
        pet.setAutomaticActions(false)
        pet.wear(.summer)
        precondition(pet.actions!.choices.contains(.watermelonGuard))
        precondition(MotionFilm.watermelon.frameCount == 1026 && MotionFrames.fps == 60 && SeasonalStory.duration(for: .watermelon) == StrollClock.duration)
        precondition(MotionFilm.watermelon.duration == Float(StrollClock.motionDuration))
        precondition(Bundle.main.url(forResource:"01", withExtension:"png", subdirectory:"Motions/WatermelonGuard") == nil)
        let film = MotionFrames(.watermelon)!
        precondition(film.image(at:-1) == nil && film.image(at:1026) == nil)
        let first = film.image(at:0)!
        precondition(first === film.image(at:0))
        // Both segments are unretouched footage. Verify the covered melon,
        // retracting fan and steady shirt opacity through the join.
        for i in [0, 93, 140, 192, 224, 260] + Array(300...314) {
            let image = film.image(at: i)!
            let storage = image.dataProvider!.data!
            let bytes = CFDataGetBytePtr(storage)!
            withExtendedLifetime(storage) {
                for (x, y) in [(269, 314), (285, 303), (248, 331), (690, 385)] {
                    precondition(bytes[image.bytesPerRow*y+4*x+3] > 245, "Unexpected hole at frame \(i)")
                }
            }
        }
        print("PASS opaque shirt and coat throughout the footage join")
        // The rim covers the fruit. The short paw remains independently clickable.
        let guardScene = SeasonalStory(.watermelon)!
        let canvas = CGRect(x: 0, y: 0, width: 912, height: 512)
        func tap(_ x: CGFloat, _ y: CGFloat, _ frame: Int) -> PetMotion.Target {
            guardScene.target(at: CGPoint(x: x + 0.5, y: y + 0.5), frame: frame, in: canvas)
        }
        precondition(tap(416,423,140) == .natsume && tap(467,409,140) == .cat)
        precondition(tap(450,454,140) == .natsume && tap(520,460,140) == .background)
        precondition(tap(438,421,335) == .natsume && tap(503,421,335) == .cat)
        precondition(tap(458,439,425) == .natsume && tap(590,448,425) == .cat)
        precondition(tap(568,457,579) == .cat && tap(613,459,579) == .cat)
        let samples: Set<Int> = [92,98,104,140,201,300,304,307,311,314,174,181,200,222,231,237,243,248,249,250,253,259,265,267,335,425,579,808,916,476, 623, 45, 99, 153, 245, 264, 286, 291, 310, 330, 356, 383, 426, 529, 568, 605, 641, 720, 843, 930, 1025]
        var milliseconds = [Double]()
        var now = ProcessInfo.processInfo.systemUptime + 50
        func step(_ age: Double) {
            pet.advanceSeasonalAction(at: now + age, free: true, reduced: false)
        }
        func screen(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            let rect = pet.storyRect
            return NSPoint(x: rect.minX + rect.width*x/912, y: rect.minY + rect.height*y/512)
        }
        let preview = ProcessInfo.processInfo.environment["NATSUME_WATERMELON_PREVIEW"]
        let poses: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (320, 6, 1020, 1053), (266, 5, 1004, 1031), (189, 77, 477, 480), (130, 11, 487, 496)
        ]
        for zoom: CGFloat in [0.75, 1, 1.25] {
            let size = NSSize(width: PetView.storySize.width * zoom, height: PetView.storySize.height * zoom)
            window.setContentSize(size)
            let w = Int(size.width*2), h = Int(size.height*2)
            let c = CGContext(data:nil, width:w, height:h, bitsPerComponent:8, bytesPerRow:4*w,
                              space:CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
            c.translateBy(x:0, y:CGFloat(h))
            c.scaleBy(x:2, y:-2)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
            defer { NSGraphicsContext.restoreGraphicsState() }
            for look in 0..<4 {
                now += 30
                pet.wearLook(look)
                let idle = pet.motion.imageRect, rect = pet.storyRect
                let (x, top, sole, height) = poses[look], scale = idle.height / height
                precondition(pet.bounds.contains(rect))
                precondition(abs(screen(272,489).y - idle.minY - scale * sole) < 0.001)
                precondition(abs(screen(272,489).x - idle.minX - scale * x) < 0.001)
                precondition(abs(screen(272,16).y - idle.minY - scale * top) < 0.001)
                let bytes = c.data!.assumingMemoryBound(to: UInt8.self)
                func alpha(_ x: CGFloat, _ y: CGFloat) -> UInt8 {
                    let p = screen(x,y)
                    return bytes[4*(Int(p.x*2) + Int(p.y*2)*w)+3]
                }
                func render(_ label: String, save: Bool = true) {
                    pet.draw(pet.bounds)
                    precondition(alpha(258,158) > 240, "Head disappeared: \(look) \(label)")
                    if save, let preview, zoom == 1 {
                        let png = NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png, properties:[:])!
                        try! png.write(to: URL(fileURLWithPath: preview).appendingPathComponent("\(look)-\(label).png"))
                    }
                }
                // Read the rendered soles as well as testing the nominal transform.
                // Ignore the prop, the cat and the translucent paint under the shoes.
                func measuredGround() -> Int {
                    let left = max(0,Int(2*screen(158,489).x))
                    // In a standing portrait the lower shoe may be on the right.
                    // Only the seated pose needs to exclude the moving fan.
                    let seated = pet.story?.opacity == 1
                    let right = min(w,Int(2*screen(seated ? 259 : 337,489).x))
                    for y in (0..<h).reversed() {
                        for xx in left..<right where bytes[4*(xx+y*w)+3] >= 128 {
                            return y+1
                        }
                    }
                    preconditionFailure("Missing shoes")
                }
                pet.playWatermelon(at: now)
                precondition(pet.story?.index == 0 && pet.motion.outfitAge == nil)
                render("idle")
                let idleGround = measuredGround()
                let fullRun = look == 0 && zoom == 1
                // Set NATSUME_PACED=1 to test production-speed lookahead.
                let paced = fullRun && ProcessInfo.processInfo.environment["NATSUME_PACED"] == "1"
                let initialMisses = pet.storyCacheMisses
                let clock = ProcessInfo.processInfo.systemUptime
                var overBudget = 0
                var hashes = Set<Int>()
                for i in 0..<1026 {
                    if paced {
                        let wait = clock + Double(i)/60 - ProcessInfo.processInfo.systemUptime
                        if wait > 0 { Thread.sleep(forTimeInterval: wait) }
                    }
                    let save = samples.contains(i)
                    autoreleasepool {
                        let begin = ProcessInfo.processInfo.systemUptime
                        step(Double(i)/60)
                        precondition(pet.story?.index == i)
                        precondition(pet.actions?.due == nil && pet.storyRect == rect)
                        guard fullRun || save else { return }
                        render("f\(i)", save:save)
                        if fullRun && !save {
                            let elapsed = ProcessInfo.processInfo.systemUptime - begin
                            milliseconds.append(1000*elapsed)
                            if elapsed > 1.0/60 { overBudget += 1 }
                        }
                        if pet.story!.opacity == 1 {
                            if i == 476 || i == 623 {
                                // Bright coat previously leaked through the outline to the floor.
                                precondition(alpha(708,433) > 248 && alpha(669,437) > 248)
                            }
                            precondition(alpha(250,316) == 255 && alpha(676,395) == 255)
                            precondition(alpha(128,28) == 0 && alpha(563,185) == 0)
                            precondition(alpha(233,473) > 240 && alpha(228,493) < 80)
                            if save {
                                precondition(abs(measuredGround()-idleGround) <= 2, "Sole shifted at look \(look), scale \(zoom), frame \(i)")
                            }
                            if fullRun {
                                var hash=Hasher()
                                hash.combine(bytes: UnsafeRawBufferPointer(start:bytes, count:w*h*4))
                                precondition(hashes.insert(hash.finalize()).inserted, "Repeated frame \(i)")
                            }
                        }
                    }
                }
                if paced {
                    print("Paced playback, cache misses", pet.storyCacheMisses-initialMisses,
                          "draws over 16.67ms (excluding PNG samples)", overBudget)
                }
                step(StrollClock.motionDuration + 2.49)
                precondition(pet.story?.index == 1025 && pet.story?.opacity == 1)
                step(StrollClock.returnStart + 0.8)
                precondition(abs((pet.story?.opacity ?? 0) - 0.5) < 0.001)
                step(SeasonalStory.duration(for: .watermelon) - 0.001)
                precondition(pet.story?.index == 1025)
                step(SeasonalStory.duration(for: .watermelon))
                render("back")
                precondition(abs(measuredGround()-idleGround) <= 1)
                precondition(pet.story == nil && pet.motion.outfitAge == nil && pet.actions?.due == nil)
                precondition(pet.motion.imageRect == idle && pet.lookIndex == look)
                precondition(UserDefaults.standard.integer(forKey:"lastLook.summer") == look)
            }
        }
        milliseconds.sort()
        print("Watermelon decode + draw ms (p50, p95, p99)", [50,95,99].map { milliseconds[milliseconds.count*$0/100] })
        func mouse(_ kind: NSEvent.EventType, _ p: NSPoint) -> NSEvent {
            NSEvent.mouseEvent(with:kind, location:pet.convert(p, to:nil), modifierFlags:[], timestamp:now,
                windowNumber:window.windowNumber, context:nil, eventNumber:1, clickCount:1, pressure:1)!
        }
        for i in samples.sorted() {
            now += 10
            pet.playWatermelon(at:now)
            step(Double(i)/60)
            precondition(pet.story?.index == i)
            pet.mouseDown(with:mouse(.leftMouseDown, screen(112,25)))
            precondition(pet.story?.index == i)
            let cat = screen(676,395)
            pet.mouseDown(with:mouse(.leftMouseDown, cat))
            precondition(pet.story == nil && pet.actions?.due == nil)
            pet.mouseUp(with:mouse(.leftMouseUp, cat))
            precondition(pet.bubble.stringValue.hasPrefix("猫咪老师") && pet.lookIndex == 3)
        }
        pet.playWatermelon(at:now)
        step(2.3)
        let hat = screen(259,120), origin = window.frame.origin
        pet.mouseDown(with:mouse(.leftMouseDown, hat))
        pet.mouseDragged(with:mouse(.leftMouseDragged, CGPoint(x:hat.x+32, y:hat.y-19)))
        precondition(pet.story == nil && pet.dragged && window.frame.origin != origin)
        pet.mouseUp(with:mouse(.leftMouseUp, hat))
        precondition(!pet.dragged && pet.lookIndex == 3)
        pet.playWatermelon(at:now)
        step(3)
        pet.mouseDown(with:mouse(.leftMouseDown, hat))
        pet.mouseUp(with:mouse(.leftMouseUp, hat))
        precondition(pet.story == nil && pet.lookIndex == 0 && pet.motion.outfitAge != nil)
        pet.playWatermelon(at:now)
        step(4.7)
        let cooldown = pet.actions!.watermelonReadyAt
        pet.wear(.autumn)
        pet.playWatermelon(at:now)
        precondition(pet.story == nil && pet.motion.summer == nil)
        pet.wear(.summer)
        precondition(pet.actions!.watermelonReadyAt == cooldown)
        pet.playWatermelon(at:now)
        step(1)
        pet.advanceSeasonalAction(at:now+1.5,free:true,reduced:true)
        precondition(pet.story == nil)
        print("PASS watermelon 1026 frames, alpha, anchors, 4 looks × 3 sizes, cat, drag, click, season, cooldown, reduce motion")
    }

    // Sample the visible ivory knit between the two lapels. These points
    // avoid the mittens, the scarf and the cat in each selected pose.
    static func checkOpenCoat(_ frames: MotionFrames, _ t: Int, _ x: Int, _ y: Int) {
        let image = frames.image(at: t)!
        let data = image.dataProvider!.data!
        let bytes = CFDataGetBytePtr(data)!
        var knit = 0
        for row in (y-5)...(y+5) {
            for col in (x-5)...(x+5) {
                let offset = row * image.bytesPerRow + col * 4
                if bytes[offset] > 201 && bytes[offset+1] > 185 &&
                    Int(bytes[offset]) - Int(bytes[offset+2]) > 15 { knit += 1 }
            }
        }
        precondition(knit >= 90, "Missing ivory sweater at frame \(t), (\(x), \(y))")
    }

    @MainActor static func winterLook(_ index: Int) {
        let box = NSRect(origin: .zero, size: PetView.desktopSize)
        let window = NSWindow(contentRect: box, styleMask: .borderless, backing: .buffered, defer: false)
        let pet = PetView(frame: box)
        window.contentView = pet
        let key = "lastLook.winter"
        UserDefaults.standard.set(index, forKey: key)
        pet.setAutomaticActions(false)
        pet.wear(.winter)
        let actor = pet.motion
        let film = MotionFilm.winterLook(index)!
        let fight = film == .snowball
        let walk = film == .winterWalk
        let snow = film == .snowman
        let head = snow ? 140 : 180
        precondition(Season.winter.lookTitles == ["抱猫取暖", "冬夜散步", "雪球大战", "一起堆雪猫"])
        precondition(pet.actions?.choices == (0..<4).map(SeasonalActions.Action.look) + [.winterSpirit])
        precondition(pet.story == nil && actor.film == film && SeasonalStory(film) == nil)
        precondition(film.frameCount == 193 && film.frameRate == 24)
        let frames = MotionFrames(film)!
        switch film {
        case .pickup:
            checkOpenCoat(frames, 0, 186, 289)
            checkOpenCoat(frames, 26, 196, 277)
        case .winterWalk:
            checkOpenCoat(frames, 0, 196, 286)
            checkOpenCoat(frames, 76, 196, 286)
        case .snowball:
            checkOpenCoat(frames, 0, 216, 257)
        case .snowman:
            checkOpenCoat(frames, 0, 140, 181)
            checkOpenCoat(frames, 155, 135, 208)
        default: preconditionFailure("Unexpected winter look")
        }
        for i in 0..<film.frameCount {
            autoreleasepool {
                precondition(frames.image(at: i) != nil)
                precondition(frames.alpha(x: head, y: 110, frame: i) > 248)
                precondition(frames.alpha(x: walk ? 200 : (fight ? 180 : 168), y: 290, frame: i) > 248)
                if fight {
                    precondition(!frames.catContains(x: 180, y: 110))
                    if i == 0 { precondition(frames.alpha(x: 128, y: 361, frame: i) > 230) }
                }
                if walk {
                    precondition(frames.alpha(x: 239, y: 214, frame: i) > 248)
                    precondition(frames.alpha(x: 128, y: 295, frame: i) > 248)
                    precondition((90...155).contains(frames.alpha(x: 97, y: 345, frame: i)))
                    precondition(frames.catContains(x: 239, y: 214))
                    precondition(!frames.catContains(x: 128, y: 295))
                }
                if snow {
                    precondition(frames.alpha(x: 180, y: 220, frame: i) > 248)
                    precondition(frames.alpha(x: 259, y: 219, frame: i) > 248)
                    precondition(frames.catContains(x: 259, y: 219))
                    precondition(!frames.catContains(x: 180, y: 220))
                }
                precondition(frames.alpha(x: 12, y: 16, frame: i) == 0)
            }
        }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            precondition(actor.outfitAge == nil)
            return
        }
        precondition(actor.outfitAge == 0)
        func click(_ point: CGPoint) {
            func event(_ type: NSEvent.EventType) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: pet.convert(point, to: nil), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
            }
            pet.mouseDown(with: event(.leftMouseDown))
            pet.mouseUp(with: event(.leftMouseUp))
        }
        let surface = CGContext(data: nil, width: 450, height: 580, bitsPerComponent: 8, bytesPerRow: 1800,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        surface.translateBy(x: 0, y: 580)
        surface.scaleBy(x: 2, y: -2)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: surface, flipped: true)
        defer { NSGraphicsContext.restoreGraphicsState() }
        for zoom: CGFloat in [0.75, 1, 1.25] {
            window.setContentSize(NSSize(width: box.width*zoom, height: box.height*zoom))
            pet.wearLook(2)
            precondition(actor.film == .snowball && pet.story == nil)
            pet.wearLook((index+3)%4)
            let previous = actor.imageRect
            let faceX: CGFloat = snow || walk || fight ? 0.48 : 0.39
            click(CGPoint(x: previous.minX + faceX*previous.width, y: previous.minY + 0.30*previous.height))
            precondition(pet.lookIndex == index && actor.film == film && actor.outfitAge == 0)
            let r = actor.imageRect
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: r.minX + r.width*x/360, y: r.minY + r.height*y/CGFloat(film.size.height))
            }
            precondition(point(24,0).x >= 0 && r.maxX <= pet.bounds.maxX + 0.01 && r.minY >= 0)
            let visibleBottom: CGFloat = snow ? 333 : (walk ? 440 : (fight ? 468 : 458))
            precondition(point(180, visibleBottom).y < pet.bounds.maxY)
            let start = ProcessInfo.processInfo.systemUptime
            actor.inviteCat(at: start)
            func catPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                if snow { return point(259,219) }
                if walk { return point(239,214) }
                return point(x,y)
            }
            let samples = fight ? [(0,286,170),(40,255,155),(50,195,225),(90,203,237),
                                   (110,213,217),(132,209,224),(168,207,230),(192,207,230)]
                                : [(0,254,350),(40,252,291),(50,220,214),(90,195,210),
                            (110,193,211),(132,175,202),(168,149,202),(192,139,202)]
            for (i,x,y) in samples {
                actor.animate(at: start + Double(i)/24, canGreet: false, allowIdleAction: false)
                surface.clear(pet.bounds)
                pet.draw(pet.bounds)
                precondition(actor.target(at: catPoint(CGFloat(x), CGFloat(y))) == .cat)
                precondition(actor.target(at: point(CGFloat(head),110)) == .natsume)
                if snow { precondition(actor.target(at: point(180,220)) == .natsume) }
                if walk {
                    precondition(actor.target(at: point(97,345)) == .background)
                    precondition(actor.target(at: point(128,295)) == .natsume)
                }
                precondition(actor.target(at: point(12,16)) == .background)
                precondition(pet.story == nil && actor.outfitAge != nil)
                if let path = ProcessInfo.processInfo.environment["NATSUME_WINTER_FRAMES"], zoom == 1.25 {
                    let png = NSBitmapImageRep(cgImage: surface.makeImage()!).representation(using: .png, properties: [:])!
                    try! png.write(to: URL(fileURLWithPath: path).appendingPathComponent("winter-\(index+1)-\(i).png"))
                }
            }
            actor.animate(at: start + Double(film.duration) + 0.001, canGreet: false, allowIdleAction: false)
            precondition(actor.outfitAge == nil && actor.target(at: catPoint(fight ? 207 : 139, fight ? 230 : 202)) == .cat)
            precondition(pet.lookIndex == index && UserDefaults.standard.integer(forKey: key) == index)
            pet.wearLook(index)
            precondition(actor.outfitAge == 0 && actor.target(at: catPoint(fight ? 286 : 254, fight ? 170 : 350)) == .cat)
            click(catPoint(fight ? 286 : 254, fight ? 170 : 350))
            precondition(pet.lookIndex == index && actor.outfitAge != nil && pet.bubble.stringValue.hasPrefix("猫咪老师"))
            click(point(CGFloat(head),110))
            let next = (index+1)%4
            precondition(pet.lookIndex == next && actor.film == MotionFilm.winterLook(next))
            precondition(actor.outfitAge != nil)
        }
        pet.wearLook(index)
        pet.wear(.spring)
        precondition(actor.film == nil && actor.outfitAge == nil)
        print("PASS winter look \(index+1), 193 frames, 3 sizes, 4 outfits only, click, moving cat, idle pose, replay and season")
    }

    @MainActor static func winterSpirit() {
        let box = NSRect(origin: .zero, size: PetView.desktopSize)
        let window = NSWindow(contentRect:box,styleMask:.borderless,backing:.buffered,defer:false)
        let pet = PetView(frame:box)
        window.contentView = pet
        pet.setAutomaticActions(false)
        pet.wear(.winter)
        precondition(pet.actions!.choices.contains(.winterSpirit))
        let scene = SeasonalStory(.winterSpirit)!
        let rect = CGRect(x:0,y:0,width:360,height:480)
        let frames = MotionFrames(.winterSpirit)!
        checkOpenCoat(frames, 0, 187, 283)
        let duration = 217.0 / 24
        precondition(MotionFilm.winterSpirit.frameRate == 24 && MotionFilm.winterSpirit.frameCount == 217)
        precondition(SeasonalStory.duration(for: .winterSpirit) == duration)
        var clock = SeasonalStory.Playback(start: 500, kind: .winterSpirit)
        for i in 0..<217 {
            precondition(clock.advance(at:500 + Double(i)/24))
            precondition(clock.index == i && clock.opacity == 1)
            precondition(clock.advance(at:500 + (Double(i)+0.999)/24) && clock.index == i)
            autoreleasepool {
                precondition(frames.image(at:i) != nil)
                precondition(frames.alpha(x:180,y:193,frame:i)>248 && frames.alpha(x:16,y:16,frame:i)==0)
            }
        }
        precondition(!clock.advance(at:500 + duration))
        let samples = [(0,254,350),(48,252,350),(87,250,345),(125,250,340),(150,250,340),
                       (169,245,340),(178,226,353),(184,199,357),(190,182,355),(196,159,355),
                       (201,135,355),(207,117,355),(216,108,346)]
        for (i,x,y) in samples {
            func hit(_ x:Int,_ y:Int) -> PetMotion.Target {
                scene.target(at: CGPoint(x:x,y:y), frame:i,in:rect)
            }
            precondition(hit(180,193) == .natsume && hit(x,y) == .cat && hit(24,24) == .background)
            if i == 48 { precondition(hit(204,330) == .background) }
            if i == 216 { precondition(hit(108,185) == .background) }
        }
        precondition(scene.target(at:CGPoint(x:58,y:148),frame:164,in:rect) == .background)
        precondition(!PetView.wide(.winter) && Season.winter.lookTitles.count == 4)
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
        var now = ProcessInfo.processInfo.systemUptime+100
        func step(_ t:Double) { pet.advanceSeasonalAction(at:now+t,free:true,reduced:false) }
        for zoom:CGFloat in [0.75,1,1.25] {
            window.setContentSize(NSSize(width:box.width*zoom,height:box.height*zoom))
            for look in 0..<4 {
                pet.wearLook(look)
                pet.previewWinterSpirit(at:now)
                precondition(pet.motion.outfitAge == nil && pet.story?.index == 0)
                let bounds = pet.storyRect
                precondition(bounds.minX>=0 && bounds.minY>=0 && bounds.maxX<pet.bounds.maxX && bounds.minY + bounds.height*0.95 < pet.bounds.maxY)
                step(1)
                precondition(pet.story?.index == 24 && pet.story?.opacity == 1)
                step(duration - 0.001)
                precondition(pet.story?.index == 216 && pet.story?.opacity == 1)
                step(duration)
                precondition(pet.story == nil && pet.lookIndex == look)
                precondition(UserDefaults.standard.integer(forKey:"lastLook.winter")==look)
                now += 25
            }
        }
        func press(_ x: CGFloat,_ y: CGFloat) {
            let r=pet.storyRect
            let p=CGPoint(x:r.minX+x*r.width/360,y:r.minY+y*r.height/480)
            func event(_ kind:NSEvent.EventType) -> NSEvent {
                NSEvent.mouseEvent(with:kind,location:pet.convert(p,to:nil),modifierFlags:[],timestamp:now,
                    windowNumber:window.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
            }
            pet.mouseDown(with:event(.leftMouseDown))
            pet.mouseUp(with:event(.leftMouseUp))
        }
        pet.previewWinterSpirit(at:now)
        step(201.0/24)
        press(12,16)
        precondition(pet.story != nil)
        press(135,355)
        precondition(pet.story == nil && pet.bubble.stringValue.hasPrefix("猫咪老师"))
        pet.previewWinterSpirit(at:now)
        step(1)
        press(180,193)
        precondition(pet.story == nil && pet.lookIndex == 0)
        pet.previewWinterSpirit(at:now)
        let cooldown=pet.actions!.spiritReadyAt
        pet.wear(.summer)
        pet.previewWinterSpirit(at:now)
        precondition(pet.story == nil)
        pet.wear(.winter)
        precondition(pet.actions!.spiritReadyAt == cooldown)
        pet.previewWinterSpirit(at:now)
        pet.advanceSeasonalAction(at:now+2,free:true,reduced:true)
        precondition(pet.story == nil)
        print("PASS winter spirit 217 frames at 24 fps, 4 looks × 3 sizes, moving cat, flakes, immediate return, cooldown and season")
    }

    @MainActor static func sweep() {
        let box = NSRect(origin: .zero, size: PetView.storySize)
        let window = NSWindow(contentRect:box,styleMask:.borderless,backing:.buffered,defer:false)
        let pet = PetView(frame:box)
        window.contentView = pet
        pet.setAutomaticActions(false)
        pet.wear(.autumn)
        precondition(pet.actions!.choices.contains(.sweep))
        let scene = SeasonalStory(.sweep)!
        let rect = CGRect(x:0,y:0,width:912,height:512)
        let frames = MotionFrames(.sweep)!
        let duration = 121.0 / 24
        precondition(MotionFilm.sweep.frameRate == 24 && MotionFilm.sweep.frameCount == 121)
        precondition(SeasonalStory.duration(for: .sweep) == duration)
        var clock = SeasonalStory.Playback(start: 500, kind: .sweep)
        for i in 0..<121 {
            precondition(clock.advance(at:500 + Double(i)/24))
            precondition(clock.index == i && clock.opacity == 1)
            precondition(clock.advance(at:500 + (Double(i)+0.999)/24) && clock.index == i)
            autoreleasepool {
                precondition(frames.image(at:i) != nil)
                precondition(frames.alpha(x:210,y:137,frame:i)>248 && frames.alpha(x:16,y:16,frame:i)==0)
            }
        }
        precondition(!clock.advance(at:500 + duration))
        let samples = [(7,625,351),(17,600,326),(21,556,280),(30,530,375),
                       (50,558,281),(76,558,281),(120,480,391)]
        for (i,x,y) in samples {
            func hit(_ a:Int,_ b:Int) -> PetMotion.Target {
                scene.target(at: CGPoint(x:a,y:b), frame:i,in:rect)
            }
            precondition(hit(210,137) == .natsume && hit(x,y) == .cat, "sweep cat frame \(i)")
            if i == 120 { precondition(hit(475,442) == .cat && hit(475,450) == .background) }
            precondition(hit(475,458) == .background && hit(24,24) == .background)
        }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
        var now = ProcessInfo.processInfo.systemUptime+100
        func step(_ t:Double) { pet.advanceSeasonalAction(at:now+t,free:true,reduced:false) }
        for zoom:CGFloat in [0.75,1,1.25] {
            window.setContentSize(NSSize(width:box.width*zoom,height:box.height*zoom))
            for look in 0..<4 {
                pet.wearLook(look)
                pet.playSweep(at:now)
                precondition(pet.motion.outfitAge == nil && pet.story?.index == 0)
                let bounds = pet.storyRect
                precondition(bounds.minX>=0 && bounds.minY>=0 && bounds.maxX-bounds.width*0.08<pet.bounds.maxX)
                step(1)
                precondition(pet.story?.index == 24 && pet.story?.opacity == 1)
                step(duration - 0.001)
                precondition(pet.story?.index == 120 && pet.story?.opacity == 1)
                step(duration)
                precondition(pet.story == nil && pet.lookIndex == look)
                precondition(UserDefaults.standard.integer(forKey:"lastLook.autumn")==look)
                now += 25
            }
        }
        func press(_ x: CGFloat,_ y: CGFloat) {
            let r=pet.storyRect
            let p=CGPoint(x:r.minX+x*r.width/912,y:r.minY+y*r.height/512)
            func event(_ kind:NSEvent.EventType) -> NSEvent {
                NSEvent.mouseEvent(with:kind,location:pet.convert(p,to:nil),modifierFlags:[],timestamp:now,
                    windowNumber:window.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
            }
            pet.mouseDown(with:event(.leftMouseDown))
            pet.mouseUp(with:event(.leftMouseUp))
        }
        pet.playSweep(at:now)
        step(7.0/24)
        press(475,458)
        precondition(pet.story != nil)
        press(625,351)
        precondition(pet.story == nil && pet.bubble.stringValue.hasPrefix("猫咪老师"))
        pet.playSweep(at:now)
        step(1)
        press(210,137)
        precondition(pet.story == nil && pet.lookIndex == 0)
        pet.playSweep(at:now)
        let cooldown=pet.actions!.sweepReadyAt
        pet.wear(.summer)
        pet.playSweep(at:now)
        precondition(pet.story == nil)
        pet.wear(.autumn)
        precondition(pet.actions!.sweepReadyAt == cooldown)
        pet.playSweep(at:now)
        pet.advanceSeasonalAction(at:now+2,free:true,reduced:true)
        precondition(pet.story == nil)
        print("PASS autumn sweep 121 frames at 24 fps, 4 looks × 3 sizes, moving cat, loose leaves, immediate return, cooldown and season")
    }

    @MainActor static func autumnFilm(_ index: Int) {
        let box = NSRect(origin: .zero, size: PetView.storySize)
        let window = NSWindow(contentRect: box, styleMask: .borderless, backing: .buffered, defer: false)
        let pet = PetView(frame: box)
        window.contentView = pet
        let actor = pet.motion
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let film = MotionFilm.autumnLook(index)!
        let catXY = film == .leaves ? (182,321) : (298,309)
        let headXY = film == .leaves ? (328,136) : (145,123)
        precondition(film.frameCount == (index == 0 ? 648 : 528))
        precondition(film.duration == (index == 0 ? 10.8 : 8.8))
        let movie = MotionFrames(film)!
        for i in 0..<film.frameCount {
            autoreleasepool {
                precondition(movie.image(at:i) != nil)
                precondition(movie.alpha(x:12,y:16,frame:i) == 0)
                precondition(movie.alpha(x:catXY.0,y:catXY.1,frame:i) > 248)
                precondition(movie.alpha(x:headXY.0,y:headXY.1,frame:i) > 248)
                // Leaves cross the bobtail twice. Check its silhouette outside those passes.
                if film == .leaves && !(224...272).contains(i) && !(381...422).contains(i) {
                    precondition(movie.alpha(x:128,y:414,frame:i) > 235)
                    precondition(movie.alpha(x:111,y:394,frame:i) < 20)
                }
            }
        }
        let key = "lastLook.autumn"
        UserDefaults.standard.set(index, forKey:key)
        pet.setAutomaticActions(false)
        pet.wear(.autumn)
        precondition(actor.film == film && actor.outfitAge == (reduced ? nil : 0))
        precondition(Season.autumn.lookTitles[index] == ["橡果换烤薯","抱书看猫咪","烤红薯与枫叶","猫咪追枫叶"][index])
        if reduced { return }
        let canvas = CGContext(data:nil,width:1010,height:600,bitsPerComponent:8,bytesPerRow:4040,
                    space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        canvas.translateBy(x:0,y:600)
        canvas.scaleBy(x:2,y:-2)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(cgContext:canvas,flipped:true)
        defer { NSGraphicsContext.restoreGraphicsState() }
        func click(_ p: CGPoint) {
            func event(_ type: NSEvent.EventType) -> NSEvent {
                NSEvent.mouseEvent(with:type, location:pet.convert(p,to:nil), modifierFlags:[],
                    timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:window.windowNumber,
                    context:nil,eventNumber:1,clickCount:1,pressure:1)!
            }
            pet.mouseDown(with:event(.leftMouseDown))
            pet.mouseUp(with:event(.leftMouseUp))
        }
        for zoom: CGFloat in [0.75, 1, 1.25] {
            pet.setFrameSize(NSSize(width:box.width*zoom,height:box.height*zoom))
            pet.wearLook((index + 3) % 4)
            click(CGPoint(x:actor.imageRect.midX,y:actor.imageRect.minY+0.22*actor.imageRect.height))
            precondition(pet.lookIndex == index && actor.outfitAge == 0 && actor.film == film)
            precondition(UserDefaults.standard.integer(forKey:key) == index)
            let rect = actor.imageRect
            func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint {
                CGPoint(x:rect.minX+x*rect.width/CGFloat(film.size.width),y:rect.minY+y*rect.height/CGFloat(film.size.height))
            }
            let catPoint=point(CGFloat(catXY.0),CGFloat(catXY.1))
            let headPoint=point(CGFloat(headXY.0),CGFloat(headXY.1))
            let start=ProcessInfo.processInfo.systemUptime
            actor.inviteCat(at:start)
            func capture(_ age: Double) -> Data {
                actor.animate(at:start+age,canGreet:false,allowIdleAction:false)
                canvas.clear(pet.bounds)
                actor.draw()
                precondition(actor.target(at:catPoint) == .cat)
                precondition(actor.target(at:headPoint) == .natsume)
                precondition(actor.target(at:point(12,12)) == .background)
                precondition(actor.target(at:point(61,436)) == .background)
                precondition(actor.target(at:point(173,462)) == .background)
                if let path = ProcessInfo.processInfo.environment["NATSUME_TEST_FRAMES"], zoom==1.25 {
                    let png = NSBitmapImageRep(cgImage:canvas.makeImage()!).representation(using:.png, properties:[:])!
                    try! png.write(to:URL(fileURLWithPath:path).appendingPathComponent("\(film.rawValue)-\(age).png"))
                }
                return Data(bytes:canvas.data!,count:canvas.bytesPerRow*canvas.height)
            }
            let idle=capture(0)
            if film == .acorn || film == .book { precondition(actor.target(at:point(226,311)) == .background) }
            if film == .acorn {
                let offer=capture(2.5)
                precondition(offer != idle && actor.target(at:point(226,311)) == .cat)
                let trade=capture(5.4)
                precondition(offer != trade && actor.target(at:point(201,325)) == .natsume)
                let bite=capture(8.9)
                precondition(bite != trade && actor.target(at:point(250,358)) == .cat)
            } else if film == .book {
                precondition(actor.target(at:point(310,139)) == .background)
                let wind=capture(3.05)
                precondition(wind != idle && actor.target(at:point(142,226)) == .natsume)
                precondition(actor.target(at:point(239,195)) == .background)
                let puff=capture(7.0)
                precondition(puff != wind && actor.target(at:point(211,293)) == .background)
                precondition(actor.target(at:point(258,350)) == .cat)
                precondition(capture(7.3) != puff)
            } else if film == .leaves {
                precondition(actor.target(at:point(240,210)) == .background)
                precondition(actor.target(at:point(372,269)) == .natsume)
                precondition(actor.target(at:point(128,414)) == .cat)
                precondition(actor.target(at:point(111,394)) == .background)
                let caught=capture(3.0)
                precondition(caught != idle && actor.target(at:point(190,311)) == .cat)
                let laugh=capture(4.0)
                precondition(laugh != caught && actor.target(at:point(209,314)) == .cat)
                precondition(capture(5.6) != laugh)
                precondition(capture(7.6) != idle)
                precondition(actor.target(at:point(332,460)) == .background)
            } else {
                precondition(actor.target(at:point(170,235)) == .natsume)
                precondition(actor.target(at:point(226,457)) == .background)
                let bite=capture(1.8)
                let maple=capture(4.0)
                precondition(bite != idle && maple != bite)
                precondition(actor.target(at:point(272,233)) == .background)
                precondition(actor.target(at:point(260,378)) == .cat)
                precondition(capture(6.4) != maple)
            }
            precondition(actor.needsContinuousDrawing && actor.outfitAge != nil)
            let end=Double(film.duration)
            let before=capture(end-0.00001)
            let after=capture(end+0.00001)
            let changed=zip(before,after).reduce(0) { $0 + (abs(Int($1.0)-Int($1.1))>8 ? 1:0) }
            precondition(changed<100 && actor.imageRect==rect && pet.lookIndex==index)
            precondition(!actor.needsContinuousDrawing && actor.outfitAge==nil)
            pet.wearLook(index)
            precondition(actor.outfitAge==0)
            click(catPoint)
            precondition(pet.lookIndex==index && actor.outfitAge != nil && pet.bubble.stringValue.hasPrefix("猫咪老师"))
            click(headPoint)
            let next = (index+1)%4
            precondition(pet.lookIndex==next && actor.film==MotionFilm.autumnLook(next))
            precondition(actor.needsContinuousDrawing)
        }
        pet.wearLook(index)
        pet.wear(.winter)
        precondition(actor.film == MotionFilm.winterLook(pet.lookIndex))
        precondition((actor.outfitAge != nil) == (actor.film != nil))
        print("PASS",film.rawValue,film.frameCount,"frames, three sizes, transparency, replay, end, clicks, seasonal switch")
    }

    @MainActor static func movingPet() {
        let box = NSRect(origin: .zero, size: PetView.desktopSize)
        let window = NSWindow(contentRect: box, styleMask: .borderless, backing: .buffered, defer: false)
        let pet = PetView(frame: box)
        window.contentView = pet
        window.center()
        pet.setAutomaticActions(false)
        precondition(pet.wear(.winter))
        pet.wearLook(0)
        func mouse(_ type: NSEvent.EventType, at point: CGPoint) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: pet.convert(point, to: nil), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        func person(_ actor: PetMotion) -> CGPoint {
            for y in stride(from: 60, to: 210, by: 2) {
                for x in stride(from: 20, to: 160, by: 2) {
                    let p = CGPoint(x: x, y: y)
                    if actor.target(at: p) == .natsume { return p }
                }
            }
            preconditionFailure("No clickable character")
        }
        let head = person(pet.motion)
        pet.mouseDown(with: mouse(.leftMouseDown, at: head))
        precondition(!window.ignoresMouseEvents)
        let above = CGPoint(x: head.x, y: head.y - 5)
        precondition(pet.motion.target(at: above) == .background)
        pet.mouseUp(with: mouse(.leftMouseUp, at: above))
        precondition(pet.lookIndex == 1)
        pet.hideBubble()
        let next = person(pet.motion)
        pet.mouseDown(with: mouse(.leftMouseDown, at: next))
        pet.mouseDragged(with: mouse(.leftMouseDragged, at: CGPoint(x: -9999, y: 9999)))
        precondition(pet.dragged && !window.ignoresMouseEvents)
        precondition(NSScreen.screens.contains { $0.visibleFrame.insetBy(dx: -1, dy: -1).contains(window.frame) })
        pet.cancelPointerInteraction()
        pet.mouseUp(with: mouse(.leftMouseUp, at: next))
        precondition(!pet.dragged && pet.lookIndex == 1)
        pet.clickThrough = true
        pet.mouseDown(with: mouse(.leftMouseDown, at: next))
        pet.mouseUp(with: mouse(.leftMouseUp, at: next))
        precondition(window.ignoresMouseEvents && pet.lookIndex == 1)
        pet.clickThrough = false
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            // One shuffle contains each of the four looks. Click a temporary
            // portrait different from the saved one, after its fade-in.
            for _ in 0..<5 {
                pet.playRandomNow()
                if let portrait = pet.portrait, portrait.look != pet.lookIndex {
                    pet.advanceSeasonalAction(at: ProcessInfo.processInfo.systemUptime + 1, free: false, reduced: false)
                    let p = person(portrait.motion)
                    pet.mouseDown(with: mouse(.leftMouseDown, at: p))
                    pet.mouseUp(with: mouse(.leftMouseUp, at: p))
                    precondition(pet.lookIndex == (portrait.look + 1) % 4)
                    print("PASS moving target, visible outfit, drag bounds, interrupted drag and click-through")
                    return
                }
            }
            preconditionFailure("No temporary winter look")
        }
    }

    @MainActor static func main() {
        timing()
        precondition(Bundle.main.bundleIdentifier == "local.natsume.test.seasonal")
        _ = NSApplication.shared
        movingPet()
        autumnFilm(0)
        autumnFilm(1)
        autumnFilm(2)
        autumnFilm(3)
        winterLook(0)
        winterLook(1)
        winterLook(2)
        winterLook(3)
        winterSpirit()
        sweep()
        watermelonGuard()
        summerOutfits()
        let pet = PetView(frame: NSRect(origin: .zero, size: PetView.desktopSize))
        pet.setAutomaticActions(true)
        let c = CGContext(data: nil, width: 808, height: 480, bitsPerComponent: 8, bytesPerRow: 3232,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: 480)
        c.scaleBy(x: 2, y: -2)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        defer { NSGraphicsContext.restoreGraphicsState() }
        var now = ProcessInfo.processInfo.systemUptime + 200
        func tick(_ t: Double, free: Bool = true, reduced: Bool = false) {
            pet.advanceSeasonalAction(at: t, free: free, reduced: reduced)
            if pet.season == .summer && pet.story == nil { pet.motion.animate(at:t,canGreet:false,allowIdleAction:false) }
        }
        func idle() -> Bool { pet.portrait == nil && pet.stroll?.active != true && pet.motion.outfitAge == nil && pet.story == nil }
        for season in Season.allCases {
            let key = "lastLook.\(season.rawValue)"
            UserDefaults.standard.set(2, forKey: key)
            pet.wear(season)
            pet.setFrameSize(PetView.wide(season) ? PetView.storySize : PetView.desktopSize)
            let box = pet.bounds
            precondition((pet.motion.summer != nil) == (season == .summer))
            let selectedAt = now
            pet.motion.noteInteraction(at: selectedAt)
            precondition(idle() && pet.actions?.due == nil && pet.actions?.immediate == true)
            precondition(pet.lookIndex == 2 && pet.season == season)
            if season != .spring {
                pet.playStroll()
                pet.playRest()
                precondition(idle())
            }
            var seen = Set<Int>()
            var lastInteraction=selectedAt
            var walks = 0
            var stories = 0
            for turn in 0..<5 {
                if turn == 0 {
                    // No quiet period or random delay on selection. A held
                    // button or voice session defers the first available frame.
                    tick(now, free: false)
                    pet.voiceBusy = true
                    tick(now + 0.01)
                    pet.voiceBusy = false
                    precondition(idle() && pet.actions?.due == nil && pet.actions?.immediate == true)
                    now += 0.05
                } else {
                    tick(now)
                    let due = pet.actions!.due!
                    precondition((30...1800).contains(due-now) && idle())
                    tick(due, free: false)
                    pet.voiceBusy = true
                    tick(due+1)
                    pet.voiceBusy = false
                    pet.bubble.isHidden = false
                    tick(due+2)
                    pet.bubble.isHidden = true
                    precondition(idle() && pet.actions?.due == due)
                    now = due+3
                }
                tick(now)
                if turn > 0 && idle() {
                    // A short pause may end during the transition into sleep.
                    // The same deadline must remain pending until the nap settles.
                    let duration = (season == .spring || season == .summer) ? StrollClock.duration : 12
                    let quiet = now - lastInteraction
                    precondition(quiet + duration >= 89 && quiet < 105 && pet.actions!.due! <= now)
                    now = lastInteraction + 106
                    tick(now)
                }
                precondition(!idle() && pet.actions?.immediate == false && pet.actions?.due == nil,
                             "No action in \(season), turn \(turn) after \(now - selectedAt)s")
                let visibleLook = pet.lookIndex
                if season == .winter && pet.story == nil {
                    precondition(pet.portrait != nil)
                    precondition(pet.portrait?.motion.film == MotionFilm.winterLook(pet.portrait!.look))
                }
                if pet.portrait != nil || pet.story != nil || season == .summer {
                    if season == .summer {
                        precondition(pet.portrait == nil && pet.motion.summer?.look == visibleLook)
                        lastInteraction = now
                    } else { precondition(pet.portrait?.motion.summer == nil) }
                    if pet.story != nil {
                        precondition((PetView.wide(season) || pet.story?.kind == .winterSpirit) && pet.motion.outfitAge == nil)
                        lastInteraction = now
                        stories += 1
                    } else { precondition(seen.insert(pet.portrait?.look ?? visibleLook).inserted) }
                    var frames = Set<Int>()
                    for t in [0.3, 0.7, 1.4, 2.0] {
                        tick(now + t)
                        c.clear(box)
                        pet.draw(box)
                        let bytes = Data(bytes: c.data!, count: c.bytesPerRow * c.height)
                        precondition(stride(from: 3, to: bytes.count, by: 40).filter { bytes[$0] > 96 }.count > 400)
                        frames.insert(bytes.hashValue)
                    }
                    precondition(frames.count > 1)
                } else {
                    precondition(season == .spring && pet.stroll?.active == true)
                    walks += 1
                    for i in 0...1050 {
                        autoreleasepool {
                            tick(now + Double(i)/60)
                            precondition(pet.stroll!.active)
                            if i == 210 { precondition(pet.stroll!.index == 34) }
                        }
                    }
                }
                precondition(pet.actions?.due == nil)
                tick(now + 22)
                precondition(idle() && pet.season == season && pet.lookIndex == visibleLook)
                if season != .summer { precondition(pet.lookIndex == 2) }
                precondition(UserDefaults.standard.integer(forKey: key) == 2)
                now += 23
            }
            precondition(seen.count == 4 && walks == (season == .spring ? 1 : 0) && stories == (season == .spring ? 0 : 1))
            tick(now)
            precondition(idle() && pet.actions!.due! >= now+30)
            pet.wear(season)
            pet.motion.noteInteraction(at: now)
            tick(now+0.03)
            precondition(!idle() && pet.actions?.due == nil)
            tick(now+2000, reduced: true)
            precondition(idle() && pet.actions?.due == nil)
            tick(now+2001)
            tick(now+4000)
            precondition(!idle())
            // Switch during playback, including a walk if one was drawn.
            now += 4100
            print(season, "all 4 looks, walks", walks, "stories", stories, "OK")
        }
        pet.wear(.spring)
        pet.playStroll()
        precondition(!idle())
        pet.wear(.winter)
        precondition(idle())
        pet.setAutomaticActions(false)
        tick(now)
        tick(now+3600)
        precondition(idle() && pet.actions?.due == nil)
        pet.setAutomaticActions(true)
        tick(now+3601)
        precondition(pet.portrait != nil || pet.story?.kind == .winterSpirit)
        pet.setAutomaticActions(false)
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            pet.playRandomNow()
            precondition((pet.portrait != nil || pet.story?.kind == .winterSpirit) && pet.lookIndex == 2)
            pet.voiceBusy = true
            precondition(idle())
        }
        print("PASS immediate first action and reselection, delayed follow-ups, switching, saved looks, voice, busy, sleep, manual play and reduced motion")
    }
}
