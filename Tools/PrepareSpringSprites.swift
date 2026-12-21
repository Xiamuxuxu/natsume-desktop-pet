import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let input = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let resources = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let output = resources.appendingPathComponent("SpriteActions")
let actions = input.appendingPathComponent("Spring")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let cellWidth = 464, cellHeight = 744, columns = 6
let anchorX = 185.0, floorY = 704.0
let color = CGColorSpace(name: CGColorSpace.sRGB)!

func surface(_ width: Int, _ height: Int) -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
              bytesPerRow: width * 4, space: color,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
}

func read(_ url: URL) throws -> CGImage {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        throw NSError(domain: "SpringSprites", code: 1,
                      userInfo: [NSLocalizedDescriptionKey: "无法读取精灵图 \(url.lastPathComponent)"])
    }
    return image
}

func save(_ image: CGImage, name: String) throws {
    let data = NSMutableData()
    let writer = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(writer, image, nil)
    guard CGImageDestinationFinalize(writer) else { throw CocoaError(.fileWriteUnknown) }
    try (data as Data).write(to: output.appendingPathComponent(name + ".png"), options: .atomic)
}

func keyBackdrop(in frame: CGContext) {
    let w = frame.width, h = frame.height
    let bytes = frame.data!.assumingMemoryBound(to: UInt8.self)
    let border = stride(from: 4, to: w - 4, by: 4).flatMap { x in
        [3 * w + x, (h - 4) * w + x]
    }
    let opaqueBorder = border.filter { bytes[$0 * 4 + 3] > 245 }
    guard opaqueBorder.count * 2 >= border.count else { return }
    let backdrop = (0..<3).map { channel in
        let values = opaqueBorder.map { Int(bytes[$0 * 4 + channel]) }.sorted()
        return values[values.count / 2]
    }
    let solid = 28.0, feather = 18.0
    let outer = Int((solid + feather) * (solid + feather))
    var candidates = [UInt16](repeating: .max, count: w * h)
    for index in candidates.indices {
        let i = index * 4
        let r = Int(bytes[i]) - backdrop[0], g = Int(bytes[i+1]) - backdrop[1], b = Int(bytes[i+2]) - backdrop[2]
        let distance = r*r + g*g + b*b
        if distance < outer { candidates[index] = UInt16(distance) }
    }
    // Flood only the background connected to each frame edge. Keep gray fur
    // and any shaded clothing enclosed by the character's original outline.
    var queue = [Int]()
    func push(_ index: Int) {
        let distance = candidates[index]
        guard distance != .max else { return }
        candidates[index] = .max
        queue.append(index)
        let alpha = max(0, min(1, (sqrt(Double(distance)) - solid) / feather))
        let p = index * 4
        for channel in 0..<3 {
            let value = Double(bytes[p + channel]) - (1 - alpha) * Double(backdrop[channel])
            bytes[p + channel] = UInt8(max(0, min(alpha * 255, value)).rounded())
        }
        bytes[p + 3] = UInt8((Double(bytes[p + 3]) * alpha).rounded())
    }
    for x in 0..<w { push(x); push((h - 1) * w + x) }
    for y in 0..<h { push(y * w); push(y * w + w - 1) }
    var next = 0
    while next < queue.count {
        let i = queue[next], x = i % w, y = i / w
        next += 1
        if x > 0 { push(i - 1) }
        if x + 1 < w { push(i + 1) }
        if y > 0 { push(i - w) }
        if y + 1 < h { push(i + w) }
    }
}

func registration(in frame: CGContext) -> (body: Double, ground: Double) {
    let w = frame.width, h = frame.height
    let bytes = frame.data!.assumingMemoryBound(to: UInt8.self)
    var green = [Int](repeating: 0, count: w)
    for y in (h * 38 / 100)..<(h * 80 / 100) {
        for x in (w / 13)..<(w * 78 / 100) {
            let i = (y * w + x) * 4
            let r = Int(bytes[i]), g = Int(bytes[i+1]), b = Int(bytes[i+2])
            if bytes[i+3] > 224 && g > r + 2 && g > b + 13 && g > 90 { green[x] += 1 }
        }
    }
    let pixels = green.reduce(0, +)
    var body = w * 44 / 100
    if pixels > 20 {
        var count = 0
        for (x, amount) in green.enumerated() {
            count += amount
            if count >= pixels / 2 { body = x; break }
        }
    }
    var ground = h * 94 / 100
    let left = max(0, body - w / 5), right = min(w, body + w / 4)
    var sole = [Int](repeating: 0, count: h)
    for row in (h * 75 / 100)..<h {
        for x in left..<right {
            let i = (row * w + x) * 4
            if bytes[i+3] > 170 && Int(bytes[i]) > Int(bytes[i+2]) + 11 { sole[row] += 1 }
        }
    }
    if let baseline = sole.lastIndex(where: { $0 >= max(7, w / 38) }) { ground = baseline + 1 }
    return (Double(body), Double(ground))
}

func pack(_ rows: [String], into name: String) throws {
    let result = surface(cellWidth * columns, cellHeight * rows.count)
    result.interpolationQuality = .high
    for (row, action) in rows.enumerated() {
        let url = action == "jump-up" ? input.appendingPathComponent("spring-cat-hop-spritesheet.png")
            : actions.appendingPathComponent(action + ".png")
        let strip = try read(url)
        guard strip.width >= columns * 72, strip.height >= 120 else { throw CocoaError(.fileReadCorruptFile) }
        for col in 0..<columns {
            let x = col * strip.width / columns
            let width = (col + 1) * strip.width / columns - x
            let crop = strip.cropping(to: CGRect(x: x, y: 0, width: width, height: strip.height))!
            let frame = surface(width, strip.height)
            frame.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: strip.height))
            keyBackdrop(in: frame)
            let guide = registration(in: frame)
            let scale = 724.0 / Double(strip.height)
            let cell = CGRect(x: col * cellWidth, y: (rows.count - 1 - row) * cellHeight,
                              width: cellWidth, height: cellHeight)
            let placement = CGRect(x: cell.minX + anchorX - guide.body * scale,
                                   y: cell.maxY - floorY - (Double(strip.height) - guide.ground) * scale,
                                   width: Double(width) * scale, height: Double(strip.height) * scale)
            result.saveGState()
            result.clip(to: cell)
            result.draw(frame.makeImage()!, in: placement)
            result.restoreGState()
        }
    }
    try save(result.makeImage()!, name: name)
}

try pack(["head-read", "head-walk", "side-idle", "side-walk"], into: "spring-base")
try pack(["jump-up", "nap", "breeze", "dango"], into: "spring-extra")
