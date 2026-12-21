import AppKit
import Compression

enum MotionFilm: String {
    case apple = "AppleFestival"
    case water = "WaterSpirit"
    case watermelon = "WatermelonGuard"
    case sweep = "AutumnSweep"
    case winterSpirit = "WinterSpirit"
    case pickup = "WinterPickup"
    case winterWalk = "WinterWalk"
    case snowball = "WinterSnowball"
    case snowman = "WinterSnowman"
    case acorn = "AcornSwap"
    case book = "AutumnBook"
    case potato = "AutumnPotato"
    case leaves = "AutumnLeaves"

    static func winterLook(_ index: Int) -> MotionFilm? {
        switch index {
        case 0: .pickup
        case 1: .winterWalk
        case 2: .snowball
        case 3: .snowman
        default: nil
        }
    }

    var isWinterLook: Bool { self == .pickup || self == .winterWalk || self == .snowball || self == .snowman }

    static func autumnLook(_ index: Int) -> MotionFilm? {
        switch index {
        case 0: .acorn
        case 1: .book
        case 2: .potato
        case 3: .leaves
        default: nil
        }
    }

    var frameCount: Int {
        switch self {
        case .apple: 360
        case .water: 600
        case .watermelon: 1026
        case .sweep: 121
        case .winterSpirit: 217
        case .pickup, .winterWalk, .snowball, .snowman: 193
        case .acorn: 648
        case .book, .potato, .leaves: 528
        }
    }
    var frameRate: Int { self == .sweep || self == .winterSpirit || isWinterLook ? 24 : MotionFrames.fps }
    var duration: Float { Float(frameCount) / Float(frameRate) }
    var size: (width: Int, height: Int) {
        switch self {
        case .apple: (456,480)
        case .water: (400,496)
        case .watermelon, .sweep: (912,512)
        case .acorn, .book, .potato: (400,488)
        case .leaves: (512,488)
        case .pickup, .winterWalk, .snowball, .winterSpirit: (360,480)
        case .snowman: (360,360)
        }
    }
}

/// Seekable premultiplied RGBA. Drawing and hit testing share a single
/// decoded frame, even for the full 1026-frame summer story.
final class MotionFrames {
    static let fps = 60
    private let frameRate: Int
    private let frames: Data
    private let offsets: [Int]
    private let size: (width: Int, height: Int)
    private let raster: CGContext
    private let wrapsToPortrait: Bool
    private let catSpans: Data?
    private(set) var current = 0
    private var cached: CGImage?

    init?(_ film: MotionFilm, bundle: Bundle = .main) {
        let count = film.frameCount
        let (width,height) = film.size
        guard let url = bundle.url(forResource: film.rawValue, withExtension: "lzfse", subdirectory: "Motions"),
              let data = try? Data(contentsOf: url, options: .alwaysMapped),
              data.count >= (count + 5) * 4 else { return nil }
        let index = data.withUnsafeBytes { bytes in
            (0..<(count + 5)).map {
                Int(UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: $0*4, as: UInt32.self)))
            }
        }
        let table = Array(index.dropFirst(4))
        guard index.prefix(4).elementsEqual([width,height,count,film.frameRate]),
              table.first == index.count * 4, table.last == data.count,
              zip(table,table.dropFirst()).allSatisfy({ $0 < $1 }),
              let surface = CGContext(data: nil, width: width, height: height,
                 bitsPerComponent: 8, bytesPerRow: width * 4,
                 space: CGColorSpace(name: CGColorSpace.sRGB)!,
                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
        else { return nil }
        if film.isWinterLook {
            guard let hitURL = bundle.url(forResource: film.rawValue, withExtension: "hit", subdirectory: "Motions"),
                  let hits = try? Data(contentsOf: hitURL), hits.count == count * height * 4 else { return nil }
            catSpans = hits
            // Winter films use the closing pose as the resting portrait.
            current = count - 1
        } else {
            catSpans = nil
        }
        frameRate = film.frameRate
        frames = data
        offsets = table
        self.size = film.size
        raster = surface
        wrapsToPortrait = [.water, .acorn, .book, .potato, .leaves].contains(film)
    }

    // Each prefetched frame owns its pixels. This path only reads the
    // mapped stream and offsets, leaving the single-frame player untouched.
    struct Bitmap {
        fileprivate let surface: CGContext
        let image: CGImage
        func alpha(x: Int, y: Int) -> UInt8 {
            guard (0..<image.width).contains(x), (0..<image.height).contains(y),
                  let bytes = surface.data else { return 0 }
            return bytes.load(fromByteOffset: y * surface.bytesPerRow + 4*x + 3, as: UInt8.self)
        }
    }

    func bitmap(at i: Int) -> Bitmap? {
        let (w,h) = size
        guard let surface = CGContext(data: nil, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
              let image = decode(i, into: surface) else { return nil }
        return Bitmap(surface: surface, image: image)
    }

    private func decode(_ i: Int, into surface: CGContext) -> CGImage? {
        guard i >= 0, i < offsets.count - 1 else { return nil }
        let length = surface.bytesPerRow * surface.height
        let decoded = frames.withUnsafeBytes { bytes in
            compression_decode_buffer(surface.data!.assumingMemoryBound(to: UInt8.self), length,
                bytes.baseAddress!.advanced(by: offsets[i]).assumingMemoryBound(to: UInt8.self),
                offsets[i+1]-offsets[i], nil, COMPRESSION_LZFSE)
        }
        return decoded == length ? surface.makeImage() : nil
    }

    func image(at i: Int) -> CGImage? {
        guard i >= 0, i < offsets.count - 1 else { return nil }
        if i == current, let cached { return cached }
        cached = nil
        guard let frame = decode(i, into: raster) else { return nil }
        current = i
        cached = frame
        return frame
    }

    func alpha(x: Int, y: Int, frame: Int) -> UInt8 {
        guard (0..<raster.width).contains(x), (0..<raster.height).contains(y),
              image(at: frame) != nil, let bytes = raster.data else { return 0 }
        return bytes.load(fromByteOffset: y * raster.bytesPerRow + 4*x + 3, as: UInt8.self)
    }

    // Each row stores the moving cat's left and right edges, in source pixels.
    func catContains(x: Int, y: Int) -> Bool {
        guard let hits = catSpans, (0..<size.height).contains(y) else { return false }
        let i = (current * size.height + y) * 4
        let left = Int(hits[i]) + 256 * Int(hits[i+1])
        let right = Int(hits[i+2]) + 256 * Int(hits[i+3])
        return x >= left && x <= right
    }

    func update(at age: Float?, in destination: CGContext, padding: Int) {
        let count = offsets.count - 1
        let frame = max(0, (age ?? 0) * Float(frameRate))
        // The water spirit and autumn clips use frame zero as their
        // idle portrait. Round to the closest frame on both sides of the seam.
        let i: Int
        if catSpans != nil {
            i = age == nil ? count - 1 : min(Int(frame + 0.00002), count - 1)
        } else {
            i = wrapsToPortrait ? min(Int(frame.rounded()), count) % count
                                : min(Int(frame), count - 1)
        }
        guard i != current, let frame = image(at: i) else { return }
        // Replacing alpha clears the previous positions of the trails and paws.
        destination.saveGState()
        destination.setBlendMode(.copy)
        destination.draw(frame, in: CGRect(x: padding, y: padding,
            width: destination.width - 2*padding, height: destination.height - 2*padding))
        destination.restoreGState()
    }
}
