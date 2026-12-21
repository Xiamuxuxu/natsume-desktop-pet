import AppKit

/// Each story follows its own media clock. Only summer adds a hold and return.
final class SeasonalStory {
    let kind: MotionFilm
    static func duration(for kind: MotionFilm) -> TimeInterval {
        kind == .watermelon ? StrollClock.duration : Double(kind.frameCount) / Double(kind.frameRate)
    }
    static let (width, height) = MotionFilm.watermelon.size
    // Measured on the transparent render, after supersampling.
    private static let anchor = CGPoint(x: 272, y: 489)
    private static let crown: CGFloat = 16

    // Torso axis, top of hair and grounded sole in Looks/summer-N.png.
    // Exclude the cat, props, sparkles, shadow and transparent PNG margins.
    private static let landmarks: [(x: CGFloat, top: CGFloat, sole: CGFloat, height: CGFloat)] = [
        (320, 6, 1020, 1053), (266, 5, 1004, 1031),
        (189, 77, 477, 480), (130, 11, 487, 496)
    ]

    // Autumn: use the standing figure rather than the edge of the leaf pile.
    private static let autumn: [(x: CGFloat, top: CGFloat, sole: CGFloat, height: CGFloat)] = [
        (145, 12, 438, 488), (142, 20, 455, 488), (137, 20, 455, 488), (329, 31, 449, 488)
    ]
    static func rect(for look: Int, in portrait: CGRect, sweep: Bool) -> CGRect {
        let pose = (sweep ? autumn : landmarks)[look]
        let anchor = sweep ? CGPoint(x: 204, y: 454) : Self.anchor
        let crown = sweep ? 43 : Self.crown
        let unit = portrait.height / pose.height
        let scale = (pose.sole - pose.top) * unit / (anchor.y - crown)
        return CGRect(x: portrait.minX + pose.x * unit - anchor.x * scale,
                      y: portrait.minY + pose.sole * unit - anchor.y * scale,
                      width: CGFloat(width) * scale, height: CGFloat(height) * scale)
    }

    struct Playback {
        let start: TimeInterval
        let kind: MotionFilm
        private(set) var index = 0
        private(set) var opacity: CGFloat

        init(start: TimeInterval, kind: MotionFilm) {
            self.start = start
            self.kind = kind
            opacity = kind == .watermelon ? 0 : 1
        }

        // Use the app's monotonic clock. No delayed callbacks survive a cancel.
        mutating func advance(at now: TimeInterval) -> Bool {
            let duration = SeasonalStory.duration(for: kind)
            guard now < start + duration else { return false }
            let age = max(0, now - start)
            let count = kind.frameCount
            if kind != .watermelon {
                // Show each exposure from its presentation time to the next one.
                index = min(count - 1, Int(age * Double(kind.frameRate) + 1e-7))
                return true
            }
            let t = min(1, age / StrollClock.entrance, (duration - age) / StrollClock.returnDuration)
            opacity = t * t * (3 - 2 * t)
            // Nearest presentation sample keeps display-link jitter around a
            // 60 Hz boundary from alternating between two adjacent frames.
            index = min(count - 1, Int((age * Double(kind.frameRate)).rounded()))
            return true
        }
    }

    private let frames: GuardFrames
    func prepare(_ index: Int) { frames.prepare(index) }
    func stop() { frames.stop() }
    var misses: Int { frames.misses }
    private let hitSpans: Data
    // Summer uses one boundary per row. Autumn has a separate cat span
    // so flying leaves and the pile between the characters pass clicks.
    private let hitStride: Int

    init?(_ kind: MotionFilm, bundle: Bundle = .main) {
        let stride: Int
        switch kind {
        case .watermelon: stride = 2
        case .sweep: stride = 6
        case .winterSpirit: stride = 4
        default: return nil
        }
        guard let film = MotionFrames(kind, bundle: bundle),
              let url = bundle.url(forResource: kind.rawValue,
                                   withExtension: "hit", subdirectory: "Motions"),
              let hits = try? Data(contentsOf: url),
              hits.count == kind.frameCount * kind.size.height * stride,
              let buffer = GuardFrames(film, count: kind.frameCount) else { return nil }
        self.kind = kind
        frames = buffer
        hitStride = stride
        hitSpans = hits
    }

