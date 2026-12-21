// Run inside a temporary preview bundle containing the app's Resources.
// Takes a fresh output file as its argument. All poses use the app's clock.
import AppKit
import AVFoundation

private let width = 1100, height = 714, fps = 60
private let space = CGColorSpace(name: CGColorSpace.sRGB)!
private let bitmap = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

private func context(_ w: Int, _ h: Int, data: UnsafeMutableRawPointer? = nil, stride: Int? = nil) -> CGContext {
    CGContext(data: data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: stride ?? 4*w,
              space: space, bitmapInfo: bitmap)!
}

private func png(_ c: CGContext, _ url: URL) throws {
    let image = NSBitmapImageRep(cgImage: c.makeImage()!)
    try image.representation(using: .png, properties: [:])!.write(to: url, options: .atomic)
}

private func tint(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((rgb >> 16) & 255)/255, green: CGFloat((rgb >> 8) & 255)/255,
            blue: CGFloat(rgb & 255)/255, alpha: alpha)
}

private final class Movie {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    let adaptor: AVAssetWriterInputPixelBufferAdaptor
    let rate: Int32
    init(_ url: URL) throws {
        rate = Int32(fps)
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 6_000_000,
                                              AVVideoMaxKeyFrameIntervalKey: 60,
                                              AVVideoAllowFrameReorderingKey: false]])
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height, kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error! }
        writer.startSession(atSourceTime: .zero)
    }
    func append(_ i: Int, buffer: CVPixelBuffer) throws {
        while !input.isReadyForMoreMediaData {
            if writer.status == .failed { throw writer.error! }
            Thread.sleep(forTimeInterval: 0.002)
        }
        guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(i), timescale: rate)) else {
            throw writer.error!
        }
    }
    func finish() throws {
        input.markAsFinished()
        let gate = DispatchSemaphore(value: 0)
        writer.finishWriting { gate.signal() }
        gate.wait()
        guard writer.status == .completed else { throw writer.error! }
    }
}

@main enum PreviewStroll {
    @MainActor static func main() throws {
        let destination = URL(fileURLWithPath:CommandLine.arguments[1])
        let clip = SpringStroll()!
        let look = SpringLook.snack
        let motion = PetMotion()
        let bounds = CGRect(x:0,y:0,width:225,height:290)
        let base = ProcessInfo.processInfo.systemUptime + 10
        let image = NSImage(contentsOf:Bundle.main.resourceURL!.appendingPathComponent("Looks/\(look.key).png"))!
        let h = 232.5, w = h*560/929
        let rect = CGRect(x:(225-w)/2,y:285-h,width:w,height:h)
        motion.display(image,in:rect,cat:CatZone.bySeason[.spring]![look.rawValue],
                       eyePair:EyePair.bySprite[look.key]!,tailTip:CatZone.tailTipBySprite[look.key],springLook:look)
        motion.inviteCat(at:base-10)
        for i in 0..<300 { motion.animate(at:base-10+Double(i)/30,canGreet:false,allowIdleAction:false) }
        let c = context(width,height)
        c.setFillColor(gray:1,alpha:1)
        c.fill(CGRect(x:0,y:0,width:width,height:height))
        let background = c.makeImage()!
        let movie = try Movie(destination)
        for i in 0..<(24*fps) {
            if i==fps { clip.play(at:base+1) }
            try autoreleasepool {
                let now = base+Double(i)/Double(fps)
                clip.advance(at:now,reduced:false)
                let x = clip.windowX(origin:295,width:225,range:0...325)
                if !clip.active || clip.returning { motion.animate(at:now,canGreet:false,allowIdleAction:false) }
                var buffer:CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil,movie.adaptor.pixelBufferPool!,&buffer)
                let b=buffer!
                CVPixelBufferLockBaseAddress(b,[])
                let dc = context(width,height,data:CVPixelBufferGetBaseAddress(b),stride:CVPixelBufferGetBytesPerRow(b))
                dc.draw(background,in:CGRect(x:0,y:0,width:width,height:height))
                dc.saveGState()
                dc.translateBy(x:x*2,y:670)
                dc.scaleBy(x:2,y:-2)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current=NSGraphicsContext(cgContext:dc,flipped:true)
                if clip.active { clip.draw(in:bounds) {motion.draw()} }
                else {motion.draw()}
                NSGraphicsContext.restoreGraphicsState()
                dc.restoreGState()
                clip.prepareReturn(in:bounds) {motion.draw()}
                CVPixelBufferUnlockBaseAddress(b,[])
                try movie.append(i,buffer:b)
            }
        }
        try movie.finish()
        print("Exported",24*fps,"frames")
    }
}
