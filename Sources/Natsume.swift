import Cocoa

final class PetView: NSView {
    static let desktopSize = NSSize(width: 180, height: 232)
    // Both wide scenes share a stage. Reserve the extra space at rest
    // to avoid moving the window as a scene begins or ends.
    static func wide(_ season: Season?) -> Bool { season == .summer || season == .autumn }
    static let storySize = NSSize(width: 404, height: 240)
    static func portraitCanvas(for season: Season?, size: NSSize) -> NSRect {
        guard wide(season) else { return NSRect(origin: .zero, size: size) }
        let zoom = size.width / storySize.width
        return NSRect(x: 56 * zoom, y: 0, width: desktopSize.width * zoom, height: desktopSize.height * zoom)
    }
    private static let spriteAutomaticKey = "springSpriteAutomatic"
    private let maxSpriteHeight: CGFloat = 186
    private var looks: [NSImage] = []
    private var catLayers: [NSImage?] = []
    private var summerTracks = [Int:SummerSequence]()
    private var scene: SeasonalStory?
    private(set) var story: SeasonalStory.Playback? {
        didSet {
            if let story {
                if oldValue?.index != story.index { scene?.prepare(story.index) }
            } else if oldValue != nil {
                scene?.stop()
            }
        }
    }
    #if SPRING_TRIAL
    var storyCacheMisses: Int { scene?.misses ?? 0 }
    #endif
    var storyRect: CGRect {
        if season == .winter {
            // Fit the complete vertical film inside the regular desktop window.
            let zoom = canvas.width / Self.desktopSize.width
            return CGRect(x: canvas.midX - 75 * zoom, y: canvas.maxY - 194 * zoom,
                          width: 150 * zoom, height: 200 * zoom)
        }
        return SeasonalStory.rect(for: lookIndex, in: motion.imageRect, sweep: season == .autumn)
    }
    private lazy var springSprites = SpringSprites(bundle: PetAssetDirectory.bundle)
    private lazy var springDrawing = SpringDrawing(bundle: PetAssetDirectory.bundle)
    private var previewRenderer: (any SpringRenderer)?
    // Sheet art is a separate preview. It must never replace one of
    // the four original portraits just because the selected index is 3.
    private var spritePlay: SpritePlay?
    // Reuse the previous switch so an opt-out survives the update.
    private static let automaticKey = "idleSpringStroll"
    private(set) var automaticActions = UserDefaults.standard.object(forKey: PetView.automaticKey) as? Bool ?? true
    private(set) var actions: SeasonalActions?
    private(set) var portrait: SeasonalPortrait?
    let stroll = SpringStroll(originalWalk: true)
    private var playingAction: Bool { story != nil || portrait != nil || stroll?.active == true }
    // The separate spring trial only plays the outfit under test.
    var singleLookTrial = false
    private var pressTarget: PetMotion.Target?
    private var pressedLook = 0
    private var releasedSince: TimeInterval?
    private var strollHome: NSRect?
    private var strollOffset: CGFloat = 0
    private var canvas: NSRect {
        Self.portraitCanvas(for: season, size: strollHome?.size ?? bounds.size)
    }
    private var measurement = StrollMeasurement.requested()
    var voiceBusy = false {
        didSet { if voiceBusy { stopSeasonalAction() } }
    }
    private var spriteCooldowns = [SpriteAction:TimeInterval]()
    private var spritePointerDown = false
    var spriteAutomatic: Bool { UserDefaults.standard.object(forKey: Self.spriteAutomaticKey) as? Bool ?? true }
    private(set) var lookIndex = 0
    private(set) var season: Season?
    var downPoint = NSPoint.zero
    var windowOrigin = NSPoint.zero
    var dragged = false
    private var wokeOnPress = false
    var onUninstallRequest: (() -> Void)?
    private let holdDuration: TimeInterval = 1.5
    private var holdStart: TimeInterval?
    private var holdTimer: Timer?
    private var showingHoldHint = false
    var clickThrough = false {
        didSet {
            updateMouseHandling()
            updateToolTip()
        }
    }
    var bubble: NSTextField!
    let phrases = ["今天也辛苦了。", "休息一下吧。", "能在这里遇见你，真好。", "要一起看看友人帐吗？"]
    var phraseIndex = 0
    let motion = PetMotion()
    private let scenery = SeasonalDrift()
    private var animationTimer: Timer?
    private var spriteOffsetX: CGFloat = 0
    private var spriteLink: CADisplayLink?
    // CADisplayLink retains its target. Keep the view out of that cycle.
    @MainActor private final class RefreshTarget: NSObject {
        weak var pet: PetView?
        private let offset = ProcessInfo.processInfo.systemUptime - CACurrentMediaTime()
        @objc func refresh(_ sender: CADisplayLink) {
            pet?.animateFrame(at:sender.targetTimestamp + offset)
        }
    }
    private var catReply = 0
    private var lastCompanionLine = -Double.infinity
    private var greetingLine: String?
    var idleGreetings = UserDefaults.standard.object(forKey:"springIdleGreetings") as? Bool ?? true