    func target(at point: CGPoint, frame: Int, in rect: CGRect) -> PetMotion.Target {
        guard rect.contains(point) else { return .background }
        let x = Int((point.x - rect.minX) * CGFloat(kind.size.width) / rect.width)
        let y = Int((point.y - rect.minY) * CGFloat(kind.size.height) / rect.height)
        guard (0..<kind.frameCount).contains(frame),
              let pixels = frames.frame(frame),
              pixels.alpha(x: x, y: y) > (kind == .winterSpirit ? 239 : 64) else { return .background }
        let offset = (frame * kind.size.height + y) * hitStride
        func edge(_ i: Int) -> Int {
            Int(hitSpans[offset+i]) + 256 * Int(hitSpans[offset+i+1])
        }
        // The winter cat walks right to left across the boots.
        if kind == .winterSpirit { return x >= edge(0) && x <= edge(2) ? .cat : .natsume }
        if x < edge(0) { return .natsume }
        if hitStride == 2 { return .cat }
        return x >= edge(2) && x <= edge(4) ? .cat : .background
    }

    func draw(_ play: Playback, in rect: CGRect, idle: () -> Void) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        guard play.opacity > 0, let image = frames.frame(play.index)?.image else { idle(); return }
        c.saveGState()
        defer { c.restoreGState() }
        // Add premultiplied contributions in an isolated layer. Where both
        // silhouettes overlap, total alpha stays 1 throughout the handoff.
        if play.opacity < 1 {
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            c.saveGState()
            c.setAlpha(1 - play.opacity)
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            idle()
            c.endTransparencyLayer()
            c.restoreGState()
            c.setBlendMode(.plusLighter)
            c.setAlpha(play.opacity)
        }
        c.translateBy(x: rect.minX, y: rect.maxY)
        c.scaleBy(x: 1, y: -1)
        c.interpolationQuality = .high
        c.draw(image, in: CGRect(origin: .zero, size: rect.size))
        if play.opacity < 1 { c.endTransparencyLayer() }
    }
}

// Only immutable bitmaps leave the decode queue. The lock protects the
// short list of indexes, never a decompression or a Core Graphics draw.
private final class GuardFrames: @unchecked Sendable {
    private let film: MotionFrames
    private let queue = DispatchQueue(label: "local.natsume.story.decode", qos: .userInitiated)
    private let lock = NSLock()
    private var ready = [Int: MotionFrames.Bitmap]()
    private var pending = Set<Int>()
    private var wanted = 0..<0
    private var generation = 0
    private(set) var misses = 0

    private let count: Int
    init?(_ film: MotionFrames, count: Int) {
        self.count = count
        guard let first = film.bitmap(at: 0) else { return nil }
        self.film = film
        ready[0] = first
    }

    func prepare(_ i: Int) {
        let end = min(count, i + 8)
        let requests: (Int, [Int]) = lock.withLock {
            if wanted.contains(i), wanted.upperBound >= min(i + 5, count) {
                return (generation, [])
            }
            wanted = max(0,i - 1)..<end
            ready = ready.filter { wanted.contains($0.key) }
            let need = (i..<end).filter { ready[$0] == nil && pending.insert($0).inserted }
            return (generation, need)
        }
        let ticket = requests.0
        for index in requests.1 {
            queue.async { [weak self] in
                autoreleasepool { self?.decode(index, ticket: ticket) }
            }
        }
    }

    private func decode(_ i: Int, ticket: Int) {
        let needed = lock.withLock {
            ticket == generation && wanted.contains(i) && ready[i] == nil
        }
        let bitmap = needed ? film.bitmap(at: i) : nil
        lock.withLock {
            guard ticket == generation else { return }
            pending.remove(i)
            if wanted.contains(i), let bitmap { ready[i] = bitmap }
        }
    }

    func stop() {
        lock.withLock {
            generation += 1
            wanted = 0..<0
            pending.removeAll()
            ready.removeAll()
        }
    }

    // Retain exact results for a time jump or unpaced programmatic seek.
    // A cache miss never waits for the jobs ahead of it in the queue.
    func frame(_ i: Int) -> MotionFrames.Bitmap? {
        if let hit = lock.withLock({ ready[i] }) { return hit }
        misses += 1
        guard let result = film.bitmap(at: i) else { return nil }
        lock.withLock {
            if wanted.contains(i) { ready[i] = result }
        }
        return result
    }
}
