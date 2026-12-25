import AppKit
import simd

private struct MotionVertex {
    let uv: UV
    let person, cat: UV
    let nuzzle: Float
    var headTurn = UV.zero
    var headLean: Float = 0
    var headWeight: Float = 0
    var tailWeight: Float = 0
    var personPatches: [IdleAnimation.Patch.Field] = []
    var catPatches: [IdleAnimation.Patch.Field] = []
}

final class PetMotion {
    private var padding = 12
    private var source: CGContext?
    private var separateCat: CGContext?
    private var catOutput: CGContext?
    private var idle: IdleAnimation?
    private var idleClock: IdleClock?
    private(set) var summer: SummerSequence?
    private(set) var film: MotionFilm?
    private var outfitDuration: Float? { summer?.duration ?? film?.duration }
    private(set) var outfitAge: Float?
    private var summerActor: SummerActor?
    private var summerPose: SummerPose?
    private var filmFrames: MotionFrames?
    private var filmWeight: Float = 0
    var needsContinuousDrawing: Bool { performingPat || catchingCat || outfitAge != nil }
    private var personPatches: [IdleAnimation.Patch] = []
    private var catPatches: [IdleAnimation.Patch] = []
    private var idleBlink: Float = 0
    private var catShift = CGPoint.zero
    private(set) var playMotif: (point: CGPoint, opacity: CGFloat, angle: CGFloat)?
    private var output: CGContext?
    private var face: CGContext?
    private var eyes = EyeMotion()
    private var eyeRects = [CGRect]()
    private var tilt: Float = 0
    private var smiling = false
    private var pixelOffsets: [Float] = []
    private var catOffsets: [Float] = []
    private var innerPixels = UV(1, 1)
    private var columns = 24, rows = 32
    private var vertices: [MotionVertex] = []
    private var image: NSImage?
    private var catZone: CatZone?
    private var petTime: TimeInterval?
    private var epoch: TimeInterval?
    private var springLook: SpringLook?
    private var springFrame: SpringGesture?
    private var lastPatPose: TimeInterval?
    private var patRest: CGContext?
    var performingPat: Bool { springLook == .pat && springFrame?.interaction?.active == true }
    private var snack: SpringSnack?
    private(set) var snackCenter: CGPoint?
    var catchingCat: Bool {
        guard springLook == .snack, let age = springFrame?.time else { return false }
        return age > SpringSnack.takeoff-0.22 && age < SpringSnack.landing+1.12
    }
    private var perched = false
    private var replayBites = false
    private(set) var breeze: Float = 0
    private var previousFrame: TimeInterval?
    private var eyeCenter = CGPoint.zero
    private var companion = SpringCompanion()
    private var expression = SpringCompanion.Expression()
    private var posedEyes: CGPoint?
    private var gazeDown: Float = 0
    private var headTilt: Float = 0
    private var patLookUp: Float = 0
    private var gaze: Float = 0
    private var lean: Float = 0
    private var lastInteraction = ProcessInfo.processInfo.systemUptime
    private var catDirection: Float = 1
    private var drowsiness: Float = 0
    private(set) var isSleeping = false
    func readyForAction(at now: TimeInterval, duration: TimeInterval) -> Bool {
        let quiet = now - lastInteraction
        // Avoid the transition into a nap. A later action can play between
        // naps without waking the underlying portrait or resetting its clock.
        return quiet >= 8 && (quiet + duration < 89 || quiet >= 105) && idleClock?.busy != true
            && petTime == nil && !companion.greetingActive(at: now)
    }
    private(set) var imageRect = NSRect.zero // Top-left view coordinates.
    func display(_ artwork: NSImage, in rect: NSRect, cat: CatZone?, eyePair: EyePair, tailTip: UV?,
                 catArtwork: NSImage? = nil, idleAnimation: IdleAnimation? = nil,
                 springLook: SpringLook? = nil, summer: SummerSequence? = nil,
                 film: MotionFilm? = nil, bundle: Bundle? = nil) {
        let changedArtwork = image !== artwork
        let sameResolution = imageRect.size == rect.size
        imageRect = rect
        guard changedArtwork || !sameResolution else { return }
        image = artwork
        self.springLook = springLook
        self.summer = summer
        self.film = summer?.film ?? film
        outfitAge = nil
        summerPose = nil
        filmWeight = 0
        filmFrames = self.film.flatMap { MotionFrames($0, bundle: bundle ?? summer?.bundle ?? .main) }
        if changedArtwork { springFrame = nil; breeze = 0; patLookUp = 0 }
        // Dedicated sequences replace the generic patches on this outfit.
        idle = outfitDuration == nil ? (springLook?.animation ?? idleAnimation) : nil
        padding = summer != nil ? 28 : (springLook == nil ? 12 : max(12, Int(ceil(rect.height * 0.17))))
        columns = summer != nil ? 68 : (springLook == nil ? 24 : 44)
        rows = summer != nil ? 100 : (springLook == nil ? 32 : 72)
        catZone = cat
        if changedArtwork {
            perched = false
            replayBites = false
            snack = nil
            snackCenter = nil
            posedEyes = nil
            petTime = nil
            catShift = .zero
            playMotif = nil
        }
        let innerWidth = Int(ceil(rect.width * 2)), innerHeight = Int(ceil(rect.height * 2))
        innerPixels = UV(Float(innerWidth), Float(innerHeight))
        let width = innerWidth + 2 * padding, height = innerHeight + 2 * padding
        func meshPoint(row: Int, col: Int) -> UV {
            let pos = UV(Float(col) / Float(columns) * Float(width), Float(row) / Float(rows) * Float(height))
            return (pos - Float(padding)) / innerPixels
        }
        func surface() -> CGContext {
            CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                      bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
        }
        source = surface()
        output = surface()
        source!.interpolationQuality = .high
        let pixels = artwork.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        summerActor = summer.flatMap { $0.film != nil ? nil : SummerActor(look:$0.look,image:pixels) }
        source!.draw(summerActor?.base ?? pixels,
                     in: CGRect(x:padding,y:padding,width:innerWidth,height:innerHeight))
        if changedArtwork { lastPatPose = nil }
        patRest = nil
        if springLook == .pat {
            let layer = surface()
            let rect = CGRect(x:padding,y:padding,width:innerWidth,height:innerHeight)
            SpringInteraction.preparePatRest(in:layer,source:source!,rect:rect)
            patRest = layer
        }
        separateCat = nil
        catOutput = nil
        if springLook == .snack {
            // Keep the moving silhouette for pointer hit testing.
            catOutput = surface()
        } else if let cutout = catArtwork?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let layer = surface()
            layer.interpolationQuality = .high
            layer.draw(cutout, in: CGRect(x: padding, y: padding, width: innerWidth, height: innerHeight))
            separateCat = layer
            catOutput = surface()
        }
        if changedArtwork {
            idleClock = idle.map { IdleClock(durations: [$0.duration]) }
            if let outfitDuration { idleClock = IdleClock(durations: [outfitDuration]) }
        }
        let patches = idle?.patches ?? []
        personPatches = separateCat == nil ? patches : patches.filter { !$0.onCat }
        catPatches = separateCat == nil ? [] : patches.filter { $0.onCat }
        let faceBuffer = surface()
        memcpy(faceBuffer.data!, source!.data!, source!.bytesPerRow * height)
        face = faceBuffer

