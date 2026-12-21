// Build from the project root with the same PetWarp object as the app.
// swiftc -import-objc-header Sources/Raster/PetWarp.h Sources/{EyePair,SpritePlay,SpringPose,SpringStride,SpringCat,SpringPerformance,SpringDrawing,SpringFigure,SpringScene}.swift Tools/PreviewSpring.swift /tmp/natsume-swift-cache/PetWarp.o -o /tmp/preview-spring
// /tmp/preview-spring 夏目桌宠.app/Contents/Resources/Looks/spring-4.png <output-directory>
import AppKit
import AVFoundation
import CoreVideo

struct Take {
    let sprites: SpringDrawing
    var play: SpritePlay
    var origin = 0.0
    let fps: Int
    let width: Int
    let height: Int
    let zoom: Double
    let cues: [Int: SpriteAction]
    let walkOnly: Bool
    var finishedAt: Int?
    var current = 0
    init(_ renderer: SpringDrawing, walkOnly: Bool) {
        self.sprites = renderer
        self.play = SpritePlay(available: Set(SpriteAction.allCases), automatic: false)
        self.walkOnly = walkOnly
        self.fps = 60
        self.width = 960
        self.height = 640
        self.zoom = 2.62
        cues =
            walkOnly
            ? [0: .sideWalk]
            : [18: .sideWalk, 231: .sideIdle, 423: .dango, 615: .headWalk, 892: .breeze, 1070: .headRead, 1432: .nap]
    }
    mutating func next(in ctx: CGContext) {
        if let action = cues[current] { precondition(play.request(action)) }
        origin = play.tick(
            at: Double(current) / Double(fps), origin: origin, range: -1000.0...1000.0, pixelsPerPoint: 2,
            interaction: false, asleep: false, reduced: false)
        ctx.saveGState()
        ctx.translateBy(x: 0, y: CGFloat(height)); ctx.scaleBy(x: 1, y: -1)
        let w = CGFloat(width), h = CGFloat(height)
        ctx.setFillColor(red: 0.79, green: 0.856, blue: 0.89, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let floor = h - 29
        let mid = (walkOnly ? 406.0 : 332.0) + origin * zoom
        ctx.setFillColor(red: 0.18, green: 0.268, blue: 0.32, alpha: 0.12)
        let pose = SpringPerformance(play)
        let scale = SpringPerformance.scale * zoom
        let shadow = (120 + play.sitting * 54) * scale
        ctx.fillEllipse(in: CGRect(x: mid - 38 * scale - shadow, y: floor - 7, width: shadow * 2, height: 14))
        let low = stepInk(240, 900, pose.cat.y)
        if low > 0 {
            ctx.setFillColor(red: 0.18, green: 0.268, blue: 0.32, alpha: 0.12 * low)
            ctx.fillEllipse(
                in: CGRect(x: mid + (pose.cat.x - 265 - 79) * scale, y: floor - 6, width: 158 * scale, height: 12))
        }
        ctx.translateBy(x: mid - 90 * zoom, y: floor - 228 * zoom)
        ctx.scaleBy(x: zoom, y: zoom)
        let bounds = CGRect(x: 0, y: 0, width: 180, height: 232)
        sprites.paint(play, in: bounds, context: ctx)
        ctx.restoreGState()
        if current > 1432 && play.phase == .idle && finishedAt == nil { finishedAt = current + 33 }
        current += 1
    }
}

private enum ExportError: Error { case pngEncoding }

// The same poses drive the video and both sheets. Head actions include
// the time for the upward jump before the requested action can start.
private func exportSheets(_ drawing: SpringDrawing, to folder: URL) throws {
    let bridge = SpritePlay.bridgeDuration
    let walk = (0..<6).map { 0.69 + Double($0) * SpritePlay.strideTime / 6 }
    let times: [SpriteAction: [Double]] = [
        .headRead: [0, 0.78, 1.35, 2.78, 3.54, 5.37], .headWalk: walk,
        .sideIdle: [0, 0.4, 0.84, 1.1, 1.43, 2.6], .sideWalk: walk,
        .jumpUp: [0.08, 0.23, 0.49, 0.68, 0.78, 0.96],
        .nap: [0, 0.48, 0.9, 1.03, 1.48, 1.93],
        .breeze: [0, 0.37, 0.72, 0.97, 1.5, 2.34], .dango: [0, 0.5, 0.9, 1.34, 1.81, 2.53],
    ]
    let cols = 6, scale = 3, width = 180 * cols * scale, height = 232 * 4 * scale
    for (index, sheet) in SpriteAction.sheets.enumerated() {
        guard
            let ctx = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: drawing.space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw ExportError.pngEncoding }
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
        for (row, action) in sheet.rows.enumerated() {
            var play = SpritePlay(available: Set(SpriteAction.allCases), automatic: false)
            var now = 0.0, x = 0.0
            func update() {
                x = play.tick(
                    at: now, origin: x, range: -999...999, pixelsPerPoint: 2, interaction: false, asleep: false,
                    reduced: false)
            }
            update()
            precondition(play.request(action))
            for (col, t) in times[action]!.enumerated() {
                let end = t + (action.stance == .head ? bridge : 0)
                while now < end { now = min(now + 1 / 60, end); update() }
                drawing.paint(play, in: CGRect(x: col * 180, y: row * 232, width: 180, height: 232), context: ctx)
            }
        }
        let url = folder.appendingPathComponent("春装动作-0\(index+1).png")
        guard let output = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil),
            let image = ctx.makeImage()
        else { throw ExportError.pngEncoding }
        CGImageDestinationAddImage(output, image, nil)
        guard CGImageDestinationFinalize(output) else { throw ExportError.pngEncoding }
    }
}

