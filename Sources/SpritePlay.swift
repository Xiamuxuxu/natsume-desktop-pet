import Foundation

enum SpriteStance { case side, head }

enum SpriteAction: String, CaseIterable {
    case headRead = "head-read", headWalk = "head-walk", sideIdle = "side-idle", sideWalk = "side-walk"
    case jumpUp = "jump-up", jumpDown = "jump-down", nap, breeze, dango

    var title: String {
        switch self {
        case .headRead: "顶猫看书"
        case .headWalk: "顶猫散步"
        case .sideIdle: "脚边互动"
        case .sideWalk: "并肩散步"
        case .jumpUp: "跳上头顶"
        case .jumpDown: "跳下头顶"
        case .nap: "席地打盹"
        case .breeze: "微风拂过"
        case .dango: "投喂团子"
        }
    }

    static let sheets: [(file: String, rows: [Self])] = [
        ("spring-base", [.headRead, .headWalk, .sideIdle, .sideWalk]),
        ("spring-extra", [.jumpUp, .nap, .breeze, .dango])
    ]
    var walks: Bool { self == .headWalk || self == .sideWalk }
    var changesStance: Bool { self == .jumpUp || self == .jumpDown }
    var oneShot: Bool { self == .breeze || self == .dango }
    // A jump starts in its source stance. It only commits on landing.
    var stance: SpriteStance {
        switch self {
        case .headRead, .headWalk, .breeze, .jumpDown: .head
        default: .side
        }
    }
    var destination: SpriteStance {
        switch self {
        case .jumpUp: .head
        case .jumpDown: .side
        default: stance
        }
    }
    static func walk(in stance: SpriteStance) -> Self { stance == .head ? .headWalk : .sideWalk }
}

struct SpriteFrame: Equatable {
    let row: SpriteAction
    let column: Int
    init(_ row: SpriteAction, _ column: Int) {
        self.row = row == .jumpDown ? .jumpUp : row
        self.column = column
    }
    static func neutral(_ stance: SpriteStance) -> Self {
        stance == .side ? Self(.sideIdle, 0) : Self(.jumpUp, 5)
    }
}

struct SpriteSample {
    let frame: SpriteFrame
    var next: SpriteFrame?
    var mix = 0.0
    var travel: Double?
    // The in-flight cat in both source drawings shares one world position.
    var flight: CGPoint?
    var dominant: SpriteFrame { mix >= 0.5 ? next ?? frame : frame }
}

struct SpritePlay {
    enum Phase { case idle, walking, gesture, jump, enteringNap, sleeping, waking, edgePause }
    private struct Intent {
        let action: SpriteAction
        var goal: CGFloat?
    }
    static let walkSpeed = 42.0  // physical display pixels / second
    static let walkFPS = 5.5
    static let walkDuration = 3.0
    static let sleepFPS = 2.2
    static let cooldown = 32.0
    static let edgeDelay = 1.5
    static let bridgeDuration = 0.96
    static let napTransition = 0.90
    // In both strips the free hand reaches furthest forward in column 2
    // and back in column 4. Normalize so a stride is exactly six frame times.
    static let weights = [1.0, 0.78, 1.30, 0.78, 1.30, 1.0]
    static let strideTime = 6.0 / walkFPS
    static let frameTimes = weights.map { $0 * strideTime / weights.reduce(0,+) }
    static let sleepOrder = [3,4,5,4]
    static let rampTime = 0.28

    let available: Set<SpriteAction>
    private(set) var automatic: Bool
    private(set) var phase: Phase = .idle
    private(set) var action: SpriteAction = .sideIdle
    private(set) var stance: SpriteStance = .side
    private(set) var facing = 1
    private(set) var elapsed = 0.0
    private(set) var duration = Double.infinity
    private(set) var speed = 0.0
    private(set) var walked = 0.0
    private(set) var screenScale = 1.0
    private(set) var cooldownUntil: [SpriteAction:TimeInterval]
    private var lastTick: TimeInterval?
    private var lastOrigin: CGFloat?
    private var pending: Intent?
    private var guideX: CGFloat?
    private(set) var previousFrame: SpriteFrame?
    private var recent: [SpriteAction] = []
    private var sequence: [SpriteAction] = []
    private var quiet = false
    private var wakeRequested = false
    private var reverseFacing = 1
    private var brakeTime: Double?
    private var brakeSpeed = 0.0

    init(available: Set<SpriteAction>, automatic: Bool, cooldownUntil: [SpriteAction:TimeInterval] = [:]) {
        self.available = available
        self.automatic = automatic
        self.cooldownUntil = cooldownUntil
        if automatic { duration = .random(in: 2.2...4.2) }
    }

    var resting: Bool { phase == .idle || phase == .edgePause }
    var sitting: Double {
        switch phase {
        case .enteringNap: elapsed / duration
        case .sleeping: 1
        case .waking: 1 - elapsed / duration
        default: 0
        }
    }
    var intendedStance: SpriteStance { phase == .jump ? action.destination : stance }
    func remainingCooldown(_ kind: SpriteAction) -> Double {
        max(0, (cooldownUntil[kind] ?? 0) - (lastTick ?? ProcessInfo.processInfo.systemUptime))
    }

