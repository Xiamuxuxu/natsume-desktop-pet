import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Split the free-floating artwork from the original transparent sheets at build time.
// Keep the character canvas the same size so its eye, cat and mouse coordinates still align.
let resources = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let looks = resources.appendingPathComponent("Looks")
let scenery = resources.appendingPathComponent("Scenery")
try FileManager.default.createDirectory(at: scenery, withIntermediateDirectories: true)
let cats = resources.appendingPathComponent("Cats")
try FileManager.default.createDirectory(at: cats, withIntermediateDirectories: true)
let motions = resources.appendingPathComponent("Motions")
try FileManager.default.createDirectory(at: motions, withIntermediateDirectories: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func surface(_ width: Int, _ height: Int) -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
}
func write(_ context: CGContext, to destination: URL) throws {
    let data = NSMutableData()
    let writer = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(writer, context.makeImage()!, nil)
    guard CGImageDestinationFinalize(writer) else { throw CocoaError(.fileWriteUnknown) }
    try (data as Data).write(to: destination, options: .atomic)
}

// One example of each shape, identified by its top-left bounds in the master artwork.
let samples = ["spring-2:13:1002": "petal", "spring-4:387:314": "blossom"]
var exported = Set<String>()
// All summer, autumn and winter portraits already contain their own scenery.
for season in ["spring"] {
    for look in 1...4 {
        let name = "\(season)-\(look)"
        let url = looks.appendingPathComponent(name + ".png")
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        let width = image.width, height = image.height
        let base = surface(width, height)
        base.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let bytes = base.data!.assumingMemoryBound(to: UInt8.self)
        let pixels = base.data!.assumingMemoryBound(to: UInt32.self)
        var seen = [Bool](repeating: false, count: width * height)
        var component = [Int]()
        var changed = false
        for start in seen.indices where !seen[start] && bytes[start * 4 + 3] != 0 {
            component.removeAll(keepingCapacity: true)
            component.append(start)
            seen[start] = true
            var left = start % width, right = left, top = start / width, bottom = top
            var cursor = 0
            while cursor < component.count {
                let index = component[cursor]
                cursor += 1
                let x = index % width, y = index / width
                left = min(left, x); right = max(right, x)
                top = min(top, y); bottom = max(bottom, y)
                for row in max(0, y - 1)...min(height - 1, y + 1) {
                    for col in max(0, x - 1)...min(width - 1, x + 1) {
                        let next = row * width + col
                        if !seen[next] && bytes[next * 4 + 3] != 0 {
                            seen[next] = true
                            component.append(next)
                        }
                    }
                }
            }
            let w = right - left + 1, h = bottom - top + 1
            let key = "\(name):\(left):\(top)"
            // The snow cat, breath clouds, food, and accessories remain part of their scene.
            guard w <= 125, h <= 85, component.count >= 40 else { continue }
            if let motif = samples[key] {
                let tile = surface(w, h)
                let output = tile.data!.assumingMemoryBound(to: UInt32.self)
                for i in component { output[(i / width - top) * w + i % width - left] = pixels[i] }
                try write(tile, to: scenery.appendingPathComponent(motif + ".png"))
                exported.insert(motif)
            }
            for i in component { pixels[i] = 0 }
            changed = true
        }
        if changed {
            try write(base, to: url)
        }
    }
}
precondition(exported == Set(samples.values), "季节素材与当前原画不匹配")
