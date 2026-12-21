import AppKit

protocol SpringRenderer: AnyObject {
    var available: Set<SpriteAction> { get }
    func draw(_ play: SpritePlay, in bounds: CGRect)
    func target(at point: CGPoint, play: SpritePlay, in bounds: CGRect) -> PetMotion.Target
}

extension SpringDrawing: SpringRenderer {
    var available: Set<SpriteAction> { Set(SpriteAction.allCases) }

    func draw(_ play: SpritePlay, in bounds: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        paint(play, in: bounds, context: context)
    }

    func target(at point: CGPoint, play: SpritePlay, in bounds: CGRect) -> PetMotion.Target {
        // Probe the character alone so petals and empty space pass clicks through.
        guard bounds.contains(point), let probe = CGContext(data: nil, width: 1, height: 1,
            bitsPerComponent: 8, bytesPerRow: 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
        else { return .background }
        probe.translateBy(x: 0.5 - point.x, y: 0.5 - point.y)
        paint(play, in: bounds, context: probe, includePetals: false)
        guard let pixel = probe.data, pixel.load(fromByteOffset: 3, as: UInt8.self) > 66 else { return .background }
        let position = point.applying(placement(play, in: bounds).inverted())
        return catArea.contains(position) ? .cat : .natsume
    }
}

final class SpringSprites: SpringRenderer {
    private let atlas: SpringAtlas
    private let tracks: [String:Data]
    private let scratch = SpringAtlas.surface()
    private let stage = SpringAtlas.surface()
    private var painted: (phase:SpritePlay.Phase, action:SpriteAction, time:Double)?
    private let gait: SpringGait
    private let actor: SpringActor
    let available: Set<SpriteAction>

    convenience init?(bundle: Bundle) {
        guard let url = bundle.resourceURL else { return nil }
        self.init(directory:url.appendingPathComponent("SpriteActions"))
    }

    init?(directory: URL) {
        guard let art = SpringAtlas(directory:directory) else { return nil }
        atlas = art
        gait = SpringGait(art)
        actor = SpringActor(art)
        available = Set(art.clips.keys).union([.jumpDown])
        let dir = directory.appendingPathComponent("Tracks")
        let size = (SpringAtlas.width/4+1)*(SpringAtlas.height/4+1)*4
        var maps = [String:Data]()
        for url in (try? FileManager.default.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil)) ?? [] {
            if let data = try? Data(contentsOf:url),data.count == size { maps[url.lastPathComponent] = data }
        }
        tracks = maps
    }

    private func placement(_ play: SpritePlay, _ bounds: CGRect) -> CGAffineTransform {
        let zoom = bounds.width/180
        let scale = 203*zoom/744
        return CGAffineTransform(translationX:bounds.midX,y:bounds.maxY-4*zoom)
            .scaledBy(x:CGFloat(play.facing)*scale,y:scale).translatedBy(x:-217,y:-704)
    }

    func draw(_ play: SpritePlay, in bounds: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        paint(play,in:bounds,context:context)
    }

    func paint(_ play: SpritePlay, in bounds: CGRect, context ctx: CGContext) {
        let sample = play.sample
        ctx.saveGState()
        ctx.clip(to:bounds)
        ctx.concatenate(placement(play,bounds))
        ctx.interpolationQuality = .high

        painted = nil
        if play.resting || play.phase == .walking || play.phase == .jump || play.phase == .gesture {
            // Render all layers at the native cel resolution, then downsample
            // once. This avoids edge shimmer on independently rotating parts.
            stage.saveGState()
            stage.clear(SpringAtlas.cell)
            stage.translateBy(x:0,y:744)
            stage.scaleBy(x:1,y:-1)
            stage.interpolationQuality = .high
            if play.resting {
                actor.rest(play,gait:gait,in:stage)
            } else {
                switch play.action {
                case .headWalk,.sideWalk: actor.walk(play,gait:gait,zoom:bounds.width/180,in:stage)
                case .sideIdle: actor.petCat(play,gait:gait,in:stage)
                case .dango: actor.feed(play,gait:gait,in:stage)
                case .breeze: actor.wind(play,gait:gait,in:stage)
                case .headRead: actor.read(play,gait:gait,in:stage)
                case .jumpDown,.jumpUp: actor.jump(play,gait:gait,in:stage)
                default: break
                }
            }
            painted = (play.phase,play.action,play.elapsed)
            stage.restoreGState()
            if let image = stage.makeImage() { drawImage(image,shift:0,in:ctx) }
        } else if let next = sample.next, let travel = sample.travel,
                  let image = between(sample.frame,next,travel,sample.mix) {
            drawImage(image,shift:0,in:ctx)
        } else {
            let cel = atlas[sample.dominant]
            drawImage(cel.pixels,shift:CGFloat(cel.shift),in:ctx)
        }
        ctx.restoreGState()
    }

