// Save the final frame as the resting portrait for a winter outfit.
import AppKit

@main enum WinterPortrait {
    static func main() throws {
        let args = CommandLine.arguments
        let film: MotionFilm
        if args.contains("--snowman") { film = .snowman }
        else if args.contains("--snowball") { film = .snowball }
        else if args.contains("--walk") { film = .winterWalk }
        else { film = .pickup }
        let (w, h) = film.size
        let source = try FileHandle(forReadingFrom: URL(fileURLWithPath: args[1]))
        let length = w * h * 4
        try source.seek(toOffset: UInt64((film.frameCount - 1) * length))
        guard let rgba = try source.read(upToCount: length), rgba.count == length,
              let provider = CGDataProvider(data: rgba as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                  bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { throw CocoaError(.fileReadCorruptFile) }
        try png.write(to: URL(fileURLWithPath: args[2]), options: .atomic)
    }
}