        let sx = CGFloat(innerWidth) / CGFloat(pixels.width)
        let sy = CGFloat(innerHeight) / CGFloat(pixels.height)
        eyeRects = [eyePair.left, eyePair.right].map {
            CGRect(x: CGFloat(padding)+$0.minX*sx, y: CGFloat(padding)+$0.minY*sy,
                   width: $0.width*sx, height: $0.height*sy)
        }
        tilt = Float((eyeRects[1].midY-eyeRects[0].midY)/(eyeRects[1].midX-eyeRects[0].midX))
        smiling = eyePair.isSmiling
        let eyeSpacing = Float(eyePair.right.midX - eyePair.left.midX)
        eyeCenter = CGPoint(x: (eyePair.left.midX + eyePair.right.midX) / (2 * CGFloat(pixels.width)),
                            y: (eyePair.left.midY + eyePair.right.midY) / (2 * CGFloat(pixels.height)))
        let pivot = UV(Float((eyePair.left.midX + eyePair.right.midX) / 2) / Float(pixels.width),
                       (Float((eyePair.left.midY + eyePair.right.midY) / 2) + eyeSpacing * 0.92) / Float(pixels.height))
        let neckBand = eyeSpacing * 0.7 / Float(pixels.height)
        vertices.removeAll(keepingCapacity: true)
        for row in 0...rows {
            for col in 0...columns {
                let uv = meshPoint(row: row, col: col)
                var v = vertex(at: uv, cat: cat)
                let neck = max(0, min(1, (pivot.y + neckBand - uv.y) / neckBand))
                var headWeight = neck * neck * (3 - 2 * neck)
                if let cat, cat.maxPoint.y > pivot.y {
                    headWeight *= min(1, max(0, cat.distance(uv) / 0.05))
                }
                let relative = (uv - pivot) * innerPixels
                v.headTurn = UV(-relative.y, relative.x) / innerPixels * headWeight
                v.headLean = headWeight * 0.065 * eyeSpacing / Float(pixels.width)
                v.headWeight = headWeight
                if let tailTip {
                    let delta = (uv - tailTip) / UV(0.065, 0.032)
                    // The compact white tip barely tilts on a rub or idle flick.
                    v.tailWeight = exp(-simd_length_squared(delta)) * (self.film == .leaves ? 0.20 : 1)
                }
                v.personPatches = personPatches.map { $0.field(at: uv, scale: innerPixels) }
                v.catPatches = catPatches.map { $0.field(at: uv, scale: innerPixels) }
                if let summer { summerActor?.addVertex(uv,look:summer.look) }
                vertices.append(v)
            }
        }
        pixelOffsets = Array(repeating: 0, count: vertices.count * 2)
        catOffsets = separateCat == nil ? [] : Array(repeating: 0, count: pixelOffsets.count)
        animate(at: ProcessInfo.processInfo.systemUptime, canGreet: false, allowIdleAction: false)
    }

    private func vertex(at p: UV, cat: CatZone?) -> MotionVertex {
        let catWeight = cat.map { min(1, max(0, 0.54 - $0.distance(p) / 0.050)) } ?? 0
        // Upper torso opens on inhale; fade out the lift towards the soles.
        let chest = exp(-pow((p.y - 0.49) / 0.22, 2))
        let person = UV((p.x - 0.48) * chest * 0.026, -0.010) * idleEase((0.86 - p.y) / 0.36)
            * ((cat?.carried == true) ? 1 : 1 - catWeight)
        guard let cat else { return MotionVertex(uv: p, person: person, cat: .zero, nuzzle: 0) }
        let extent = cat.maxPoint - cat.minPoint
        let center = (cat.minPoint + cat.maxPoint) / 2
        let lift = min(1, max(0, (cat.maxPoint.y - p.y) / extent.y))
        let breath = UV((p.x-center.x)*0.043, -extent.y*(0.012+0.052*lift)) * catWeight
        let nuzzle = 0.14 * extent.x * lift * catWeight
        return MotionVertex(uv: p, person: person, cat: breath, nuzzle: nuzzle)
    }

    // A temporary portrait starts fresh.
    func beginSeasonalAction(at now: TimeInterval) -> TimeInterval? {
        guard let durations = idleClock?.durations, let index = durations.indices.randomElement() else { return nil }
        noteInteraction(at: now)
        idleClock?.invite(restart: true, index: index)
        return TimeInterval(durations[index])
    }

    // A manually requested story can supersede an in-progress outfit film.
    func restForStory(at now: TimeInterval) {
        guard let outfitDuration else { return }
        idleClock = IdleClock(durations: [outfitDuration])
        noteInteraction(at: now)
        animate(at: now, canGreet: false, allowIdleAction: false)
    }

    func inviteCat(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        noteInteraction(at: now)
        if outfitDuration != nil {
            idleClock?.invite(restart:true)
            animate(at:now, canGreet:false, allowIdleAction:false)
            return
        }
        if springLook == .snack {
            perched = false
            replayBites = false
        }
        idleClock?.invite(restart: springLook != nil)
    }

    func noteInteraction(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        lastInteraction = now
        isSleeping = false
        drowsiness = 0
    }

    func petCat(toward point: CGPoint, at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        noteInteraction(at: now)
        // A rub can overlap the movement on this same portrait.
        petTime = now
        // On the fourth portrait touching the cat invites the same gesture.
        // A second touch during contact must not restart the step.
        if springLook == .pat { idleClock?.invite() }
        if let catZone {
            let middle = snackCenter?.x ?? CGFloat((catZone.minPoint.x + catZone.maxPoint.x) / 2)
            catDirection = point.x < imageRect.minX + middle * imageRect.width ? -1 : 1
        }
    }

    private func region(at point: CGPoint, relativeTo eyes: CGPoint) -> SpringCompanion.Region {
        guard imageRect.insetBy(dx:-imageRect.width*0.12,dy:0).contains(point) else { return .away }
        switch target(at:point) {
        case .cat: return .cat
        case .background: return .away
        case .natsume:
            let x = (point.x-imageRect.minX)/imageRect.width - eyes.x
            let y = (point.y-imageRect.minY)/imageRect.height - eyes.y
            return abs(x) < 0.405 && y > -0.26 && y < -0.021 ? .hair : .away
        }
    }

    @discardableResult
    func animate(at now: TimeInterval, pointer: CGPoint? = nil, canGreet: Bool = true,
                 allowIdleAction: Bool = true) -> SpringCompanion.Reply? {
        guard !vertices.isEmpty else { return nil }
        if epoch == nil { epoch = now }
        let elapsed = max(0, now - (epoch ?? now))
        let time = Float(elapsed.truncatingRemainder(dividingBy: 480))
        eyes.advance(at: now)
        var quiet = max(0, now - lastInteraction)
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let eyesAt = posedEyes ?? eyeCenter
        var reply: SpringCompanion.Reply?
        if springLook != nil && !reduced {
            // Measure movement in fixed window coordinates. Only the hit
            // region follows the pose, so a still pointer cannot pet by itself.
            let cursor = pointer.map { p in
                UV(Float((p.x-imageRect.minX-eyeCenter.x*imageRect.width)/imageRect.height),
                   Float((p.y-imageRect.minY)/imageRect.height))
            }
            let hit = pointer.map { region(at:$0, relativeTo:eyesAt) } ?? .away
            reply = companion.advance(at:now,cursor:cursor,over:hit,quiet:quiet,
                                      busy:springFrame != nil,canGreet:canGreet)
            if let reply, reply.kind != .hello {
                quiet = 0
                if reply.kind == .rub, let pointer { petCat(toward:pointer, at:now) }
                else { noteInteraction(at:now) }
            }
            expression = companion.expression(at:now)
        } else {
            companion.resetPose()
            expression = .init()
        }
        let beat = idleClock?.advance(at: now, quiet: quiet, reduced: reduced,
                                      allowAutomatic:allowIdleAction && !companion.greetingActive(at:now))
        if let outfitDuration {
            if let beat {
                eyes.deferNextBlink(at:now, until:now+Double(outfitDuration-beat.age)+0.85)
            }
            outfitAge = beat?.age
            summerPose = beat.flatMap { summer?.pose(at:$0.age) }
            if let filmFrames, let source {
                filmFrames.update(at: outfitAge, in: source, padding: padding)
                // Blend idle breathing and pointer tracking out and back in.
                // Keep the cat's independent response alive throughout.
                filmWeight = outfitAge.map { age in
                    // Only the closing pose matches the winter portrait.
                    let blend = film?.isWinterLook == true ? outfitDuration - age : min(age, outfitDuration - age)
                    return idleEase(blend / 0.32)
                } ?? 0
            }
        }
        var age = beat?.age ?? -1
        // Retiming the shared pose keeps the bow, gaze, eyelids and cat
        // in step with the fingertips. Live pointer input still uses now.
        if springLook == .pat, age >= 0 { age = SpringPatTiming.poseTime(age) }
        if springLook == .snack {
            // Manual playback starts on the ground. Later idle actions keep the
            // cat on the crown and repeat only the little bites and chewing.
            if beat == nil {
                replayBites = perched
            } else if replayBites {
                age = min(SpringSnack.duration, SpringSnack.prelude + 2.02 + age*0.62)
            } else if age >= SpringSnack.landing {
                perched = true
            }
        }
        springFrame = springLook.flatMap { look in
            beat.map { _ in SpringGesture(look: look, age: age, focus: idle?.attention.value(at: age) ?? 0) }
        }
        if let springLook, expression.cat > 0 {
            // Use the same eyelids as the outfit action, even between actions.
            if springFrame == nil { springFrame = SpringGesture(look:springLook,age:perched ? springLook.animation.duration : 0,focus:0) }
            let closed = max(expression.cat, springFrame?.closeEyes ?? 0)
            springFrame?.closeEyes = closed
        }
        breeze = springFrame?.wind ?? 0
        let catX = catZone.map { ($0.minPoint.x + $0.maxPoint.x) / 2 } ?? 0.5
        let edgeRoom = max(0, imageRect.minX - 3)
        let step = 0.85 * imageRect.width * CGFloat(idle?.catStep.value(at: age) ?? 0)
        catShift = separateCat == nil ? .zero : CGPoint(x: max(-edgeRoom, min(edgeRoom, step)),
            y: -0.75 * imageRect.height * CGFloat(idle?.catLift.value(at: age) ?? 0))
        playMotif = nil
        if let toy = idle?.toy {
            let opacity = toy.timing.value(at: age)
            if opacity > 0 {
                let path = toy.travel.value(at: age)
                let p = toy.origin + toy.move * path
                let x = imageRect.minX + CGFloat(p.x) * imageRect.width
                playMotif = (CGPoint(x: max(6, min(2 * imageRect.midX - 6, x)),
                                     y: imageRect.minY + CGFloat(p.y) * imageRect.height),
                             CGFloat(opacity), CGFloat(-0.36 + path * 2.7))
            }
        }
        idleBlink = summerPose?.lids ?? idle?.blink.value(at: age) ?? 0
        isSleeping = quiet >= 90
        drowsiness = Float(max(0, min(1, (quiet - 89) / 1)))
        let dt = min(0.1, max(0, now - (previousFrame ?? now)))
        previousFrame = now
        var proximity: Float = 0
        var direction: Float = 0
        var vertical: Float = 0
        if let pointer, !reduced {
            let dx = Float((pointer.x - imageRect.minX) / imageRect.width - eyesAt.x)
            let dy = Float((pointer.y - imageRect.minY) / imageRect.height - eyesAt.y)
            proximity = max(0, min(1, (1 - hypot(dx / 0.75, dy / 0.65)) * 3))
            direction = max(-1, min(1, dx / 0.35))
            vertical = max(-0.8, min(1, dy / 0.26))
        }
        let follow = proximity * direction * (1 - drowsiness)
        let blend = Float(1 - exp(-dt / 0.18))
        lean += (follow - lean) * blend
        let focus = summerPose?.weight ?? springFrame?.focus ?? idle?.attention.value(at: age) ?? 0
        let subject = idle?.subjectX ?? catX
        let directionToSubject = max(-1, min(1, (subject - Float(eyeCenter.x)) / 0.27))
        let ambientLook = follow + eyes.glance * (1 - proximity) * (1 - drowsiness)
        let scripted = summerPose.map { 0.79 * $0.gaze } ?? springFrame?.gaze ?? (0.83 * directionToSubject)
        let priority = springLook == nil ? focus : focus * (1 - 0.84*proximity)
        let directedLook = ambientLook * (1 - 0.85 * priority) + scripted * priority
        let eyeBlend = springLook == nil ? blend : Float(1-exp(-dt/0.085))
        gaze += (directedLook - gaze) * eyeBlend
        let targetY = summerPose.map { 0.66 * $0.down + vertical*proximity*(1-$0.weight) }
            ?? ((springFrame?.downward ?? 0)*(1-proximity) + vertical*proximity)
        gazeDown += (targetY-gazeDown)*eyeBlend
        let tracking = lean*(1-0.35*focus)
        headTilt = reduced || springLook == nil ? 0 : (0.070*tracking + expression.tilt)*(1-drowsiness)
        if springLook == .pat {
            // A nearby visitor gets a look up from the book, while the
            // stroking wrist remains anchored to the cat's head.
            let bow = springFrame?.interaction?.bend ?? 0
            let atFace = proximity * idleEase((0.88-vertical)/0.70) * bow
            patLookUp += (atFace-patLookUp)*Float(1-exp(-dt/0.24))
            headTilt += bow * (0.085*expression.nod - 0.20*patLookUp)
        }
        let inhale = 0.13 * sin(time * (2 * .pi / 4.8)) * (springFrame?.torsoBreath ?? 1)
        let catInhale = 0.20 * sin(time * (2 * .pi / 3.2) + 0.7)
        let phase = Float(min(1, max(0, (now - (petTime ?? now)) / 0.94)))
        let envelope = petTime == nil ? Float(0) : pow(sin(.pi*phase), 2)
        let contact = springLook == .pat ? springFrame?.interaction?.press ?? 0 : 0
        let sway = catDirection * envelope * (1-0.85*contact)
        let tailSway = sway * sin(2 * .pi * phase) * 0.013
        if phase >= 1 { petTime = nil }
        if springLook == .snack {
            let ageOrRest = age < 0 ? (perched ? SpringLook.snack.animation.duration : 0) : age
            snack = SpringSnack(age:ageOrRest, settled:replayBites, rub:sway, clock:reduced ? 0 : time)
        }
        // A short glance to either side, with several seconds of stillness between gestures.
        let turn = Float(elapsed.truncatingRemainder(dividingBy: 11.3))
        let side: Float = Int(elapsed / 11.3).isMultiple(of: 2) ? 1 : -1
        let turnPhase = min(1, max(0, (turn - 4) / 2.3))
        let turnSize: Float = Int(elapsed / 11.3).isMultiple(of: 3) ? 0.040 : 0.026
        let stillHead = idleEase(focus * 2)
        let angle = 0.54 * side * turnSize * pow(sin(.pi * turnPhase), 2) * (1 - drowsiness)
            * (1 - stillHead) + 0.14 * (idle?.tilt ?? 0) * focus
        let drop = 0.18 * (idle?.nod ?? 0) * focus
        let wave = Float(elapsed.truncatingRemainder(dividingBy: 7.8))
        let flickPhase = min(1, max(0, (wave - 2.2) / 1.2))
        let flick = sin(2 * .pi * flickPhase) * sin(.pi * flickPhase) * (1 - drowsiness)
        let strength: Float = reduced ? 0.25 : 1
        let personTiming = personPatches.map { $0.sample(at: age) }
        let catTiming = catPatches.map { $0.sample(at: age) }
        let independentCat = separateCat != nil
        let rest = (1-focus)*(1-drowsiness)
        let slowTilt = (0.010*sin(1.17*time) + 0.006*sin(1.93*time))*rest
        let nod = (0.008*expression.nod + 0.0015*sin(time*1.42)*rest)
        // At the hand-off the mesh changes from the isolated cat to the
        // entire portrait. Ease the idle offsets to zero on both sides of
        // that boundary, keeping head tracking and the pat itself live.
        let idleWeight: Float
        if springLook == .pat, performingPat {
            lastPatPose = now
            idleWeight = idleEase((SpringPatTiming.lastPose - age) / 0.30)
        } else if springLook == .pat, let end = lastPatPose {
            idleWeight = idleEase(Float(now - end) / 0.60)
        } else {
            idleWeight = 1
        }
        for (i,v) in vertices.enumerated() {
            var d = v.person * inhale
            if springLook != nil {
                d *= (1 - v.headWeight) * idleWeight
                if let springFrame { d += springFrame.displacement(at: v.uv) }
                // Rotate around the collar, keeping the shoulders and book
                // still. A cat carried on the head shares the same pivot.
                d += v.headTurn*(headTilt+slowTilt*idleWeight) + UV(v.headLean*tracking*0.53, v.headWeight*nod)*idleWeight
            } else {
                d += v.headTurn * angle + UV(v.headLean * lean * (1 - 0.70 * stillHead), v.headWeight * drop)
            }
            for (field, sample) in zip(v.personPatches, personTiming) { d += field.displacement(sample) }
            if let summerPose, let summerActor { d += summerActor.offset(i,pose:summerPose) }
            d *= 1 - filmWeight
            d *= strength
            var cat = v.cat * (catInhale*idleWeight) + UV(v.nuzzle * sway + v.tailWeight * tailSway, v.tailWeight * flick * 0.017)
            if filmFrames != nil {
                cat = (1-filmWeight)*cat + filmWeight*UV(v.nuzzle*sway + v.tailWeight*tailSway,0)
            }
            for (field, sample) in zip(v.catPatches, catTiming) { cat += field.displacement(sample) }
            cat *= strength
            if independentCat {
                catOffsets[2*i] = cat.x * innerPixels.x
                catOffsets[2*i+1] = cat.y * innerPixels.y
            } else if snack == nil {
                d += cat
            }
            pixelOffsets[2*i] = d.x * innerPixels.x
            pixelOffsets[2*i+1] = d.y * innerPixels.y
        }
        summerActor?.pose(summerPose) { uv in
            var point = uv
            for _ in 0..<4 { point = uv + self.offset(at:point,using:self.pixelOffsets) }
            return point
        }
        return reply
    }

    func draw() {
        guard let original = source, let face, let output else { return }
        let source = performingPat ? original : (patRest ?? original)
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let originalPixels = source.data!.assumingMemoryBound(to: UInt32.self)
        let facePixels = face.data!.assumingMemoryBound(to: UInt32.self)
        let spontaneous = eyes.closure * (1 - (summerPose?.weight ?? filmWeight))
        let closure = max(springFrame == nil ? spontaneous : 0, idleBlink, drowsiness, expression.blink)
        let glance = reduced ? 0 : gaze * (1 - drowsiness) * (springLook == nil ? 1 : 1.30) * (1-filmWeight)
        let down = reduced || (springLook == nil && outfitDuration == nil) ? 0 : gazeDown * (1-drowsiness) * (1-filmWeight)
        let movingEyes = closure > 0 || (!smiling && (glance != 0 || abs(down) > 0.001))
        let width = Int32(source.width), height = Int32(source.height)
        // Reset the page and eyelids from the source before each expression.
        let smile = summerPose?.smile ?? 0
        if (springLook != nil && (springFrame != nil || movingEyes || snack != nil))
            || (outfitDuration != nil && (movingEyes || smile > 0)) {
            memcpy(face.data!, source.data!, source.bytesPerRow * source.height)
        }
        summerActor?.smile(smile,in:face,from:source,padding:padding)
        if movingEyes {
            // The snowman portrait is winking. Only animate the open eye.
            for r in eyeRects.dropFirst(film == .snowman ? 1 : 0) {
                drawPetEyeDirected(originalPixels, facePixels, width, height,
                           Float(r.minX), Float(r.minY), Float(r.width), Float(r.height),
                           tilt * Float(r.width/r.height), closure, glance, smiling ? 1 : 0, down)
            }
        }
        let bounds = CGRect(x: padding, y: padding, width: source.width - 2*padding, height: source.height - 2*padding)
        springFrame?.paintDetails(in: face, rect: bounds, original: source)
        let catFace = snack == nil ? nil : face.makeImage()
        if snack != nil { SpringSnack.removeCat(from:face, rect:bounds) }
        let pose = springFrame?.interaction
        let portrait = pose?.active == true ? face.makeImage() : nil
        let catOrigin = portrait == nil ? nil : pose?.isolateCat(in: face, rect: bounds)
        let input = movingEyes || smile > 0 || springFrame != nil || snack != nil ? face.data!.assumingMemoryBound(to: UInt32.self) : originalPixels
        let destination = output.data!.assumingMemoryBound(to: UInt32.self)
        if performingPat, let catOrigin {
            // During the pat, only the isolated cat uses the mesh. The rest
            // of the portrait is drawn from the articulated pose below.
            drawIsolatedPetWarp(input, destination, width, height, pixelOffsets, Int32(columns), Int32(rows),
                                Float(catOrigin.x), Float(catOrigin.y))
        } else {
            drawPetWarp(input, destination, width, height, pixelOffsets, Int32(columns), Int32(rows))
        }
        summerActor?.draw(in:output,bounds:bounds)
        posedEyes = nil
        if let snack, let catFace, let catOutput, let person = output.makeImage() {
            // The mesh stores inverse displacements. Solve for the current
            // screen position and slope of the hair through the whole recoil.
            func projected(_ uv: UV) -> UV {
                var point = uv
                for _ in 0..<8 { point = uv + offset(at:point,using:pixelOffsets) }
                return point
            }
            let size = SpringLook.snack.size
            let root = SpringSnack.crownPoint
            let crown = projected(root/size)*size
            let edge = UV(46,0)
            let tangent = (projected((root+edge)/size)-projected((root-edge)/size))*size
            let perch = SpringSnack.Perch(shift:crown-root,angle:CGFloat(atan2(tangent.y,tangent.x)))
            snackCenter = snack.center(on:perch)
            let eyes = projected(UV(Float(eyeCenter.x),Float(eyeCenter.y)))
            posedEyes = snack.draw(person:person, face:catFace, in:output, cat:catOutput, rect:bounds,
                                    perch:perch, eyes:CGPoint(x:CGFloat(eyes.x),y:CGFloat(eyes.y)))
        } else if let portrait, let pose, let cat = output.makeImage() {
            posedEyes = pose.draw(in:output,rect:bounds,original:portrait,cat:cat,
                                  eyes:eyeCenter,attention:headTilt)
        }

        func drawLayer(_ image: NSImage, in rect: CGRect, opacity: CGFloat = 1) {
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: opacity,
                       respectFlipped: true, hints: nil)
        }
        let dx = CGFloat(padding) * imageRect.width / CGFloat(innerPixels.x)
        let dy = CGFloat(padding) * imageRect.height / CGFloat(innerPixels.y)
        let rect = imageRect.insetBy(dx: -dx, dy: -dy)
        let character = NSImage(cgImage: output.makeImage()!, size: .zero)
        var catFrame: NSImage?
        if let separateCat, let catOutput {
            drawPetWarp(separateCat.data!.assumingMemoryBound(to: UInt32.self),
                        catOutput.data!.assumingMemoryBound(to: UInt32.self), width, height,
                        catOffsets, Int32(columns), Int32(rows))
            catFrame = NSImage(cgImage: catOutput.makeImage()!, size: .zero)
        }

        drawLayer(character, in: rect)
        if let springFrame, let context = NSGraphicsContext.current?.cgContext {
            springFrame.petals(in: context, rect: imageRect)
        }
        if let catFrame { drawLayer(catFrame, in: rect.offsetBy(dx: catShift.x, dy: catShift.y)) }
        if expression.heart > 0 && expression.heart < 1 { drawHeart() }
    }

    private func drawHeart() {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let t = CGFloat(expression.heart)
        let eyes = posedEyes ?? eyeCenter
        let radius = imageRect.height*0.032
        let x = imageRect.minX + imageRect.width*eyes.x + imageRect.height*(0.186+0.018*t)
        let y = imageRect.minY + imageRect.height*(eyes.y-0.094-0.067*t)
        let a = min(1,t*6,(1-t)*3)
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x:x,y:y)
        let scale = radius*(0.74+0.26*a)
        c.scaleBy(x:scale,y:scale)
        c.setAlpha(a)
        c.move(to:CGPoint(x:0,y:0.86))
        c.addCurve(to:CGPoint(x:0,y:-0.44),control1:CGPoint(x:-1.96,y:-0.32),control2:CGPoint(x:-0.65,y:-1.46))
        c.addCurve(to:CGPoint(x:0,y:0.86),control1:CGPoint(x:0.65,y:-1.46),control2:CGPoint(x:1.96,y:-0.32))
        c.closePath()
        c.setFillColor(CGColor(srgbRed:0.97,green:0.66,blue:0.64,alpha:1))
        c.setStrokeColor(CGColor(srgbRed:0.61,green:0.30,blue:0.26,alpha:1))
        c.setLineJoin(.round)
        c.setLineWidth(0.095)
        c.drawPath(using:.fillStroke)
    }

    private func offset(at uv: UV, using values: [Float]) -> UV {
        let padded = (uv * innerPixels + Float(padding)) / (innerPixels + Float(2*padding))
        let x = min(Float(columns), max(0,padded.x*Float(columns)))
        let y = min(Float(rows), max(0,padded.y*Float(rows)))
        let col = min(columns-1,Int(x)), row = min(rows-1,Int(y))
        let index = row*(columns+1) + col
        func sample(_ i: Int) -> UV { UV(values[2*i], values[2*i+1]) }
        let a = simd_mix(sample(index), sample(index + 1), UV(repeating: x - Float(col)))
        let b = simd_mix(sample(index + columns + 1), sample(index + columns + 2), UV(repeating: x - Float(col)))
        return simd_mix(a, b, UV(repeating: y - Float(row))) / innerPixels
    }

    enum Target { case natsume, cat, background }
    func target(at point: NSPoint) -> Target {
        if let summerActor {
            let uv=UV(Float((point.x-imageRect.minX)/imageRect.width),Float((point.y-imageRect.minY)/imageRect.height))
            if summerActor.contains(uv) { return .natsume }
        }
        guard let source, !pixelOffsets.isEmpty else { return .background }
        if snack != nil || springFrame?.interaction?.active == true, let output {
            let u = (point.x - imageRect.minX) / imageRect.width
            let v = (point.y - imageRect.minY) / imageRect.height
            let x = padding + Int(u * CGFloat(innerPixels.x)), y = padding + Int(v * CGFloat(innerPixels.y))
            guard x >= 0, x < output.width, y >= 0, y < output.height,
                  output.data!.load(fromByteOffset: y * output.bytesPerRow + x * 4 + 3, as: UInt8.self) > 25
            else { return .background }
            if snack != nil, let catOutput {
                let alpha = catOutput.data!.load(fromByteOffset:y * catOutput.bytesPerRow + x * 4 + 3, as:UInt8.self)
                return alpha > 25 ? .cat : .natsume
            }
            return (catZone?.distance(UV(Float(u),Float(v))) ?? 1) <= 0 ? .cat : .natsume
        }
        func hit(_ layer: CGContext, shift: CGPoint, offsets: [Float]) -> UV? {
            let screen = UV(Float((point.x - shift.x - imageRect.minX) / imageRect.width),
                            Float((point.y - shift.y - imageRect.minY) / imageRect.height))
            let uv = screen - offset(at: screen, using: offsets)
            guard uv.x >= 0, uv.x < 1, uv.y >= 0, uv.y < 1 else { return nil }
            let x = padding + Int(uv.x * innerPixels.x), y = padding + Int(uv.y * innerPixels.y)
            let rgba = layer.data!.assumingMemoryBound(to: UInt8.self)
            // The translucent steam travels across both characters. Detached
            // wisps should never capture a click meant for the desktop.
            let threshold: UInt8 = film?.isWinterLook == true ? 239 : (film != nil && summer == nil ? 215 : 25)
            return rgba[y * layer.bytesPerRow + x * 4 + 3] > threshold ? uv : nil
        }
        let catHit = separateCat.map { hit($0, shift: catShift, offsets: catOffsets) != nil } ?? false
        if catHit { return .cat }
        guard let uv = hit(source, shift: .zero, offsets: pixelOffsets) else { return catHit ? .cat : .background }
        if let film, film.isWinterLook, let filmFrames {
            let size = film.size
            let x = Int(uv.x * Float(size.width)), y = Int(uv.y * Float(size.height))
            return filmFrames.catContains(x: x, y: y) ? .cat : .natsume
        }
        if film == .acorn {
            return AcornSwap.target(uv, frame: filmFrames?.current ?? 0)
        }
        if film == .leaves {
            // The cat sits on the left in the fourth autumn scene. Leaves
            // crossing the face stay part of the cat, loose ones pass clicks.
            let x = uv.x * 512, y = uv.y * 488
            if y > 450 || y < 26 { return .background }
            if x < 262 && y >= 251 {
                if y < 362 { return x >= 122 && x <= 247 ? .cat : .background }
                if x < 99 || (x < 134 && y > 430) || (x > 251 && y < 403) { return .background }
                return .cat
            }
            if y < 181 { return x >= 224 && x <= 430 ? .natsume : .background }
            if y < 273 {
                let t = filmFrames?.current ?? 0
                let hand: Float = (186...358).contains(t) ? 252 : 278
                if y < 208 && x > 400 { return .background }
                return x >= hand && x < 464 ? .natsume : .background
            }
            if y < 334 { return x >= 268 && x < 418 ? .natsume : .background }
            return x >= 289 && x < 399 ? .natsume : .background
        }
        if film == .potato {
            // The loose leaf, airborne maple and stray crumbs pass clicks through.
            let x = uv.x * 400, y = uv.y * 488
            if x < 206 { return .natsume }
            if y < 251 || (x < 250 && y > 440) || (x < 220 && y < 398) || x > 361 {
                return .background
            }
            return .cat
        }
        if film == .book {
            // Both poses of the cat use the same seat. Exclude loose leaves,
            // steam and wind streaks from the clickable area.
            let x = uv.x * 400, y = uv.y * 488
            if y >= 230 && x >= 211 {
                if y < 377 { return x >= 231 && x <= 350 ? .cat : .background }
                if y > 421 || x > 353 || (x < 230 && y > 407) || (x > 336 && y < 378) {
                    return .background
                }
                return .cat
            }
            if x > 207 && y > 114 || x < 80 && (y > 295 || (y > 139 && y < 199)) ||
                y > 456 || (x > 187 && y > 358) { return .background }
            return .natsume
        }
        // Decorative sparks must not intercept clicks meant for the desktop.
        if summer?.isFestival == true {
            let x = uv.x * 1824 + 128, y = uv.y * 1920
            if y < 285 || (x > 1465 && y < 1080) || (x < 452 && y < 690)
                || (x > 1150 && y < 378) || (y < 515 && x < 595 && x+y < 992)
                || (x > 1160 && x < 1225 && y < 480) { return .background }
        }
        if separateCat == nil, let catZone, catZone.distance(uv) <= 0 { return .cat }
        return .natsume
    }
}