    @discardableResult mutating func request(_ kind: SpriteAction) -> Bool {
        guard available.contains(kind), remainingCooldown(kind) == 0 else { return false }
        if !resting && action == kind && phase != .waking { return false }
        if kind.changesStance && kind.stance != intendedStance { return false }
        enqueue(Intent(action:kind))
        return true
    }

    mutating func guide(to x: CGFloat) {
        let walk = SpriteAction.walk(in:intendedStance)
        guard available.contains(walk) else { return }
        enqueue(Intent(action:walk, goal:x))
    }

    private mutating func enqueue(_ intent: Intent) {
        sequence.removeAll()
        pending = intent
        switch phase {
        case .idle: dispatch()
        case .sleeping: startWake()
        case .enteringNap: wakeRequested = true
        case .walking: startBrake()
        // A pending command may replace the destination, never a bridge,
        // one-shot, wake sequence or compulsory edge pause.
        default: break
        }
    }

    mutating func wake() {
        if pending?.action == .nap { pending = nil }
        if phase == .enteringNap { wakeRequested = true }
        if phase == .sleeping { startWake() }
    }

    mutating func haltWalking() {
        if pending?.action.walks == true { pending = nil }
        lastOrigin = nil
        if phase == .walking { rest(after:sample.dominant) }
    }

    mutating func setAutomatic(_ enabled: Bool) {
        automatic = enabled
        if !enabled {
            sequence.removeAll()
            pending = nil
            if phase == .walking { startBrake() }
        }
        if phase == .idle { duration = enabled ? elapsed + .random(in:2.2...4.2) : .infinity }
    }

    private mutating func enter(_ phase: Phase, for duration: Double, after frame: SpriteFrame? = nil) {
        self.phase = phase
        self.duration = duration
        previousFrame = frame
        elapsed = 0
    }

    private mutating func rest(after frame: SpriteFrame? = nil, edge: Bool = false) {
        speed = 0
        brakeTime = nil
        guideX = nil
        action = stance == .side ? .sideIdle : .headRead
        if edge {
            reverseFacing = -facing
            enter(.edgePause, for:Self.edgeDelay, after:frame)
        } else {
            let pause = sequence.isEmpty ? 2.6...5.0 : 0.58...0.98
            enter(.idle, for:automatic ? .random(in:pause) : .infinity, after:frame)
        }
    }

    private mutating func dispatch() {
        guard phase == .idle, let intent = pending else { return }
        let kind = intent.action
        pending = nil
        guard available.contains(kind), remainingCooldown(kind) == 0 else { return }
        if kind.changesStance || kind.stance != stance {
            let bridge: SpriteAction = stance == .side ? .jumpUp : .jumpDown
            guard available.contains(bridge), !kind.changesStance || kind == bridge else { return }
            if !kind.changesStance { pending = intent }
            action = bridge
            enter(.jump, for:Self.bridgeDuration)
            return
        }
        recent = Array((recent + [kind]).suffix(2))
        action = kind
        let neutral = SpriteFrame.neutral(stance)
        switch kind {
        case .nap:
            wakeRequested = false
            enter(.enteringNap, for:Self.napTransition, after:neutral)
        case .headWalk,.sideWalk:
            guideX = intent.goal
            walked = 0
            speed = 0
            brakeTime = nil
            enter(.walking, for:guideX == nil ? Self.walkDuration : .infinity, after:neutral)
        default:
            let seconds: Double
            switch kind {
            case .headRead: seconds = 5.4
            case .sideIdle: seconds = 2.65
            case .breeze: seconds = 2.35
            default: seconds = 2.55
            }
            enter(.gesture, for:seconds, after:neutral)
        }
    }

    private mutating func choose() {
        let options = SpriteAction.allCases.filter {
            available.contains($0) && !$0.changesStance && remainingCooldown($0) == 0 &&
            ($0.stance == stance || available.contains(stance == .side ? .jumpUp : .jumpDown))
        }
        let fresh = options.filter { !recent.contains($0) && (!$0.walks || !recent.contains(where: \.walks)) }
        // A short scene has an introduction and a response. Recheck the
        // cooldown before every action, including after an edge pause.
        if let next = sequence.first, !fresh.contains(next) { sequence.removeAll() }
        if sequence.isEmpty {
            let scenes: [[SpriteAction]] = [
                [.sideWalk,.sideIdle,.dango], [.sideWalk,.sideIdle],
                [.sideIdle,.dango], [.dango,.nap], [.sideIdle,.nap],
                [.headWalk,.breeze,.headRead], [.headWalk,.headRead],
                [.breeze,.headRead], [.headRead,.nap], [.nap,.sideWalk]
            ]
            let choices = scenes.filter { scene in scene.allSatisfy(fresh.contains) }
            if recent.isEmpty, let opening = choices.first(where: { $0.first == .sideWalk }) {
                sequence = opening
            } else if let scene = choices.randomElement() {
                sequence = scene
            } else if let next = (fresh.isEmpty ? options : fresh).randomElement() {
                sequence = [next]
            }
        }
        guard !sequence.isEmpty else {
            rest()
            return
        }
        pending = Intent(action:sequence.removeFirst())
        dispatch()
    }