    @objc func toggleIdleGreetings(_ sender: NSMenuItem) {
        idleGreetings.toggle()
        UserDefaults.standard.set(idleGreetings, forKey:"springIdleGreetings")
        sender.state = idleGreetings ? .on : .off
    }
    private let catPhrases = ["喵～再摸一下。", "唔……这边也挠一挠。", "摸够了，该吃点心了吧？"]
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        bubble = NSTextField(labelWithString: "")
        bubble.alignment = .center
        bubble.font = .systemFont(ofSize: 12, weight: .medium)
        bubble.lineBreakMode = .byCharWrapping
        bubble.maximumNumberOfLines = 2
        bubble.textColor = NSColor(calibratedRed: 0.34, green: 0.31, blue: 0.27, alpha: 1)
        bubble.backgroundColor = NSColor(calibratedWhite: 1, alpha: 0.92)
        bubble.drawsBackground = true
        bubble.wantsLayer = true
        bubble.layer?.cornerRadius = 12
        bubble.layer?.masksToBounds = true
        bubble.frame = NSRect(x: 3, y: 0, width: frame.width - 6, height: 34)
        bubble.isHidden = true
        addSubview(bubble)
        configureAnimationTimer()
    }

    // AppKit must skip the whole window to deliver clicks to another app.
    // While interacting, keep a press captured until the drag or hold ends.
    private func updateMouseHandling(at pointer: NSPoint? = nil) {
        guard let window else { return }
        let ignore: Bool
        if clickThrough {
            ignore = true
        } else if pressTarget != nil {
            ignore = false
        } else {
            let point = pointer ?? convert(window.mouseLocationOutsideOfEventStream, from: nil)
            ignore = hitTarget(at: point) == .background
        }
        if window.ignoresMouseEvents != ignore { window.ignoresMouseEvents = ignore }
    }

    private func updateToolTip() {
        // Leave the spring petting response unobstructed.
        toolTip = clickThrough || season == .spring ? nil : "点夏目换装，点猫咪老师摸摸它。打盹时点一下叫醒，右键可以选季节、换位置或打开语音。"
    }

    // Grow a transparent canvas once. The actor and its subpixel translation
    // are now rendered in the same frame, without moving a window every tick.
    private func placeStroll(_ stroll: SpringStroll, in window: NSWindow) {
        guard let visible = window.screen?.visibleFrame else { return }
        let home = strollHome ?? window.frame
        let range = visible.minX...max(visible.minX,visible.maxX-home.width)
        let x = stroll.windowX(origin:home.minX,width:home.width,range:range)
        if strollHome == nil {
            strollHome = home
            let extra = ceil(stroll.extent)
            var stage = home
            stage.size.width += extra
            if !stroll.mirrored { stage.origin.x -= extra }
            strollOffset = x-stage.minX
            window.setFrame(stage,display:false)
        }
        strollOffset = x-window.frame.minX
        if !clickThrough { updateMouseHandling() }
    }

    private func closeStrollStage(completed: Bool) {
        guard var home = strollHome, let window else { return }
        if !completed { home.origin.x = window.frame.minX+strollOffset }
        strollOffset = 0
        window.setFrame(home,display:false)
        strollHome = nil
        updateMouseHandling()
        if completed, let measurement, measurement.finish() { self.measurement = nil }
        else { measurement?.reset() }
    }

    private func play(_ action: SeasonalActions.Action, at now: TimeInterval) {
        switch action {
        case .look(let index):
            if season == .summer {
                // Keep the chosen portrait on screen after the last gesture.
                // Only an explicit wardrobe choice changes lastLook.summer.
                lookIndex = index
                syncSprite()
                motion.inviteCat(at:now)
                configureAnimationTimer()
                return
            }
            let actor = PetMotion()
            displayLook(index, on: actor)
            portrait = SeasonalPortrait(motion: actor, look: index, at: now)
        case .stroll:
            guard season == .spring else { return }
            stroll?.play(at: now)
        case .watermelonGuard, .sweep, .winterSpirit:
            guard let scene, actions?.choices.contains(action) == true else { return }
            motion.restForStory(at: now)
            story = SeasonalStory.Playback(start: now, kind: scene.kind)
            needsDisplay = true
        }
    }

    func advanceSeasonalAction(at now: TimeInterval, free: Bool, reduced: Bool) {
        let wasPlaying = playingAction
        if !wasPlaying && (motion.outfitAge == nil || actions?.immediate == true) {
            // The season picker is itself an interaction. Its first action
            // can start as soon as the menu closes, even during the idle grace period.
            let first = actions?.immediate == true
            let ready = free && !voiceBusy && bubble.isHidden &&
                (first || motion.readyForAction(at: now, duration: (season == .spring || season == .summer) ? StrollClock.duration : 12))
            if let action = actions?.advance(at: now, enabled: automaticActions && !singleLookTrial && !reduced,
                                             ready: ready) {
                play(action, at: now)
            }
        }
        if var playback = story {
            let previous = playback.index
            let alpha = playback.opacity
            if reduced || !playback.advance(at: now) {
                story = nil
                actions?.resetTimer()
                needsDisplay = true
            } else {
                story = playback
                if playback.opacity < 1 {
                    motion.animate(at: now, canGreet: false, allowIdleAction: false)
                }
                if previous != playback.index || alpha != playback.opacity { needsDisplay = true }
            }
        }
        if let portrait {
            if reduced || !portrait.advance(at: now) {
                self.portrait = nil
            } else if portrait.opacity < 1 {
                motion.animate(at: now, canGreet: false, allowIdleAction: false)
            }
        }
        if stroll?.active == true || reduced { stroll?.advance(at: now, reduced: reduced) }
        if wasPlaying != playingAction { configureAnimationTimer() }
        if !playingAction, strollHome != nil { closeStrollStage(completed: true) }
    }

    private func animateFrame(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard let window, window.occlusionState.contains(.visible) else { return }
        if pressTarget != nil && NSEvent.pressedMouseButtons & 1 == 0 {
            // A system gesture can consume mouseUp. Do not leave the
            // transparent window capturing clicks or blocking idle actions.
            if let releasedSince {
                if now - releasedSince > 0.25 { cancelPointerInteraction() }
            } else {
                releasedSince = now
            }
        } else {
            releasedSince = nil
        }
        if pressTarget != nil { motion.noteInteraction(at: now) }
        let free = spritePlay == nil && holdStart == nil && !dragged && NSEvent.pressedMouseButtons == 0
        advanceSeasonalAction(at: now, free: free, reduced: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        if story != nil {
            if !clickThrough { updateMouseHandling() }
            return
        }
        if portrait != nil {
            if !clickThrough { updateMouseHandling() }
            needsDisplay = true
            return
        }
        if let stroll, stroll.active {
            placeStroll(stroll,in:window)
            // Refresh the original pose before it comes back into focus.
            if stroll.returning {
                motion.animate(at: now, canGreet: false, allowIdleAction: false)
            }
            needsDisplay = true
            return
        }
        let pointer = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        let wasFluid = motion.needsContinuousDrawing
        let resting = stroll?.resting(at: now) == true
        let reply = motion.animate(at:now, pointer:free ? pointer : nil,
                                   canGreet:free && idleGreetings && bubble.isHidden && !resting,
                                   allowIdleAction:singleLookTrial && !resting)
        if wasFluid != motion.needsContinuousDrawing { configureAnimationTimer() }
        let answering = greetingLine == bubble.stringValue && !bubble.isHidden
        if let reply, free, answering || (bubble.isHidden && now-lastCompanionLine > 4.5) {
            lastCompanionLine = now
            greetingLine = reply.kind == .hello ? reply.line : nil
            showBubble(reply.line)
        }
        advanceSprite(in: window, at: now)
        // A walking preview can move the window during advanceSprite.
        if !clickThrough { updateMouseHandling(at: spritePlay == nil ? pointer : nil) }
        needsDisplay = true
    }

    private func configureAnimationTimer() {
        let fluid = spritePlay != nil || playingAction || motion.needsContinuousDrawing
        if #available(macOS 14.0, *), fluid, window != nil {
            if let spriteLink {
                let target: Float = playingAction || motion.needsContinuousDrawing ? 60 : 30
                if spriteLink.preferredFrameRateRange.minimum != target {
                    spriteLink.preferredFrameRateRange = CAFrameRateRange(minimum: target, maximum: 60, preferred: 60)
                }
                return
            }
            animationTimer?.invalidate()
            animationTimer = nil
            let target = RefreshTarget()
            target.pet = self
            let link = displayLink(target:target,selector:#selector(RefreshTarget.refresh(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum:(playingAction || motion.needsContinuousDrawing) ? 60 : 30, maximum:60, preferred:60)
            link.add(to:.main,forMode:.common)
            spriteLink = link
            return
        }
        spriteLink?.invalidate()
        spriteLink = nil
        let interval = 1.0 / (fluid ? 60.0 : 30.0)
        guard animationTimer?.timeInterval != interval else { return }
        animationTimer?.invalidate()
        let timer = Timer(timeInterval:interval,repeats:true) { [weak self] _ in
            self?.animateFrame()
        }
        animationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateMouseHandling()
        configureAnimationTimer()
    }

    deinit { animationTimer?.invalidate(); spriteLink?.invalidate(); holdTimer?.invalidate() }
    required init?(coder: NSCoder) { fatalError() }
    @discardableResult
    func wear(_ newSeason: Season) -> Bool {
        if season == newSeason {
            stopSeasonalAction(returnHome: true)
            endSpritePreview()
            hideBubble()
            if automaticActions && !singleLookTrial { actions?.requestFirstAction() }
            return true
        }

        // Validate the complete wardrobe before stopping playback or replacing
        // any slots. The indexes also select the hit maps and motion tracks.
        let bundle = PetAssetDirectory.bundle
        // Bundle.url(forResource:) can cache a miss even after the file returns.
        guard let root = bundle.resourceURL else { return false }
        var nextLooks = [NSImage]()
        var nextCats = [NSImage?]()
        for index in 1...4 {
            let name = "\(newSeason.rawValue)-\(index)"
            let url = root.appendingPathComponent("Looks/\(name).png")
            guard let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0,
                  image.cgImage(forProposedRect: nil, context: nil, hints: nil) != nil else {
                NSLog("无法读取桌宠造型 %@", name)
                return false
            }
            nextLooks.append(image)
            nextCats.append(NSImage(contentsOf: root.appendingPathComponent("Cats/\(name).png")))
        }
        stopSeasonalAction(returnHome: true)
        endSpritePreview()
        hideBubble()
        looks = nextLooks
        catLayers = nextCats
        let saved = UserDefaults.standard.integer(forKey: "lastLook.\(newSeason.rawValue)")
        lookIndex = looks.indices.contains(saved) ? saved : 0
        season = newSeason
        if newSeason != .summer { summerTracks.removeAll() }
        scene = switch newSeason {
        case .spring: nil
        case .summer: SeasonalStory(.watermelon, bundle: bundle)
        case .autumn: SeasonalStory(.sweep, bundle: bundle)
        case .winter: SeasonalStory(.winterSpirit, bundle: bundle)
        }
        actions = SeasonalActions(season: newSeason, hasStroll: stroll != nil,
                                  hasWatermelon: scene?.kind == .watermelon, hasSweep: scene?.kind == .sweep,
                                  hasSpirit: scene?.kind == .winterSpirit,
                                  watermelonReadyAt: actions?.watermelonReadyAt ?? 0,
                                  sweepReadyAt: actions?.sweepReadyAt ?? 0,
                                  spiritReadyAt: actions?.spiritReadyAt ?? 0)
        updateToolTip()
        syncSprite()
        if automaticActions && !singleLookTrial {
            actions?.requestFirstAction()
        } else if newSeason == .summer || motion.film != nil {
            motion.inviteCat()
            configureAnimationTimer()
        }
        return true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        guard bubble != nil, strollHome == nil else { return }
        syncSprite()
    }

    private func displayLook(_ lookIndex: Int, on motion: PetMotion) {
        guard let season else { return }
        let sprite = looks[lookIndex]
        let bounds = canvas
        let zoom = bounds.width / Self.desktopSize.width
        let film: MotionFilm? = switch season {
        case .autumn: .autumnLook(lookIndex)
        case .winter: .winterLook(lookIndex)
        default: nil
        }
        // Use the transparent margins to align boots and snow across outfits.
        let rect: NSRect
        if film == .snowman {
            rect = NSRect(x: bounds.minX - 6 * zoom, y: bounds.maxY - 176 * zoom,
                          width: 186 * zoom, height: 186 * zoom)
        } else if film == .snowball {
            // Leave room for the high throw and the snow below the rabbit.
            rect = NSRect(x: bounds.midX - 74.25 * zoom, y: bounds.maxY - 197 * zoom,
                          width: 148.5 * zoom, height: 198 * zoom)
        } else if film == .winterWalk {
            // Include the whole flashlight cone and align the soles to the snow.
            rect = NSRect(x: bounds.midX - 77.25 * zoom, y: bounds.maxY - 192 * zoom,
                          width: 154.5 * zoom, height: 206 * zoom)
        } else {
            let scale = min((bounds.width - 8 * zoom) / sprite.size.width,
                            (film == .pickup ? 198 : maxSpriteHeight) * zoom / sprite.size.height)
            let height = sprite.size.height * scale
            let width = sprite.size.width * scale
            rect = NSRect(x: bounds.midX - width / 2, y: bounds.maxY + (film == .pickup ? 6 : -4) * zoom - height,
                          width: width, height: height)
        }
        let cat = CatZone.bySeason[season]![lookIndex]
        let key = "\(season.rawValue)-\(lookIndex + 1)"
        if season == .summer, summerTracks[lookIndex] == nil {
            summerTracks[lookIndex] = SummerSequence(look:lookIndex)
        }
        motion.display(sprite, in: rect, cat: cat, eyePair: EyePair.bySprite[key]!,
                       tailTip: CatZone.tailTipBySprite[key], catArtwork: catLayers[lookIndex],
                       idleAnimation: IdleAnimation.bySprite[key],
                       springLook: season == .spring ? SpringLook(rawValue: lookIndex) : nil,
                       summer: season == .summer ? summerTracks[lookIndex] : nil,
                       film: film, bundle: PetAssetDirectory.bundle)
    }

    private func syncSprite() {
        guard season != nil else { return }
        displayLook(lookIndex, on: motion)
        let rect = motion.imageRect
        let bounds = canvas
        let zoom = bounds.width / Self.desktopSize.width
        configureAnimationTimer()
        needsDisplay = true
        if !bubble.isHidden {
            bubble.font = .systemFont(ofSize: max(10, 12 * zoom), weight: .medium)
            bubble.frame = NSRect(x: bounds.minX + 3 * zoom, y: rect.minY - 40 * zoom,
                                  width: bounds.width - 6 * zoom, height: 34 * zoom)
        }
    }

    private func advanceSprite(in window: NSWindow, at now: TimeInterval) {
        guard spritePlay != nil, let screen = window.screen else { return }
        let origin = window.frame.origin
        let visible = screen.visibleFrame
        let range = visible.minX...max(visible.minX, visible.maxX - window.frame.width)
        let next = spritePlay?.tick(at: now, origin: origin.x, range: range,
                                    pixelsPerPoint: window.backingScaleFactor, interaction: spritePointerDown,
                                    asleep: motion.isSleeping,
                                    reduced: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) ?? origin.x
        // WindowServer snaps window positions to the device grid. Draw the
        // remainder inside the view so slow steps do not move in whole points.
        let scale = max(1,window.backingScaleFactor)
        let snapped = (next * scale).rounded()/scale
        if abs(snapped-origin.x) > 0.001 { window.setFrameOrigin(CGPoint(x:snapped,y:origin.y)) }
        spriteOffsetX = max(-0.5,min(0.5,next-window.frame.origin.x))
    }

    private func hitTarget(at point: CGPoint) -> PetMotion.Target {
        // Only the character layers count. The bubble can overlap a moving pose.
        guard bubble.isHidden || !bubble.frame.contains(point) else { return .background }
        let point = NSPoint(x:point.x-strollOffset,y:point.y)
        if let story, let scene, story.opacity >= 0.5 {
            return scene.target(at: point, frame: story.index, in: storyRect)
        }
        guard canvas.contains(point) else { return .background }
        if let target = stroll?.target(at: point, in: canvas) { return target }
        if let spritePlay, let previewRenderer { return previewRenderer.target(at: point, play: spritePlay, in: bounds.offsetBy(dx:spriteOffsetX,dy:0)) }
        if let portrait, portrait.opacity >= 0.5 { return portrait.motion.target(at: point) }
        return motion.target(at: point)
    }

    func playSpringAction(_ action: SpriteAction, original: Bool) {
        stopSeasonalAction()
        let renderer: (any SpringRenderer)? = original ? springDrawing : springSprites
        guard let renderer, renderer.available.contains(action) else { return }
        if spritePlay == nil || previewRenderer?.available != renderer.available {
            let cooldowns = spritePlay?.cooldownUntil ?? spriteCooldowns
            spritePlay = SpritePlay(available: renderer.available, automatic: spriteAutomatic,
                                    cooldownUntil: cooldowns)
            configureAnimationTimer()
        }
        previewRenderer = renderer
        motion.noteInteraction()
        if spritePlay?.request(action) == true {
            if original { hideBubble() } else { showBubble(action.title) }
        } else if let seconds = spritePlay?.remainingCooldown(action), seconds > 0 {
            showBubble("再等 \(Int(ceil(seconds))) 秒")
        }
    }

    @objc func endSpritePreview() {
        guard let play = spritePlay else { return }
        spriteCooldowns = play.cooldownUntil
        spritePlay = nil
        previewRenderer = nil
        spriteOffsetX = 0
        spritePointerDown = false
        hideBubble()
        motion.noteInteraction()
        configureAnimationTimer()
        needsDisplay = true
    }

    func haltSpriteWalking() {
        stopSeasonalAction()
        spritePlay?.haltWalking()
    }

    func setSpriteAutomatic(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.spriteAutomaticKey)
        spritePlay?.setAutomatic(enabled)
    }

    func setAutomaticActions(_ enabled: Bool) {
        automaticActions = enabled
        UserDefaults.standard.set(enabled, forKey: Self.automaticKey)
        stopSeasonalAction()
        actions?.resetTimer()
        if enabled && !singleLookTrial { actions?.requestFirstAction() }
    }

    func stopSeasonalAction(returnHome: Bool = false) {
        guard playingAction else { return }
        story = nil
        portrait = nil
        if let stroll, stroll.active {
            stroll.cancel()
            closeStrollStage(completed: returnHome)
        }
        actions?.resetTimer()
        configureAnimationTimer()
        needsDisplay = true
    }

    func playRandomNow() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            showBubble("已开启减少动态效果。")
            return
        }
        stopSeasonalAction()
        endSpritePreview()
        hideBubble()
        let now = ProcessInfo.processInfo.systemUptime
        motion.noteInteraction(at: now)
        guard let action = actions?.draw(at: now) else { return }
        play(action, at: now)
        advanceSeasonalAction(at: now, free: false, reduced: false)
        if let stroll, stroll.active, let window { placeStroll(stroll, in: window) }
        configureAnimationTimer()
        needsDisplay = true
    }

    func playWatermelon(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        playStory(.watermelonGuard, at: now)
    }

    func playSweep(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        playStory(.sweep, at: now)
    }

    func previewWinterSpirit(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        playStory(.winterSpirit, at: now)
    }

    private func playStory(_ action: SeasonalActions.Action, at now: TimeInterval) {
        guard scene != nil, actions?.choices.contains(action) == true else { return }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            showBubble("已开启减少动态效果。")
            return
        }
        stopSeasonalAction()
        endSpritePreview()
        hideBubble()
        actions?.record(action, at: now)
        play(action, at: now)
        configureAnimationTimer()
    }

    @objc func playStroll() { startWalk(rest:false) }
    func playRest() { startWalk(rest:true) }
    private func startWalk(rest:Bool) {
        guard season == .spring, let stroll else { return }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            showBubble("已开启减少动态效果。")
            return
        }
        stopSeasonalAction()
        endSpritePreview()
        hideBubble()
        let now = ProcessInfo.processInfo.systemUptime
        motion.noteInteraction(at: now)
        actions?.resetTimer()
        stroll.play(at: now,rest:rest)
        stroll.advance(at: now, reduced: false)
        if stroll.active, let window { placeStroll(stroll,in:window) }
        configureAnimationTimer()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        dirtyRect.fill(using: .copy)
        let bounds = canvas
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current?.cgContext.translateBy(x:strollOffset,y:0)
        if let season, season == .winter || (portrait?.motion ?? motion).film == nil, story?.opacity != 1 {
            // Winter keeps falling snow behind every outfit. Fade idle leaves with the portrait.
            let context = NSGraphicsContext.current?.cgContext
            if let story {
                context?.saveGState()
                context?.setAlpha(1 - story.opacity)
                context?.beginTransparencyLayer(auxiliaryInfo: nil)
            }
            let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            scenery.draw(spritePlay == nil ? season : .spring, in: bounds, at: ProcessInfo.processInfo.systemUptime,
                         reducedMotion: reduced, wind: spritePlay == nil ? (portrait?.motion.breeze ?? motion.breeze) : 0)
            if story != nil {
                context?.endTransparencyLayer()
                context?.restoreGState()
            }
        }
        if let story, let scene {
            scene.draw(story, in: storyRect, idle: drawPortrait)
        } else if let spritePlay, let previewRenderer {
            previewRenderer.draw(spritePlay, in: bounds.offsetBy(dx:spriteOffsetX,dy:0))
            if spritePlay.phase == .sleeping { drawSleepMark() }
        } else if let stroll, stroll.active {
            stroll.draw(in: bounds, portrait: drawPortrait)
            measurement?.record(age:stroll.age,x:strollOffset,waits:stroll.decodeWaits)
            if stroll.returning && stroll.portraitOpacity == 0 {
                // Run between display ticks, after AppKit submits this frame.
                DispatchQueue.main.async { [weak self] in
                    guard let self, stroll.active else { return }
                    stroll.prepareReturn(in:self.canvas,portrait:self.drawPortrait)
                }
            }
        } else if let portrait, let context = NSGraphicsContext.current?.cgContext {
            func layer(_ actor: PetMotion, opacity: CGFloat) {
                guard opacity > 0 else { return }
                if opacity >= 1 { drawActor(actor); return }
                context.saveGState()
                context.setAlpha(opacity)
                context.beginTransparencyLayer(auxiliaryInfo: nil)
                drawActor(actor)
                context.endTransparencyLayer()
                context.restoreGState()
            }
            layer(motion, opacity: 1 - portrait.opacity)
            layer(portrait.motion, opacity: portrait.opacity)
        } else {
            drawPortrait()
        }
    }

    private func drawPortrait() { drawActor(motion) }

    private func drawActor(_ motion: PetMotion) {
        let bounds = canvas
        motion.draw()
        if let season, let motif = motion.playMotif {
            scenery.drawToy(season, at: motif.point, opacity: motif.opacity, angle: motif.angle,
                            size: 8 * bounds.width / Self.desktopSize.width)
        }
        if motion.isSleeping { drawSleepMark() }
    }

    private func drawSleepMark() {
        let bounds = canvas
        let rect = motion.imageRect
        let zoom = bounds.width / Self.desktopSize.width
        let origin = CGPoint(x: min(bounds.maxX - 32 * zoom, rect.midX + rect.width * 0.23),
                             y: max(0, rect.minY - 10 * zoom))
        ("z Z" as NSString).draw(at: origin, withAttributes: [.font: NSFont.systemFont(ofSize: 13 * zoom, weight: .medium),
            .foregroundColor: NSColor(calibratedRed: 0.44, green: 0.51, blue: 0.62, alpha: 1),
            .strokeWidth: -3, .strokeColor: NSColor.white])
    }

    override func mouseDown(with event: NSEvent) {
        guard let window, !clickThrough else { return }
        let hit = hitTarget(at: convert(event.locationInWindow, from: nil))
        guard hit != .background else {
            updateMouseHandling()
            return
        }
        cancelHold()
        downPoint = window.convertPoint(toScreen: event.locationInWindow)
        dragged = false
        // A moving character can leave the pointer before mouseUp, and
        // stopping a temporary portrait restores a different outfit.
        releasedSince = nil
        pressTarget = hit
        pressedLook = (portrait?.opacity ?? 0) >= 0.5 ? (portrait?.look ?? lookIndex) : lookIndex
        spritePointerDown = spritePlay != nil
        wokeOnPress = !playingAction && (spritePlay.map { $0.action == .nap } ?? motion.isSleeping)
        updateMouseHandling()
        stopSeasonalAction()
        windowOrigin = window.frame.origin
        motion.noteInteraction()
        holdStart = event.timestamp
        guard onUninstallRequest != nil else { return }
        let timer = Timer(fire: Date(timeIntervalSinceNow: holdDuration), interval: 0, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.showingHoldHint = true
            self.showBubble("松开可选择卸载", autoHide: false)
        }
        holdTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }
    private func cancelHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        holdStart = nil
        if showingHoldHint { hideBubble() }
        showingHoldHint = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let window, holdStart != nil || dragged else { return }
        releasedSince = nil
        let current = window.convertPoint(toScreen: event.locationInWindow)
        let dx = current.x - downPoint.x
        let dy = current.y - downPoint.y
        if !dragged && hypot(dx, dy) > 8 {
            dragged = true
            cancelHold()
            haltSpriteWalking()
        }
        guard dragged else { return }
        motion.noteInteraction()
        var origin = NSPoint(x: windowOrigin.x + dx, y: windowOrigin.y + dy)
        // Keep the character reachable even when the scene has wide clear margins.
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(current) }) ?? window.screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            let actor = convert(canvas, to: nil)
            origin.x = min(visible.maxX - actor.maxX, max(visible.minX - actor.minX, origin.x))
            origin.y = min(visible.maxY - actor.maxY, max(visible.minY - actor.minY, origin.y))
        }
        window.setFrameOrigin(origin)
    }
    func cancelPointerInteraction() {
        cancelHold()
        pressTarget = nil
        spritePointerDown = false
        dragged = false
        updateMouseHandling()
    }

    override func mouseUp(with event: NSEvent) {
        defer { cancelPointerInteraction() }
        guard let target = pressTarget, holdStart != nil, !dragged, let season else { return }
        let held = onUninstallRequest != nil && (showingHoldHint || (holdStart.map { event.timestamp - $0 >= holdDuration } ?? false))
        cancelHold()
        if held {
            onUninstallRequest?()
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        if wokeOnPress || spritePlay?.action == .nap {
            spritePlay?.wake()
            showBubble("嗯？我醒了。")
            return
        }
        switch target {
        case .cat:
            if let play = spritePlay {
                spritePlay?.request(play.intendedStance == .head ? .breeze : .sideIdle)
            } else {
                motion.petCat(toward: point)
            }
            showBubble("猫咪老师：\(catPhrases[catReply])")
            catReply = (catReply + 1) % catPhrases.count
            return
        case .background: return
        case .natsume: break
        }
        if spritePlay != nil { endSpritePreview(); return }
        lookIndex = (pressedLook + 1) % looks.count
        UserDefaults.standard.set(lookIndex, forKey: "lastLook.\(season.rawValue)")
        greet()
        if season == .spring || season == .summer || motion.film != nil {
            if actions?.immediate == true { actions?.resetTimer() }
            motion.inviteCat()
            configureAnimationTimer()
        }
    }

    func wearLook(_ index: Int, remember: Bool = true) {
        guard let season, looks.indices.contains(index) else { return }
        stopSeasonalAction()
        // A manual choice takes precedence over a queued first random action.
        if actions?.immediate == true { actions?.resetTimer() }
        endSpritePreview()
        lookIndex = index
        if remember { UserDefaults.standard.set(index, forKey: "lastLook.\(season.rawValue)") }
        hideBubble()
        syncSprite()
        playWithCat()
    }

    @objc func greet() {
        motion.noteInteraction()
        showBubble(nextPhrase())
    }

    @objc func playWithCat() {
        stopSeasonalAction()
        if let play = spritePlay {
            motion.noteInteraction()
            let action: SpriteAction = play.intendedStance == .head ? .jumpDown : .jumpUp
            spritePlay?.request(action)
            showBubble(action.title)
            return
        }
        motion.inviteCat()
        if motion.needsContinuousDrawing { configureAnimationTimer() }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { showBubble("喵，我看到啦。") }
    }

    private func nextPhrase() -> String {
        let phrase = phrases[phraseIndex % phrases.count]
        phraseIndex += 1
        return phrase
    }

    func reportVoice(_ text: String) { motion.noteInteraction(); showBubble(text) }

    func answerSummons() { motion.noteInteraction(); showBubble("我在。") }

    private func showBubble(_ message: String, autoHide: Bool = true) {
        stopSeasonalAction()
        bubble.stringValue = message
        bubble.isHidden = false
        syncSprite()
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(hideBubble), object: nil)
        if autoHide { perform(#selector(hideBubble), with: nil, afterDelay: 3) }
    }
    @objc func hideBubble() { bubble.isHidden = true }
}

#if !SPRING_TRIAL
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var statusItem: NSStatusItem!
    private var pet: PetView!
    private let installation = PetRemoval(appURL: Bundle.main.bundleURL)
    private var uninstallDialogOpen = false
    private var seasonItems: [NSMenuItem] = []
    private var sizeItems: [NSMenuItem] = []
    private var clickThroughItems: [NSMenuItem] = []
    private let clickThroughKey = "mouseClickThrough"
    private var cornerShortcutItems: [NSMenuItem] = []
    private var spriteAutomaticItems: [NSMenuItem] = []
    private var greetingItems: [NSMenuItem] = []
    private var actionMenus: [NSMenuItem] = []
    private var automaticItems: [NSMenuItem] = []
    private var cornerShortcut: CornerShortcut?
    private let cornerShortcutKey = "enableCornerShortcut"
    private let sizeKey = "petSizePercent"
    private var sizePercent: Int {
        let saved = UserDefaults.standard.integer(forKey: sizeKey)
        return [75, 100, 125].contains(saved) ? saved : 100
    }
    private func petSize(for season: Season?) -> NSSize {
        let scale = CGFloat(sizePercent) / 100
        let base = PetView.wide(season) ? PetView.storySize : PetView.desktopSize
        return NSSize(width: (base.width * scale).rounded(), height: (base.height * scale).rounded())
    }
    private let statusMenu = NSMenu()
    var makeListener: () -> any VoiceListening = { VoiceSummon() }
    private var voiceRequest: VoiceRequest?
    private var pendingVoiceLaunch = false
    private var commandItems: [NSMenuItem] = []
    private var continuousItems: [NSMenuItem] = []
    private var modelItems: [NSMenuItem] = []
    private var teachingItems: [NSMenuItem] = []
    private var voiceTimeout: Task<Void, Never>?
    private var teachingURL: URL? {
        if case .teach(let url) = voiceRequest { return url }
        return nil
    }
    private var useParaformer: Bool {
        LocalParaformer.installed && !UserDefaults.standard.bool(forKey: "preferSystemDictation")
    }
    private var openTask: Task<Void, Never>?
    private var lastUnknownName: String?
    private var lastOpened: CloseTarget?
    private var lastOpenedApp: CloseTarget?
    private var lastOpenedFolder: CloseTarget?
    private var micReady = false
    private var listeningTask: Task<Void, Never>?
    private let outfitKey = "outfitSeason"
    private var chosenSeason: Season? {
        UserDefaults.standard.string(forKey: outfitKey).flatMap(Season.init(rawValue:))
    }

    @objc private func refreshOutfit() { applyOutfit(chosenSeason, explicit: false) }

    private func applyOutfit(_ selected: Season?, explicit: Bool) {
        let season = selected ?? Season.forDate(Date())
        // Clock and wake notifications must not replay an unchanged season.
        let previous = pet.season
        if explicit || previous != season {
            guard pet.wear(season) else {
                pet.reportVoice("\(season.title)季造型读取失败，已保留当前造型。")
                return
            }
            if PetView.wide(previous) != PetView.wide(season) { resizePet(from: previous) }
        }
        if explicit {
            UserDefaults.standard.set(selected?.rawValue, forKey: outfitKey)
        }
        refreshActionMenus(for: season)
        for item in seasonItems {
            item.state = (item.representedObject as? String) == (selected?.rawValue ?? "auto") ? .on : .off
        }
    }

    @objc private func selectOutfit(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String else { return }
        pet.motion.noteInteraction()
        applyOutfit(Season(rawValue: value), explicit: true)
    }

    private func addSeasonPicker(to parent: NSMenu, title: String) {
        let menu = NSMenu(title: title)
        parent.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
        func add(_ label: String, value: String) {
            let item = menu.addItem(withTitle: label, action: #selector(selectOutfit(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = value
            seasonItems.append(item)
        }
        for season in Season.allCases { add("\(season.title)季造型", value: season.rawValue) }
        menu.addItem(.separator())
        add("跟随季节", value: "auto")
    }

    private func addSizePicker(to parent: NSMenu) {
        let menu = NSMenu(title: "桌宠大小")
        parent.addItem(withTitle: menu.title, action: nil, keyEquivalent: "").submenu = menu
        for (label, percent) in [("迷你 · 75%", 75), ("小号 · 100%", 100), ("中号 · 125%", 125)] {
            let item = menu.addItem(withTitle: label, action: #selector(selectSize(_:)), keyEquivalent: "")
            item.tag = percent
            item.target = self
            item.state = percent == sizePercent ? .on : .off
            sizeItems.append(item)
        }
    }

    @objc private func selectSize(_ sender: NSMenuItem) {
        pet.stopSeasonalAction()
        UserDefaults.standard.set(sender.tag, forKey: sizeKey)
        for item in sizeItems { item.state = item.tag == sizePercent ? .on : .off }
        pet.motion.noteInteraction()
        resizePet(from: pet.season)
    }

    private func resizePet(from previous: Season?) {
        let old = window.frame, size = petSize(for: pet.season)
        let before = PetView.portraitCanvas(for: previous, size: old.size)
        let after = PetView.portraitCanvas(for: pet.season, size: size)
        var frame = NSRect(x: old.minX + before.midX - after.midX,
                           y: old.maxY - before.maxY - (size.height - after.maxY),
                           width: size.width, height: size.height)
        if let screen = window.screen ?? NSScreen.main {
            let available = screen.visibleFrame
            frame.origin.x = max(available.minX, min(frame.minX, available.maxX - size.width))
            frame.origin.y = max(available.minY, min(frame.minY, available.maxY - size.height))
        }
        window.setFrame(frame, display: true)
    }

    private func addCornerPicker(to parent: NSMenu) {
        let menu = NSMenu(title: "移动到角落")
        parent.addItem(withTitle: menu.title, action: nil, keyEquivalent: "").submenu = menu
        for corner in ScreenCorner.allCases {
            menu.addItem(withTitle: corner.rawValue, action: #selector(moveToCorner(_:)), keyEquivalent: "").target = self
        }
    }

    @objc private func moveToCorner(_ sender: NSMenuItem) {
        guard let corner = ScreenCorner(rawValue: sender.title) else { return }
        move(to: corner)
    }

    private func move(to corner: ScreenCorner) {
        guard let screen = window.screen ?? NSScreen.main else { return }
        pet.haltSpriteWalking()
        window.setFrameOrigin(corner.origin(for: window.frame.size, in: screen.visibleFrame))
    }

    private func moveToNextCorner() {
        guard window.isVisible, !uninstallDialogOpen, let screen = window.screen ?? NSScreen.main else { return }
        let available = screen.visibleFrame
        let onTop = window.frame.midY >= available.midY
        let onLeft = window.frame.midX < available.midX
        let next: ScreenCorner = if onTop {
            onLeft ? .topRight : .bottomRight
        } else {
            onLeft ? .topLeft : .bottomLeft
        }
        move(to: next)
    }

    private func enableCornerShortcut() {
        cornerShortcut = CornerShortcut { [weak self] in self?.moveToNextCorner() }
    }

    private func restoreCornerShortcut() {
        if cornerShortcut == nil && UserDefaults.standard.bool(forKey: cornerShortcutKey) {
            enableCornerShortcut()
        }
        updateCornerShortcutItems()
    }

    @objc private func toggleCornerShortcut() {
        if cornerShortcut == nil {
            enableCornerShortcut()
            if cornerShortcut == nil { pet.reportVoice("这个快捷键暂时无法启用。") }
        } else {
            cornerShortcut = nil
        }
        UserDefaults.standard.set(cornerShortcut != nil, forKey: cornerShortcutKey)
        updateCornerShortcutItems()
    }

    private func updateCornerShortcutItems() {
        for item in cornerShortcutItems { item.state = cornerShortcut == nil ? .off : .on }
    }

    @objc private func toggleClickThrough() {
        pet.clickThrough.toggle()
        UserDefaults.standard.set(pet.clickThrough, forKey: clickThroughKey)
        for item in clickThroughItems { item.state = pet.clickThrough ? .on : .off }
    }

    @objc private func requestUninstall() {
        guard !uninstallDialogOpen else { return }
        uninstallDialogOpen = true
        defer { uninstallDialogOpen = false }
        NSApp.activate(ignoringOtherApps: true)
        guard installation.confirm() else { return }
        do {
            try installation.trashBundle()
            NSApp.terminate(nil)
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "未能卸载夏目桌宠"
            alert.runModal()
        }
    }

    private func populateMenu(_ menu: NSMenu, seasonTitle: String) {
        let isStatusMenu = menu === statusMenu
        let continuous = menu.addItem(withTitle: "打开连续语音", action: #selector(startContinuousVoice), keyEquivalent: "")
        continuous.target = self
        continuous.toolTip = "可连续说多条指令。说「结束」或选「现在关麦」即可关闭麦克风。"
        continuousItems.append(continuous)
        let command = menu.addItem(withTitle: "听我说一句", action: #selector(toggleOneShot), keyEquivalent: "")
        command.target = self
        commandItems.append(command)
        addSeasonPicker(to: menu, title: seasonTitle)
        addCornerPicker(to: menu)
        actionMenus.append(menu.addItem(withTitle: "当季动作", action: nil, keyEquivalent: ""))
        let pass = menu.addItem(withTitle: "鼠标穿透（包括角色）", action: #selector(toggleClickThrough), keyEquivalent: "")
        pass.target = self
        pass.state = pet.clickThrough ? .on : .off
        pass.toolTip = "花瓣、气泡和空白处始终穿透。勾选后，点击夏目和猫咪老师也会穿透。"
        clickThroughItems.append(pass)
        menu.addItem(withTitle: "收起夏目", action: #selector(hidePet), keyEquivalent: "").target = self

        let voice = NSMenu(title: "语音设置")
        menu.addItem(withTitle: voice.title, action: nil, keyEquivalent: "").submenu = voice
        addVoiceSettings(to: voice)
        if isStatusMenu {
            voice.addItem(withTitle: "设置系统人声快捷指令…", action: #selector(configureVoice), keyEquivalent: "").target = self
        }

        let more = NSMenu(title: "更多")
        menu.addItem(withTitle: more.title, action: nil, keyEquivalent: "").submenu = more
        let shortcut = more.addItem(withTitle: "换角快捷键（⌃⇧M）", action: #selector(toggleCornerShortcut), keyEquivalent: "")
        shortcut.target = self
        cornerShortcutItems.append(shortcut)
        addSizePicker(to: more)
        addSpriteActions(to: more, original: true)
        addSpriteActions(to: more, original: false)
        if isStatusMenu {
            more.addItem(withTitle: "显示夏目", action: #selector(showPet), keyEquivalent: "").target = self
        } else {
            more.addItem(withTitle: "和夏目打招呼", action: #selector(PetView.greet), keyEquivalent: "").target = pet
        }
        more.addItem(withTitle: "陪猫咪老师玩", action: #selector(PetView.playWithCat), keyEquivalent: "").target = pet
        more.addItem(.separator())
        more.addItem(withTitle: "退出桌宠", action: #selector(quit), keyEquivalent: isStatusMenu ? "q" : "").target = self
        more.addItem(withTitle: "卸载夏目桌宠…", action: #selector(requestUninstall), keyEquivalent: "").target = self
    }

    private func refreshActionMenus(for season: Season) {
        automaticItems.removeAll()
        greetingItems.removeAll()
        for parent in actionMenus {
            parent.title = "\(season.title)季动作"
            let menu = NSMenu(title: parent.title)
            parent.submenu = menu
            func add(_ title: String, _ action: Selector) -> NSMenuItem {
                let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
                item.target = self
                return item
            }
            _ = add("立即随机一次", #selector(playRandomNow))
            let automatic = add("闲时随机动作（仅当季）", #selector(toggleAutomaticActions))
            automatic.toolTip = "选定季节后先随机播一次，之后每次等待 30 秒至 30 分钟。"
            automatic.state = pet.automaticActions ? .on : .off
            automaticItems.append(automatic)
            menu.addItem(.separator())
            for (index, title) in season.lookTitles.enumerated() {
                add("\(index + 1) · \(title)", #selector(selectLook(_:))).tag = index
            }
            if season == .autumn && pet.actions?.choices.contains(.sweep) == true {
                menu.addItem(.separator())
                _ = add("扫落叶", #selector(playSweepNow))
            }
            if season == .summer && pet.actions?.choices.contains(.watermelonGuard) == true {
                menu.addItem(.separator())
                _ = add("西瓜护卫战", #selector(playWatermelonNow))
            }
            if season == .spring {
                menu.addItem(.separator())
                _ = add("立即播放春日散步", #selector(playStrollNow))
                _ = add("散步回头，坐下歇一会儿", #selector(playRestNow))
                let greetings = add("闲时主动打招呼", #selector(toggleSpringGreetings(_:)))
                greetings.state = pet.idleGreetings ? .on : .off
                greetingItems.append(greetings)
            }
        }
    }

    @objc private func playRandomNow() {
        if !window.isVisible { showPet() }
        pet.playRandomNow()
    }

    @objc private func playSweepNow() {
        if !window.isVisible { showPet() }
        pet.playSweep()
    }

    @objc private func playWatermelonNow() {
        if !window.isVisible { showPet() }
        pet.playWatermelon()
    }

    @objc private func playStrollNow() {
        if !window.isVisible { showPet() }
        pet.playStroll()
    }

    @objc private func playRestNow() {
        if !window.isVisible { showPet() }
        pet.playRest()
    }

    @objc private func toggleAutomaticActions() {
        pet.setAutomaticActions(!pet.automaticActions)
        for item in automaticItems { item.state = pet.automaticActions ? .on : .off }
    }

    @objc private func toggleSpringGreetings(_ item: NSMenuItem) {
        pet.toggleIdleGreetings(item)
        for other in greetingItems { other.state = item.state }
    }

    @objc private func selectLook(_ sender: NSMenuItem) {
        if !window.isVisible { showPet() }
        pet.wearLook(sender.tag)
    }

    private func addSpriteActions(to parent: NSMenu, original: Bool) {
        let menu = NSMenu(title: original ? "春装全身动作预览" : "旧版春装动作预览")
        parent.addItem(withTitle: menu.title, action: nil, keyEquivalent: "").submenu = menu
        menu.addItem(withTitle: "结束预览，回到原造型", action: #selector(PetView.endSpritePreview), keyEquivalent: "").target = pet
        let automatic = menu.addItem(withTitle: "预览时自主活动", action: #selector(toggleSpriteAutomatic), keyEquivalent: "")
        automatic.target = self
        automatic.state = pet.spriteAutomatic ? .on : .off
        spriteAutomaticItems.append(automatic)
        menu.addItem(.separator())
        for action in SpriteAction.allCases {
            let item = menu.addItem(withTitle: action.title, action: #selector(selectSpriteAction(_:)), keyEquivalent: "")
            item.target = self
            item.tag = original ? 1 : 0
            item.representedObject = action.rawValue
        }
    }

    @objc private func toggleSpriteAutomatic() {
        let enabled = !pet.spriteAutomatic
        pet.setSpriteAutomatic(enabled)
        for item in spriteAutomaticItems { item.state = enabled ? .on : .off }
    }

    @objc private func selectSpriteAction(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let action = SpriteAction(rawValue: id) else { return }
        if !window.isVisible { showPet() }
        pet.playSpringAction(action, original: sender.tag == 1)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let initialSeason = chosenSeason ?? Season.forDate(Date())
        let size = petSize(for: initialSeason)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(suspendVoice),
                                                          name: NSWorkspace.willSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(suspendVoice),
                                                          name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1000, height: 700)
        window = NSWindow(contentRect: NSRect(x: visible.maxX - size.width - 25, y: visible.minY + 20, width: size.width, height: size.height), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        pet = PetView(frame: NSRect(origin: .zero, size: size))
        pet.clickThrough = UserDefaults.standard.bool(forKey: clickThroughKey)
        pet.onUninstallRequest = { [weak self] in self?.requestUninstall() }
        let petMenu = NSMenu()
        populateMenu(petMenu, seasonTitle: "选择季节")
        pet.menu = petMenu
        if !pet.wear(initialSeason) {
            guard let fallback = Season.allCases.first(where: { $0 != initialSeason && pet.wear($0) }) else {
                let alert = NSAlert()
                alert.messageText = "无法读取夏目的四季造型"
                alert.informativeText = "请检查应用是否完整，或重新构建夏目桌宠后再打开。"
                alert.runModal()
                NSApp.terminate(nil)
                return
            }
            if PetView.wide(initialSeason) != PetView.wide(fallback) { resizePet(from: initialSeason) }
        }
        if CommandLine.arguments.contains("--show-apple-festival"), pet.season == .summer {
            pet.wearLook(2, remember: false)
        }
        if CommandLine.arguments.contains("--show-water-spirit"), pet.season == .summer {
            pet.wearLook(3, remember: false)
        }
        if CommandLine.arguments.contains("--show-winter-spirit"), pet.season == .winter {
            pet.previewWinterSpirit()
        }
        if CommandLine.arguments.contains("--show-winter-snowball"), pet.season == .winter {
            pet.wearLook(2, remember: false)
        }
        if CommandLine.arguments.contains("--show-winter-walk"), pet.season == .winter {
            pet.wearLook(1, remember: false)
        }
        if CommandLine.arguments.contains("--show-winter-snowman"), pet.season == .winter {
            pet.wearLook(3, remember: false)
        }
        if CommandLine.arguments.contains("--show-winter-pickup"), pet.season == .winter {
            pet.wearLook(0, remember: false)
        }
        if CommandLine.arguments.contains("--show-acorn-swap"), pet.season == .autumn {
            pet.wearLook(0, remember: false)
        }
        if CommandLine.arguments.contains("--show-autumn-book"), pet.season == .autumn {
            pet.wearLook(1, remember: false)
        }
        if CommandLine.arguments.contains("--show-autumn-potato"), pet.season == .autumn {
            pet.wearLook(2, remember: false)
        }
        if CommandLine.arguments.contains("--show-autumn-leaves"), pet.season == .autumn {
            pet.wearLook(3, remember: false)
        }
        window.contentView = pet
        window.orderFrontRegardless()
        if CommandLine.arguments.contains("--show-autumn-sweep"), pet.season == .autumn {
            pet.playSweep()
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "夏目"
        statusItem.button?.toolTip = "夏目桌宠"
        populateMenu(statusMenu, seasonTitle: "四季衣橱")
        if let active = pet.season, active != initialSeason {
            refreshActionMenus(for: active)
            pet.reportVoice("\(initialSeason.title)季造型不可用，暂用\(active.title)季造型。")
        } else {
            refreshOutfit()
        }
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(refreshOutfit),
                                                   name: name, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didWake),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
        statusItem.menu = statusMenu
        updateMicStatus()
        restoreCornerShortcut()
        if pendingVoiceLaunch {
            pendingVoiceLaunch = false
            beginVoice(.command)
        }
    }

    private func addVoiceSettings(to menu: NSMenu) {
        let model = menu.addItem(withTitle: "使用 Paraformer 热词模型", action: #selector(toggleModel), keyEquivalent: "")
        model.target = self
        modelItems.append(model)
        let teach = menu.addItem(withTitle: "教夏目念英文名…", action: #selector(teachName), keyEquivalent: "")
        teach.target = self
        teachingItems.append(teach)
        menu.addItem(withTitle: "给软件或桌面项目取个叫法…", action: #selector(bindAppName), keyEquivalent: "").target = self
    }

    private func updateVoiceMenus() {
        for item in continuousItems { item.isHidden = voiceRequest != nil }
        for item in commandItems {
            item.title = voiceRequest == nil ? "听我说一句" : "现在关麦"
            item.toolTip = voiceRequest == nil ? "说「打开」可切换到连续语音。" : "停止本次聆听并关闭麦克风。"
        }
        for item in modelItems { item.state = useParaformer ? .on : .off }
        for item in teachingItems { item.title = teachingURL == nil ? "教夏目念英文名…" : "取消试读" }
    }

    private func chooseVoiceTarget(startingAt directory: URL) -> URL? {
        NSApp.activate(ignoringOtherApps: true)
        let picker = NSOpenPanel()
        picker.message = "选择一个应用，或桌面上的文件、文件夹、快捷方式"
        picker.directoryURL = directory
        picker.canChooseDirectories = true
        picker.canChooseFiles = true
        picker.resolvesAliases = false
        picker.allowsMultipleSelection = false
        return picker.runModal() == .OK ? picker.url : nil
    }

    @objc private func toggleModel() {
        guard LocalParaformer.installed else {
            pet.reportVoice("这台 Mac 还没有安装 Paraformer。")
            return
        }
        UserDefaults.standard.set(useParaformer, forKey: "preferSystemDictation")
        stopVoice()
    }

    @objc private func teachName() {
        if teachingURL != nil {
            stopVoice()
            return
        }
        stopVoice()
        guard let url = chooseVoiceTarget(startingAt: URL(fileURLWithPath: "/Applications")) else { return }
        guard Bundle(url: url)?.object(forInfoDictionaryKey: "CFBundlePackageType") as? String == "APPL" ||
                url.deletingLastPathComponent().standardizedFileURL.path == DesktopItems.directory.standardizedFileURL.path else {
            pet.reportVoice("请选择应用，或桌面上的项目。")
            return
        }
        beginVoice(.teach(url))
    }

    @objc private func bindAppName() {
        stopVoice()
        guard let url = chooseVoiceTarget(startingAt: DesktopItems.directory) else { return }
        confirmName(lastUnknownName ?? url.deletingPathExtension().lastPathComponent, for: url, spoken: false)
    }

    private func confirmName(_ name: String, for url: URL, spoken: Bool) {
        let alert = NSAlert()
        alert.messageText = spoken ? "记住你对「\(url.lastPathComponent)」的读法？" : "你想怎么称呼「\(url.lastPathComponent)」？"
        if spoken { alert.informativeText = "下面是夏目听到的名字。即使字不同，点「记住」后也能用这个叫法。" }
        let field = NSTextField(string: name)
        field.frame.size = NSSize(width: 260, height: 25)
        alert.accessoryView = field
        alert.addButton(withTitle: "记住")
        alert.addButton(withTitle: "取消")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        if InstalledApps.bind(field.stringValue, to: url) || DesktopItems.bind(field.stringValue, to: url) {
            lastUnknownName = nil
            pet.reportVoice("记住了，叫我打开「\(field.stringValue)」就好。")
        } else { pet.reportVoice("请选择应用或桌面项目，并填一个叫法。") }
    }

    @objc private func suspendVoice() {
        pet.cancelPointerInteraction()
        stopVoice()
    }

    @objc private func didWake() {
        refreshOutfit()
        stopVoice()
        if window.isVisible {
            cornerShortcut = nil
            restoreCornerShortcut()
        }
    }

    @objc private func startContinuousVoice() {
        guard voiceRequest == nil else { return }
        beginVoice(.continuous)
    }

    @objc private func toggleOneShot() {
        if voiceRequest == nil { beginVoice(.command) } else { stopVoice() }
    }

    @objc private func hidePet() {
        pet.cancelPointerInteraction()
        stopVoice()
        pet.haltSpriteWalking()
        cornerShortcut = nil
        window.orderOut(nil)
        statusItem.menu = nil
        statusItem.button?.target = self
        statusItem.button?.action = #selector(showPet)
        updateMicStatus()
    }

    private func updateMicStatus() {
        guard let statusItem, let window else { return }
        pet.voiceBusy = voiceRequest != nil
        let title: String
        switch voiceRequest {
        case .continuous: title = micReady ? "夏目 · 连续聆听中" : "夏目 · 准备中"
        case .command: title = micReady ? "夏目 · 请说" : "夏目 · 准备中"
        case .teach: title = micReady ? "夏目 · 试读" : "夏目 · 准备中"
        case nil: title = window.isVisible ? "夏目" : "召唤夏目"
        }
        statusItem.button?.title = title
        statusItem.button?.toolTip = switch voiceRequest {
        case .some where !micReady: "正在准备语音，可随时点「现在关麦」。"
        case .continuous: "麦克风已开启。说「结束」或点「现在关麦」关闭。"
        case .command: "说完一句自动关麦。单独说「打开」进入连续语音。"
        case .teach: "试读完成后自动关麦。"
        case nil: "夏目麦克风已关闭"
        }
        updateVoiceMenus()
    }

    private func stopVoice() {
        listeningTask?.cancel()
        voiceTimeout?.cancel()
        voiceTimeout = nil
        voiceRequest = nil
        micReady = false
        updateMicStatus()
    }

    private func setVoiceDeadline(_ seconds: Int?) {
        voiceTimeout?.cancel()
        voiceTimeout = nil
        guard let seconds else { return }
        voiceTimeout = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            guard let self, !Task.isCancelled else { return }
            stopVoice()
            pet.reportVoice("这次聆听已结束。")
        }
    }

    private func beginVoice(_ request: VoiceRequest) {
        // A second summon must not downgrade an active conversation.
        guard voiceRequest != request, voiceRequest != .continuous || request != .command else { return }
        let previous = listeningTask
        stopVoice()
        openTask?.cancel()
        voiceRequest = request
        showPet()
        pet.reportVoice("正在准备，请稍等…")
        setVoiceDeadline(45)
        listeningTask = Task { @MainActor [weak self] in
            await previous?.value
            guard let self, !Task.isCancelled else { return }
            do {
                let hints = await Task.detached(priority: .utility) { InstalledApps.hints }.value
                try Task.checkCancellation()
                var lastTurn: VoiceRequest.Turn = .finish
                try await makeListener().listen(hints: hints, useParaformer: useParaformer) { [weak self] in
                    guard let self, voiceRequest == request, !Task.isCancelled else { return }
                    micReady = true
                    updateMicStatus()
                    setVoiceDeadline(request.listeningLimit)
                    switch request {
                    case .teach(let url):
                        pet.reportVoice("试着说「夏目，打开 \(url.deletingPathExtension().lastPathComponent)」。")
                    case .continuous:
                        pet.reportVoice("我在听。说「结束」就关麦。")
                    case .command:
                        pet.reportVoice("请说指令，或说「打开」连续说。")
                    }
                } receive: { [weak self] text, _, _, final in
                    guard let self, !Task.isCancelled, let mode = voiceRequest else { return true }
                    let turn = mode.turn(text, final: final)
                    switch turn {
                    case .wait: break
                    case .reply(let reply): pet.reportVoice(reply)
                    case .startContinuous:
                        voiceRequest = .continuous
                        setVoiceDeadline(nil)
                        updateMicStatus()
                        pet.reportVoice("我在听。说「结束」就关麦。")
                    case .perform(let action) where mode == .continuous:
                        handleCommand(action)
                    case .finish, .teachName, .perform:
                        lastTurn = turn
                        return true
                    }
                    return false
                }
                // Both speech backends have released their capture session here.
                try Task.checkCancellation()
                voiceRequest = nil
                setVoiceDeadline(nil)
                micReady = false
                updateMicStatus()
                switch lastTurn {
                case .finish: pet.reportVoice("好，麦克风已关闭。")
                case .perform(let action): handleCommand(action)
                case .teachName(let heard):
                    guard case .teach(let url) = request else { return }
                    let name: String
                    switch AppUtterance.parse(heard, alreadyAwake: true) {
                    case .open(let n), .locate(let n): name = DesktopItems.splitName(n).target
                    default: name = heard
                    }
                    confirmName(name, for: url, spoken: true)
                default: break
                }
            } catch {
                guard !Task.isCancelled else { return }
                stopVoice()
                let alert = NSAlert()
                alert.messageText = "这次语音未能开启"
                alert.informativeText = error.localizedDescription
                alert.addButton(withTitle: "好")
                if error as? VoiceSummon.Failure == .permission { alert.addButton(withTitle: "打开麦克风设置") }
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertSecondButtonReturn {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
                }
            }
        }
    }

    private func handleCommand(_ action: AppUtterance) {
        if !window.isVisible { showPet() }
        switch action {
        case .wake: pet.reportVoice("我在。")
        case .unrelated: pet.reportVoice("没听清指令，麦克风已关闭。")
        case .move(let corner):
            move(to: corner)
            pet.reportVoice("我到\(corner.rawValue)啦。")
        case .close(let name):
            openTask?.cancel()
            let prior: CloseTarget?
            switch AppUtterance.compact(name) {
            case "它", "这个", "那个", "刚才打开的", "刚才打开", "刚打开的", "刚打开":
                prior = lastOpened ?? .unavailable("想关哪一个？请说软件或文件夹的名字。")
            case "刚才打开的软件", "刚打开的软件", "刚才打开的应用", "刚才的软件":
                prior = lastOpenedApp ?? .unavailable("这次还没帮你打开过软件。请直接说软件名。")
            case "刚才打开的文件夹", "刚打开的文件夹", "刚才的文件夹":
                prior = lastOpenedFolder ?? .unavailable("这次还没帮你打开过文件夹。请直接说文件夹名。")
            default: prior = nil
            }
            openTask = Task { @MainActor [weak self] in
                let target = await Task.detached { prior ?? CloseTarget.resolve(name) }.value
                guard let self, !Task.isCancelled else { return }
                let reply = await Task.detached(priority: .userInitiated) { target.perform() }.value
                if !Task.isCancelled { pet.reportVoice(reply) }
            }
        case .open(let name), .locate(let name):
            openTask?.cancel()
            openTask = Task { @MainActor [weak self] in
                var match = await Task.detached(priority: .userInitiated) { DesktopItems.match(name) }.value
                guard let self, !Task.isCancelled else { return }
                if case .missing = match, case .open = action, !DesktopItems.splitName(name).desktopOnly {
                    let suggestion = await Task.detached(priority: .userInitiated) { InstalledApps.spellingSuggestion(for: name) }.value
                    guard !Task.isCancelled else { return }
                    if let suggestion {
                        let alert = NSAlert()
                        alert.messageText = "你想打开「\(suggestion.title)」吗？"
                        alert.informativeText = "夏目听到的是「\(name)」。确认后，下次听到这个名字也会打开它。"
                        alert.addButton(withTitle: "打开并记住")
                        alert.addButton(withTitle: "取消")
                        NSApp.activate(ignoringOtherApps: true)
                        guard alert.runModal() == .alertFirstButtonReturn, !Task.isCancelled else { return }
                        _ = InstalledApps.bind(name, to: suggestion.url)
                        match = .application(suggestion.url, suggestion.title)
                    }
                }
                switch match {
                case .application(let url, let display):
                    let config = NSWorkspace.OpenConfiguration()
                    config.activates = true
                    config.createsNewApplicationInstance = false
                    do {
                        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: config)
                        if !Task.isCancelled {
                            lastOpenedApp = .application(url, display)
                            lastOpened = lastOpenedApp
                            pet.reportVoice("打开了，\(display)。")
                        }
                    } catch { pet.reportVoice("没能打开「\(display)」，请在访达中检查。") }
                case .desktop(let urls):
                    guard let first = urls.first else { return }
                    if urls.count > 1 {
                        NSWorkspace.shared.activateFileViewerSelecting(urls)
                        pet.reportVoice("有 \(urls.count) 个同名项目，已在访达中选中。")
                    } else if case .locate = action {
                        NSWorkspace.shared.activateFileViewerSelecting([first])
                        pet.reportVoice("在访达里找到「\(first.lastPathComponent)」了。")
                    } else {
                        do {
                            let isAlias = try first.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile == true
                            let target = isAlias ? try URL(resolvingAliasFileAt: first, options: [.withoutUI]) : first
                            _ = try await NSWorkspace.shared.open(target, configuration: .init())
                            if !Task.isCancelled {
                                if let folder = CloseTarget.folderURL(target) {
                                    lastOpenedFolder = .folder(folder)
                                    lastOpened = lastOpenedFolder
                                } else { lastOpened = nil }
                                pet.reportVoice("打开了，\(first.lastPathComponent)。")
                            }
                        } catch {
                            if !Task.isCancelled { pet.reportVoice("没能打开「\(first.lastPathComponent)」。") }
                        }
                    }
                case .unreadable(let reason):
                    let alert = NSAlert()
                    alert.messageText = "夏目无法读取桌面"
                    alert.informativeText = reason + "\n请检查「系统设置 → 隐私与安全 → 文件与文件夹」中的桌面访问权限。"
                    alert.addButton(withTitle: "好")
                    NSApp.activate(ignoringOtherApps: true)
                    alert.runModal()
                case .missing, .duplicateApplications:
                    lastUnknownName = DesktopItems.splitName(name).target
                    let message = if case .duplicateApplications = match { "有同名软件" } else { "没找到「\(name)」" }
                    pet.reportVoice("\(message)，可在「语音设置」里取个叫法。")
                }
            }
        }
    }

    @objc func showPet() {
        guard let window, let statusItem else { return }
        pet.motion.noteInteraction()
        if !NSScreen.screens.contains(where: { $0.visibleFrame.contains(NSPoint(x: window.frame.midX, y: window.frame.midY)) }),
           let screen = NSScreen.main {
            window.setFrameOrigin(NSPoint(x:screen.visibleFrame.maxX-window.frame.width-25,
                                          y:screen.visibleFrame.minY+20))
        }
        window.orderFrontRegardless()
        statusItem.menu = statusMenu
        updateMicStatus()
        restoreCornerShortcut()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let trigger = Bundle.main.url(forResource: "listen-once", withExtension: "natsumevoice"),
              urls.contains(where: { $0.standardizedFileURL == trigger.standardizedFileURL }) else { return }
        if statusItem == nil { pendingVoiceLaunch = true } else { beginVoice(.command) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPet()
        return true
    }

    @objc private func configureVoice() {
        let guide = NSAlert()
        guide.messageText = "用系统语音呼叫夏目"
        guide.informativeText = "按住 Mac 的 Siri 快捷键，说「打开呼叫夏目」。等夏目显示「请说」后，单独说「打开」进入连续语音。说「结束」即可关麦。\n\n若要直接喊「夏目」，可在人声快捷指令中把「夏目」绑定到 Siri 请求「打开呼叫夏目」。启用后，macOS 会持续用麦克风听取唤醒词。"
        guide.addButton(withTitle: "打开人声快捷指令")
        guide.addButton(withTitle: "稍后")
        NSApp.activate(ignoringOtherApps: true)
        if guide.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?VocalShortcuts")!)
        }
    }
    @objc func quit() { NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) { stopVoice(); openTask?.cancel() }
}
#if !VOICE_TEST
@main
enum DesktopPet {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
#endif
#endif
