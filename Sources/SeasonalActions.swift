import Foundation

extension Season {
    // Indices match Looks/<season>-1.png through -4.png.
    var lookTitles: [String] {
        switch self {
        case .spring: SpringLook.allCases.map(\.title)
        case .summer: ["摇扇乘凉", "一起吃西瓜", "苹果糖与烟花", "掌心逗小妖怪"]
        case .autumn: ["橡果换烤薯", "抱书看猫咪", "烤红薯与枫叶", "猫咪追枫叶"]
        case .winter: ["抱猫取暖", "冬夜散步", "雪球大战", "一起堆雪猫"]
        }
    }
}

/// One shuffle per round. A new wardrobe gets a fresh queue and deadline.
struct SeasonalActions {
    enum Action: Equatable {
        case look(Int)
        case stroll
        case watermelonGuard
        case sweep
        case winterSpirit
    }

    let choices: [Action]
    private var remaining: [Action] = []
    private var last: Action?
    private(set) var due: TimeInterval?
    private(set) var immediate = false
    private static let pauses = [30...90, 120...300, 360...720, 900...1800]
    private var previousPause: Int?
    private(set) var watermelonReadyAt: TimeInterval
    private(set) var sweepReadyAt: TimeInterval
    private(set) var spiritReadyAt: TimeInterval
    static let storyCooldown: TimeInterval = 120

    init(season: Season, hasStroll: Bool, hasWatermelon: Bool = true, hasSweep: Bool = true,
         hasSpirit: Bool = true, watermelonReadyAt: TimeInterval = 0,
         sweepReadyAt: TimeInterval = 0, spiritReadyAt: TimeInterval = 0) {
        var actions = season.lookTitles.indices.map(Action.look)
        if season == .spring && hasStroll { actions.append(.stroll) }
        if season == .summer && hasWatermelon { actions.append(.watermelonGuard) }
        if season == .autumn && hasSweep { actions.append(.sweep) }
        if season == .winter && hasSpirit { actions.append(.winterSpirit) }
        self.spiritReadyAt = spiritReadyAt
        self.watermelonReadyAt = watermelonReadyAt
        self.sweepReadyAt = sweepReadyAt
        choices = actions
    }

    mutating func requestFirstAction() {
        due = nil
        immediate = true
    }

    mutating func resetTimer() {
        due = nil
        immediate = false
    }

    private mutating func schedule(after now: TimeInterval) {
        // Only schedule a pause after playback, never before the first action.
        // Separate ranges keep consecutive waits noticeably different.
        let band = Self.pauses.indices.filter { $0 != previousPause }.randomElement()!
        previousPause = band
        due = now + TimeInterval(Int.random(in: Self.pauses[band]))
    }

    mutating func advance(at now: TimeInterval, enabled: Bool, ready: Bool) -> Action? {
        guard enabled else { resetTimer(); return nil }
        if immediate { return ready ? draw(at: now) : nil }
        if due == nil { schedule(after: now) }
        guard ready, let due, now >= due else { return nil }
        return draw(at: now)
    }

    mutating func record(_ action: Action, at now: TimeInterval) {
        if action == .watermelonGuard {
            watermelonReadyAt = now + SeasonalStory.duration(for: .watermelon) + Self.storyCooldown
        } else if action == .sweep {
            sweepReadyAt = now + SeasonalStory.duration(for: .sweep) + Self.storyCooldown
        } else if action == .winterSpirit {
            spiritReadyAt = now + SeasonalStory.duration(for: .winterSpirit) + Self.storyCooldown
        }
        remaining.removeAll { $0 == action }
        last = action
        resetTimer()
    }

    mutating func draw(at now: TimeInterval) -> Action {
        // Give the story one slot per round. A burst of manual random draws
        // may consume every other slot while the story is still cooling down.
        let blocked = choices.first { action in
            switch action {
            case .sweep: now < sweepReadyAt
            case .watermelonGuard: now < watermelonReadyAt
            case .winterSpirit: now < spiritReadyAt
            default: false
            }
        }
        if remaining.isEmpty || (remaining.count == 1 && remaining.first == blocked) {
            remaining = choices.shuffled()
        }
        let previous = last
        let action = remaining.last { $0 != previous && $0 != blocked }!
        record(action, at: now)
        return action
    }
}

/// Render a temporary look without changing the saved outfit, its sleep
/// clock, or the cat's position on the original portrait.
final class SeasonalPortrait {
    let motion: PetMotion
    let look: Int
    private let start, duration: TimeInterval
    private static let fade: TimeInterval = 0.55
    private(set) var opacity: CGFloat = 0

    init?(motion: PetMotion, look: Int, at now: TimeInterval) {
        guard let length = motion.beginSeasonalAction(at: now) else { return nil }
        self.motion = motion
        self.look = look
        start = now
        duration = Self.fade * 2 + length + .random(in: 1.5...5)
    }

    func advance(at now: TimeInterval) -> Bool {
        let age = max(0, now - start)
        guard age < duration else { return false }
        let t = min(1, min(age, duration - age) / Self.fade)
        opacity = t * t * (3 - 2 * t)
        motion.animate(at: max(start, now - Self.fade), canGreet: false, allowIdleAction: false)
        return true
    }
}