    private func between(_ from: SpriteFrame,_ to: SpriteFrame,_ travel: Double,_ opacity: Double) -> CGImage? {
        let forward = tracks[SpriteFrame.trackName(from,to)]
        guard let map = forward ?? tracks[SpriteFrame.trackName(to,from)] else { return nil }
        let reverse = forward == nil
        let a = atlas[reverse ? to : from], b = atlas[reverse ? from : to]
        let t = Float(reverse ? 1-travel : travel)
        let ink: Float = (reverse ? 1-opacity : opacity) >= 0.5 ? 1 : 0
        if t <= 0 { return a.body.makeImage() }
        if t >= 1 { return b.body.makeImage() }
        map.withUnsafeBytes { raw in
            springInbetween(a.data,b.data,scratch.data!.assumingMemoryBound(to:UInt32.self),
                            Int32(SpringAtlas.width),Int32(SpringAtlas.height),
                            raw.bindMemory(to:Int16.self).baseAddress!,t,ink)
        }
        return scratch.makeImage()
    }

    private func drawImage(_ image: CGImage, shift: CGFloat, in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x:shift,y:CGFloat(SpringAtlas.height))
        ctx.scaleBy(x:1,y:-1)
        ctx.draw(image,in:SpringAtlas.cell)
        ctx.restoreGState()
    }

    func target(at point: CGPoint, play: SpritePlay, in bounds: CGRect) -> PetMotion.Target {
        let p = point.applying(placement(play,bounds).inverted())
        let sample = play.sample
        // Inspect the posed silhouette, including moving hands, instead of
        // the now-empty pixels of the original painted walk cycle.
        if let painted, painted.phase == play.phase, painted.action == play.action,
           abs(painted.time-play.elapsed) < 0.06 {
            guard SpringAtlas.cell.contains(p),
                  stage.data!.assumingMemoryBound(to:UInt32.self)[Int(p.y)*SpringAtlas.width+Int(p.x)] >> 24 > 66
            else { return .background }
            if play.phase == .jump, sample.dominant.column < 3 {
                let cut = SpringAtlas.cuts[sample.dominant.column]
                let center = sample.flight ?? cut.center
                let local = CGPoint(x:p.x-center.x+cut.center.x,y:p.y-center.y+cut.center.y)
                return cut.outline.contains(local) && atlas[sample.dominant].containsCat(local) ? .cat : .natsume
            }
            if play.stance == .head || play.phase == .jump {
                return p.y < 148 || (p.x > 273 && p.y < 181) ? .cat : .natsume
            }
            return p.x > 272 && p.y > 520 ? .cat : .natsume
        }
        func hit(_ frame: SpriteFrame) -> PetMotion.Target {
            let image = atlas[frame]
            let local = CGPoint(x:p.x-CGFloat(image.shift),y:p.y)
            if frame.row == .jumpUp && frame.column < 3 {
                let cut = SpringAtlas.cuts[frame.column]
                let cat = sample.flight.map { CGPoint(x:p.x-$0.x+cut.center.x,y:p.y-$0.y+cut.center.y) } ?? local
                if cut.outline.contains(cat) && image.containsCat(cat) { return .cat }
                return !cut.outline.contains(local) && image.contains(local) ? .natsume : .background
            }
            guard image.contains(local) else { return .background }
            if frame.row.stance == .head || frame.row == .jumpUp {
                return local.y < 148 || (local.x > 273 && local.y < 181) ? .cat : .natsume
            }
            let threshold: CGFloat = frame.row == .nap && frame.column >= 2 ? 287 : 272
            return local.x > threshold && local.y > 520 ? .cat : .natsume
        }
        let result = hit(sample.dominant)
        if result == .background, let next = sample.next, (0.25...0.75).contains(sample.mix) {
            return hit(sample.dominant == next ? sample.frame : next)
        }
        return result
    }
}