    private mutating func startWake() {
        wakeRequested = false
        enter(.waking, for:Self.napTransition, after:sample.dominant)
    }

    private mutating func finish() {
        switch phase {
        case .idle:
            if pending != nil { dispatch() }
            else if automatic { choose() }
        case .jump:
            stance = action.destination
            rest()
            dispatch()
        case .gesture:
            if action.oneShot { cooldownUntil[action] = (lastTick ?? 0) + Self.cooldown }
            rest()
        case .enteringNap:
            // Whole breathing cycles avoid cutting the sleep loop on an inhale.
            let cycles = Int.random(in:5...8)
            enter(.sleeping, for:Double(cycles * Self.sleepOrder.count) / Self.sleepFPS, after:SpriteFrame(.nap,2))
            if wakeRequested { startWake() }
        case .sleeping: startWake()
        case .waking: rest(after:SpriteFrame(.nap,0))
        case .edgePause:
            facing = reverseFacing
            rest()
            dispatch()
        case .walking: rest()
        }
    }

    mutating func tick(at now: TimeInterval, origin: CGFloat, range: ClosedRange<CGFloat>,
                       pixelsPerPoint: CGFloat = 1, interaction: Bool, asleep: Bool, reduced: Bool) -> CGFloat {
        // When launched in a corner, face open space before the first
        // stride. A later arrival at either edge still observes the pause.
        if lastTick == nil && phase == .idle && (range.upperBound-origin)*pixelsPerPoint < Self.walkDuration*Self.walkSpeed
            && origin-range.lowerBound > range.upperBound-origin { facing = -1 }
        let dt = max(0,min(0.1,now - (lastTick ?? now)))
        lastTick = now
        guard !reduced, !interaction else { lastOrigin = nil; return origin }
        // Use the rising edge only. A quiet desktop must not pin the nap forever.
        if asleep && !quiet && automatic && action != .nap && pending == nil {
            request(.nap)
        }
        quiet = asleep
        let scale = max(1,pixelsPerPoint)
        screenScale = scale
        let x = lastOrigin.flatMap { abs($0-origin) <= 0.55 ? $0 : nil } ?? origin
        var position = min(range.upperBound,max(range.lowerBound,x))
        var remaining = dt
        while remaining > 0.0000001 {
            let step = min(remaining, 1.0/120)
            remaining -= step
            if phase == .idle && pending != nil && elapsed >= 0.14 { dispatch() }
            elapsed += step
            if phase == .walking {
                position = advanceWalk(step,position,range,scale)
            } else if elapsed + 1e-9 >= duration {
                let extra = max(0,elapsed-duration)
                finish()
                elapsed += extra
            }
        }
        lastOrigin = phase == .walking ? position : nil
        return position
    }

    private mutating func startBrake() {
        if brakeTime == nil {
            brakeTime = elapsed
            brakeSpeed = speed
        }
    }

    private mutating func advanceWalk(_ dt: Double, _ x: CGFloat, _ range: ClosedRange<CGFloat>,
                                      _ scale: CGFloat) -> CGFloat {
        let goal = guideX.map { min(range.upperBound,max(range.lowerBound,$0)) }
        if let goal, (goal-x)*CGFloat(facing) < 0 && speed == 0 { facing = -facing }
        let boundary = facing > 0 ? range.upperBound : range.lowerBound
        let end = goal ?? boundary
        let distance = abs(end-x)*scale
        let previous = speed
        let top = Self.walkSpeed
        let ramp = Self.rampTime
        func lerp(_ a: Double,_ b: Double,_ t: Double) -> Double {
            let u = max(0,min(t,1))
            return a+(b-a)*u*u*(3-2*u)
        }
        let start = lerp(0,top,elapsed/ramp)
        let stop = lerp(0,top,(duration-elapsed)/ramp)
        // v² = 2 a d. Begin braking before the limit, even for a short guide.
        let limit = sqrt(2 * top * distance / ramp)
        speed = min(start,stop,limit)
        if let brakeTime {
            speed = min(speed,lerp(brakeSpeed,0,(elapsed-brakeTime)/ramp))
        }
        let movement = min(distance,(previous+speed)*0.5*dt)
        walked += movement
        if distance-movement <= 0.005 {
            rest(after:sample.dominant,edge:end == boundary)
            return end
        }
        let result = x+CGFloat(facing)*movement/scale
        if elapsed+1e-9 >= duration || (brakeTime != nil && speed <= 0.00001) {
            rest(after:brakeTime == nil ? nil : sample.dominant)
        }
        return result
    }
}