@main struct Export {
    static func main() throws {
        guard CommandLine.arguments.count == 3,
            let sprites = SpringDrawing(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        else {
            print("Expected the prepared spring-4.png followed by an empty output directory")
            exit(1)
        }
        let dir = URL(fileURLWithPath: CommandLine.arguments[2])
        try exportSheets(sprites, to: dir)
        for single in [true, false] {
            var take = Take(sprites, walkOnly: single)
            let mp4URL = dir.appendingPathComponent(single ? "春装散步-全身动作.mp4" : "春装八组动作-连播.mp4")
            let writer = try AVAssetWriter(outputURL: mp4URL, fileType: .mp4)
            let input = AVAssetWriterInput(
                mediaType: .video,
                outputSettings: [
                    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: take.width, AVVideoHeightKey: take.height,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 6600000, AVVideoMaxKeyFrameIntervalKey: 15,
                        AVVideoAllowFrameReorderingKey: false,
                    ],
                ])
            let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: input,
                sourcePixelBufferAttributes: [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferWidthKey as String: take.width, kCVPixelBufferHeightKey as String: take.height,
                    kCVPixelBufferCGImageCompatibilityKey as String: true,
                    kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
                ])
            writer.add(input)
            guard writer.startWriting() else { print("encoder", writer.error as Any); exit(2) }
            writer.startSession(atSourceTime: .zero)
            var last: SpritePlay.Phase?
            for i in 0..<(single ? 180 : 2700) {
                if take.finishedAt == i { print("Finished", i); break }
                while !input.isReadyForMoreMediaData {
                    if writer.status == .failed { print("failed", writer.error as Any); exit(3) }
                    Thread.sleep(forTimeInterval: 0.002)
                }
                autoreleasepool {
                    var out: CVPixelBuffer?
                    let status = CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &out)
                    precondition(status == kCVReturnSuccess)
                    let px = out!
                    CVPixelBufferLockBaseAddress(px, [])
                    let ctx = CGContext(
                        data: CVPixelBufferGetBaseAddress(px), width: take.width, height: take.height,
                        bitsPerComponent: 8,
                        bytesPerRow: CVPixelBufferGetBytesPerRow(px), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                            | CGBitmapInfo.byteOrder32Little.rawValue)!
                    take.next(in: ctx)
                    if take.play.phase != last {
                        print(i, take.play.action.title, take.play.phase, Int(take.origin)); last = take.play.phase
                    }
                    CVPixelBufferUnlockBaseAddress(px, [])
                    if !adaptor.append(px, withPresentationTime: CMTime(value: Int64(i), timescale: 60)) {
                        print("encoding error", writer.error as Any); exit(4)
                    }
                }
            }
            precondition(single || take.finishedAt != nil)
            input.markAsFinished()
            let finish = DispatchSemaphore(value: 0)
            writer.finishWriting { finish.signal() }
            finish.wait()
            print("status", writer.status.rawValue, writer.error as Any)
            precondition(writer.status == .completed)
        }
    }
}
