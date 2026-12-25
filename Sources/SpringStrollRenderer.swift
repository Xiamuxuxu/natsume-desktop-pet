import AppKit
import ImageIO

// The decode queue owns the PNG cache. Publishing an immutable source
// bitmap never requires an AppKit call or a file read on the display link.
private final class StrollSources: @unchecked Sendable {
    private let folder: PetAssetDirectory
    let poses: [StrollPose]
    private let queue = DispatchQueue(label:"local.natsume.stroll.decode",qos:.userInitiated)
    private let lock = NSLock()
    private var cache = [String:CGContext]()
    private var pending = Set<String>()
    private var wanted = Set<String>()
    private var start = -1
    private var misses = 0

    init(_ folder: URL, poses: [StrollPose]) {
        self.folder = PetAssetDirectory(folder)
        self.poses = poses
        prepare(0)
    }

    var waitCount: Int { lock.withLock { misses } }

    func prepare(_ ordinal: Int) {
        if ordinal >= start && ordinal < start+6 && start >= 0 {return}
        start = ordinal
        let end = min(ordinal+20,poses.count)
        let files = poses[max(0,ordinal-3)..<end].map(\.file)
        let needs = lock.withLock { () -> [String] in
            wanted = Set(files)
            cache = cache.filter {wanted.contains($0.key)}
            return files.filter {cache[$0] == nil && pending.insert($0).inserted}
        }
        for file in needs {
            queue.async { [weak self] in
                autoreleasepool { self?.decode(file) }
            }
        }
    }

    private func decode(_ file:String) {
        let desired = lock.withLock { wanted.contains(file) && cache[file] == nil }
        let bitmap = desired ? read(file) : nil
        lock.withLock {
            pending.remove(file)
            if let bitmap, wanted.contains(file) {cache[file]=bitmap}
        }
    }

    func bitmap(_ name:String) -> CGContext? {
        if let hit = lock.withLock({cache[name]}) {return hit}
        // Synchronous scrubbing in the preview tool can outrun prefetch.
        // A real-time run should hit the cache throughout both walks.
        lock.withLock {misses += 1}
        return queue.sync {lock.withLock {cache[name]}}
    }

    private func read(_ name: String) -> CGContext? {
        let url = folder.url.appendingPathComponent(name)
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(source,0,nil),
              image.width == 450 && image.height == 580,
              let bitmap = StrollRenderer.surface() else {return nil}
        bitmap.draw(image,in:CGRect(x:0,y:0,width:450,height:580))
        return bitmap
    }
}

@MainActor final class StrollRenderer {
    private let inputs: StrollSources
    let originalWalk: Bool
    var poses: [StrollPose] { inputs.poses }
    private let flows: NSData
    private let output: CGContext
    private let glance = StrollRenderer.surface()
    private var lastPosition = -1.0
    private var lastImage: NSImage?
    var decodeWaits: Int {inputs.waitCount}

    init?(folder:URL, originalWalk: Bool = false) {
        self.originalWalk = originalWalk
        let poses = originalWalk ? StrollFilm.originalPoses : StrollFilm.poses
        let url = folder.appendingPathComponent(originalWalk ? "Reference047.lzfse" : "Flow.lzfse")
        guard let packed = NSData(contentsOf:url),
              let fields = try? packed.decompressed(using:.lzfse),
              fields.length == (poses.count - 1) * StrollFilm.bytesPerGrid,
              let canvas = Self.surface() else {return nil}
        flows = fields
        inputs = StrollSources(folder, poses: poses)
        output = canvas
    }

