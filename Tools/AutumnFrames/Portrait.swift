import AppKit

// Write the idle portrait from the first premultiplied desktop frame.
// When requested, also flatten the whole stream on white for the MP4 preview.
let args = CommandLine.arguments
let source = try FileHandle(forReadingFrom: URL(fileURLWithPath: args[1]))
let white = args.contains("--white")
let film: MotionFilm
if args.contains("--sweep") { film = .sweep }
else if args.contains("--leaves") { film = .leaves }
else if args.contains("--potato") { film = .potato }
else if args.contains("--book") { film = .book }
else { film = .acorn }
let (width, height) = film.size
let stride = width * 4
let raster = CGContext(data:nil, width:width, height:height, bitsPerComponent:8, bytesPerRow:stride,
                       space:CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
let bytes = raster.data!.assumingMemoryBound(to:UInt8.self)
for frame in 0..<(white ? film.frameCount : 1) {
    try autoreleasepool {
        guard let data = try source.read(upToCount: stride * height), data.count == stride * height
        else { throw CocoaError(.fileReadCorruptFile) }
        data.copyBytes(to:bytes, count:data.count)
        if frame == 0 {
            let png = NSBitmapImageRep(cgImage:raster.makeImage()!).representation(using:.png, properties:[:])!
            try png.write(to: URL(fileURLWithPath:args[2]), options:.atomic)
        }
        if white {
            for i in Swift.stride(from:0,to:data.count,by:4) {
                let a = 255 - bytes[i+3]
                for c in 0...2 { bytes[i+c] += a }
                bytes[i+3] = 255
            }
            guard fwrite(bytes,data.count,1,stdout)==1 else { throw CocoaError(.fileWriteUnknown) }
        }
    }
}
