import AppKit

/// Uses the desktop view with its own preferences and no microphone, shortcuts or installer.
@main @MainActor final class SpringTrial: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var pet: PetView!
    private var status: NSStatusItem!

    static func main() {
        let app = NSApplication.shared
        let delegate = SpringTrial()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let size = NSSize(width: 324, height: 418)
        window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                          backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.center()
        pet = PetView(frame: NSRect(origin: .zero, size: size))
        window.contentView = pet
        pet.singleLookTrial = true
        pet.wear(.spring)
        pet.menu = menu()
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.title = "春装试用"
        status.menu = pet.menu
        if CommandLine.arguments.contains("--self-test") {
            checkLooks()
            NSApp.terminate(nil)
            return
        }
        window.orderFrontRegardless()
        if Bundle.main.object(forInfoDictionaryKey:"PreviewPatOnLaunch") as? Bool == true {
            pet.wearLook(SpringLook.pat.rawValue)
        } else if Bundle.main.object(forInfoDictionaryKey:"PreviewSnackOnLaunch") as? Bool == true {
            pet.wearLook(SpringLook.snack.rawValue)
        } else {
            pet.playWithCat()
        }
    }

    private func checkLooks() {
        let saved = UserDefaults.standard.object(forKey: "lastLook.spring")
        defer { UserDefaults.standard.set(saved, forKey: "lastLook.spring") }
        let surface = CGContext(data: nil, width: 648, height: 836, bitsPerComponent: 8, bytesPerRow: 648*4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        surface.translateBy(x: 0, y: 836)
        surface.scaleBy(x: 2, y: -2)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: surface, flipped: true)
        var t = ProcessInfo.processInfo.systemUptime
        for look in SpringLook.allCases + [.reading] {
            choose(pet.menu!.items[look.rawValue])
            pet.motion.noteInteraction(at:t)
            precondition(pet.lookIndex == look.rawValue)
            let rect = pet.motion.imageRect
            let expected = CGFloat(look.size.x / look.size.y)
            precondition(abs(rect.width / rect.height - expected) < 0.001)
            var poses = Set<Int>()
            let end = 28 + Int(ceil(look.animation.duration * 30)) + 3
            for frame in 0...end {
                if frame == 28 { pet.playWithCat() }
                pet.motion.animate(at: t)
                surface.clear(pet.bounds)
                pet.motion.draw()
                if [0, 22, 28, 70, end-37, end].contains(frame) {
                    poses.insert(Data(bytes: surface.data!, count: surface.bytesPerRow * surface.height).hashValue)
                }
                t += 1.0/30
            }
            precondition(poses.count >= 3 || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
            print(look.title, "OK", poses.count)
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                checkContact(look, rect, surface, at:&t)
            }
        }
        pet.motion.animate(at:t+91)
        precondition(pet.motion.isSleeping)
        checkSnackFlight()
    }

    // Measure the cat alone before the hair occludes the hind legs.
    // Changes in paw position should not make the whole silhouette collapse.
    private func checkSnackFlight() {
        let url = Bundle.main.url(forResource:"spring-3",withExtension:"png",subdirectory:"Looks")!
        let sprite = NSImage(contentsOf:url)!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        let pad = 79
        let width = sprite.width + 2*pad, height = sprite.height + 2*pad
        let rect = CGRect(x:pad,y:pad,width:sprite.width,height:sprite.height)
        func layer() -> CGContext {
            CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:4*width,
                      space:CGColorSpace(name:CGColorSpace.sRGB)!,
                      bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
        }
        let original = layer(), cat = layer(), output = layer()
        original.draw(sprite,in:rect)
        let face = original.makeImage()!
        SpringSnack.removeCat(from:original,rect:rect)
        let person = original.makeImage()!
        var standing = 0
        let clearFlight = Int((SpringSnack.landing-0.12)*60)
        for frame in 0...clearFlight {
            let t = Float(frame)/60
            _ = SpringSnack(age:t,clock:t).draw(person:person,face:face,in:output,cat:cat,
                                                 rect:rect,perch:.init(),eyes:.zero)
            let pixels = cat.data!.assumingMemoryBound(to:UInt8.self)
            var area = 0
            for i in 0..<(width*height) where pixels[4*i+3] > 100 { area += 1 }
            if frame == 0 { standing = area }
            precondition(standing > 0 && abs(area-standing)*10 < standing, "Cat silhouette at frame \(frame)")
        }
        // The crown takes the impact, then the shoulders follow. Neither
        // should react before contact, and the shoes stay planted throughout.
        let crown = SpringSnack.crownPoint
        let seam = UV(266,384)
        let eye = UV(225,235)
        func position(_ origin: UV, _ elapsed: Float) -> UV {
            let gesture = SpringGesture(look:.snack,age:SpringSnack.landing+elapsed,focus:1)
            let size = SpringLook.snack.size
            var point = origin
            for _ in 0..<7 { point = origin + gesture.displacement(at:point / size)*size }
            return point
        }
        var eyesPeak: (height:Float,frame:Int) = (0,0)
        var shoulderPeak = eyesPeak
        for frame in -10...72 {
            let t = Float(frame)/60
            let gaze = position(eye,t)-eye
            let load = position(seam,t)-seam
            if frame <= 0 { precondition(abs(load.y)<0.1 && abs(gaze.y)<0.1 && abs(position(crown,t).y-crown.y)<0.1) }
            if gaze.y > eyesPeak.height { eyesPeak = (gaze.y,frame) }
            if load.y > shoulderPeak.height { shoulderPeak = (load.y,frame) }
            for foot:UV in [[172,910],[214,875]] { precondition(position(foot,t) == foot) }
        }
        precondition(position(crown,0.02).y > crown.y && abs(position(seam,0.02).y-seam.y) < 0.1)
        precondition(eyesPeak.height > 55 && shoulderPeak.height > 40 && shoulderPeak.frame >= eyesPeak.frame)
        precondition(position(crown,0.16).x > crown.x+120 && position(eye,0.18).x > eye.x+60)
        precondition(abs(position(eye,1.2).y - eye.y) < 8)
        print("Spring 03, head then shoulders",eyesPeak,shoulderPeak)
    }

    private func checkContact(_ look: SpringLook, _ rect: CGRect, _ surface: CGContext, at t: inout TimeInterval) {
        let i = look.rawValue
        let hair = [CGPoint(x:0.55,y:0.29),CGPoint(x:0.51,y:0.26),
                    CGPoint(x:0.38,y:0.30),CGPoint(x:0.38,y:0.13)][i]
        let cat = [CGPoint(x:0.5,y:0.13),CGPoint(x:0.48,y:0.11),
                   CGPoint(x:0.42,y:0.14),CGPoint(x:0.76,y:0.74)][i]
        func test(_ p:CGPoint, _ expected:SpringCompanion.Reaction) {
            let motion = pet.motion
            motion.noteInteraction(at:t)
            var events = [SpringCompanion.Reaction]()
            for frame in 0...70 {
                t += 1.0/30
                let point = CGPoint(x:rect.minX+rect.width*p.x,y:rect.minY+rect.height*p.y)
                if let r = motion.animate(at:t,pointer:frame<4 ? CGPoint.zero:point,canGreet:false) {
                    events.append(r.kind)
                }
                surface.clear(pet.bounds)
                motion.draw()
            }
            precondition(events == [expected], "Unexpected contact for \(look.title): \(events)")
        }
        test(hair,.pat)
        test(cat,.rub)
        if look == .pat {
            pet.motion.inviteCat(at:t)
            pet.motion.animate(at:t)
            t += 1.82
            test(CGPoint(x:0.69,y:0.19),.pat)
        } else if look == .snack {
            func target(_ u:CGFloat,_ v:CGFloat) -> PetMotion.Target {
                pet.motion.target(at:CGPoint(x:rect.minX+u*rect.width,y:rect.minY+v*rect.height))
            }
            precondition(target(0.75,0.77) == .background)
            pet.motion.inviteCat(at:t)
            let before: [Float] = [0, 0.32, 0.64, 0.96, 1.28, 1.58]
            let after: [Float] = (0...82).map { Float($0)/60 } + [1.4,1.9,2.4,3.9,5.3,5.8]
            for age in before + after.map({ $0 + SpringSnack.prelude }) {
                pet.motion.animate(at:t+Double(age))
                surface.clear(pet.bounds)
                pet.motion.draw()
                let p = pet.motion.snackCenter!
                precondition(target(p.x,p.y) == .cat,"Lost cat at \(age)")
                if age > SpringSnack.landing {
                    precondition(target(0.75,0.77) == .background)
                    precondition(p.y < 0.30 && target(0.71,0.36) != .cat)
                }
            }
            t += Double(SpringSnack.duration)+0.4
            test(CGPoint(x:0.42,y:0.14),.rub)
            // Wait beyond the random idle interval. Automatic bites must not
            // return the cat to the floor, even at the first frame of a beat.
            for delay in [20.0, 21.0, 22.4, 25.6, 91.0] {
                pet.motion.animate(at:t+delay,canGreet:false)
                surface.clear(pet.bounds)
                pet.motion.draw()
                precondition(target(0.42,0.14) == .cat && target(0.75,0.77) == .background)
            }
            precondition(pet.motion.isSleeping)
            t += 91.1
        }
        print(look.title, "hair, cat OK")
    }

    private func menu() -> NSMenu {
        let menu = NSMenu()
        for look in SpringLook.allCases {
            let item = menu.addItem(withTitle: "\(look.rawValue+1) · \(look.title)", action: #selector(choose(_:)),
                                    keyEquivalent: "")
            item.tag = look.rawValue
            item.target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle:"轻扫夏目的头发，或在头上停一会儿", action:nil, keyEquivalent:"")
        let greetings = menu.addItem(withTitle:"闲时主动打招呼", action:#selector(PetView.toggleIdleGreetings(_:)), keyEquivalent:"")
        greetings.target = pet
        greetings.state = pet.idleGreetings ? .on : .off
        menu.addItem(withTitle: "重播当前动作", action: #selector(PetView.playWithCat), keyEquivalent: "").target = pet
        menu.addItem(withTitle: "退出春装试用", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        return menu
    }

    @objc private func choose(_ item: NSMenuItem) {
        if let look = SpringLook(rawValue: item.tag) { pet.wearLook(look.rawValue) }
    }
}