    nonisolated static func surface() -> CGContext? {
        CGContext(data:nil,width:450,height:580,bitsPerComponent:8,bytesPerRow:450*4,
                  space:CGColorSpace(name:CGColorSpace.sRGB)!,
                  bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    }

    func reset() {
        lastPosition = -1
        lastImage = nil
        inputs.prepare(0)
    }

    func image(at position:Double) -> NSImage? {
        if position == lastPosition {return lastImage}
        let (ordinal,t) = StrollFilm.sample(position, poses: poses)
        inputs.prepare(ordinal)
        guard let first = inputs.bitmap(poses[ordinal].file),
              let second = inputs.bitmap(poses[ordinal+1].file) else {return nil}
        let grid = flows.bytes + ordinal*StrollFilm.bytesPerGrid
        let turn:Int32
        switch position {
        case 86..<87: turn=2
        case 58..<64: turn=3 // approaching arm crossing the bag
        case 40..<42, 64..<66: turn=4 // far paw passes behind the other
        case 40..<86: turn=1
        default: turn=0
        }
        withExtendedLifetime((first,second,flows)) {
            drawStrollFrame(first.data!.assumingMemoryBound(to:UInt32.self),
                            second.data!.assumingMemoryBound(to:UInt32.self),
                            output.data!.assumingMemoryBound(to:UInt32.self),grid,Float(t),
                            originalWalk ? 0 : turn)
        }
        if !originalWalk, position>40 && position<54, let glance {
            // Let the glance settle over the next footfall. Feet keep the
            // original clock. Transfer only the head, including its hairpin.
            let u=(position-40)/14
            let head=position-1.85*sin(.pi*u)
            let (key,f)=StrollFilm.sample(head)
            if let a=inputs.bitmap(StrollFilm.poses[key].file),
               let b=inputs.bitmap(StrollFilm.poses[key+1].file) {
                let field=flows.bytes+key*StrollFilm.bytesPerGrid
                let canvas=glance.data!.assumingMemoryBound(to:UInt32.self)
                withExtendedLifetime((a,b,glance,flows)) {
                    drawStrollFrame(a.data!.assumingMemoryBound(to:UInt32.self),
                                    b.data!.assumingMemoryBound(to:UInt32.self),
                                    canvas,field,Float(f),1)
                    let height: (Double)->Double = { x in
                        let v=[245.0,244,238,233,231,230,231,234]
                        let i=min(6,Int((x-40)/2))
                        return v[i]+(v[i+1]-v[i])*((x-40)*0.5-Double(i))
                    }
                    followStrollGaze(output.data!.assumingMemoryBound(to:UInt32.self),canvas,
                                     Float(height(position)-height(head)))
                }
            }
        }
        // Centre the planted sole in the 450 px source camera. Both the
        // entrance and the release of the constraint are smooth.
        if !originalWalk, position>=42 && position<86 {
            let anchors:[(Double,Double,Double,Double,Double,Double)] = [
                (42,44,48.4,50.5,67.0,5.92),
                (60,61.5,66,68.5,59.0,5.66),
                (76,78,84,86,74.5,2.85)
            ]
            func eased(_ v:Double)->Double {
                let u=min(1,max(0,v));return u*u*(3-2*u)
            }
            for (a,b,c,e,x,travel) in anchors where position>=a && position<e {
                let u=position-a
                let target=x+travel*u-(a==76 ? 0.115*u*u:0)
                let w=eased((position-a)/(b-a))*eased((e-position)/(e-c))
                plantStrollFoot(output.data!.assumingMemoryBound(to:UInt32.self),Float(target),Float(w))
            }
        }
        guard let cg = output.makeImage() else {return nil}
        let image = NSImage(cgImage:cg,size:.zero)
        lastImage = image
        lastPosition = position
        return image
    }
}

// Opt in for a single local timing trace when testing a release. Only
// relative animation times, distances and the decode-wait count are saved.
final class StrollMeasurement {
    static func requested() -> StrollMeasurement? {
        CommandLine.arguments.contains("--measure-stroll") ? StrollMeasurement() : nil
    }
    private var samples: [(Double,Double,CGFloat,Int)] = []
    func reset() { samples.removeAll(keepingCapacity:true) }
    func record(age:Double,x:CGFloat,waits:Int) {
        samples.append((CACurrentMediaTime(),age,x,waits))
    }
    func finish() -> Bool {
        guard let first = samples.first, let last = samples.last, last.1 > 21 else {return false}
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("natsume-stroll-\(getpid()).csv")
        let data = samples.map { "\($0.0-first.0),\($0.1),\($0.2-first.2),\($0.3)" }.joined(separator:"\n")
        try? data.write(to:url,atomically:true,encoding:.utf8)
        return true
    }
}
