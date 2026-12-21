// Pass a fresh preview folder containing original/Prefix/*.png,
// followed by the built app’s Contents/Resources/Stroll directory.
import AppKit
import AVFoundation

private let width = 1280, height = 720, fps = 60
private let space = CGColorSpace(name: CGColorSpace.sRGB)!
private let bitmap = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

private func context(_ w: Int, _ h: Int, data: UnsafeMutableRawPointer? = nil, stride: Int? = nil) -> CGContext {
    CGContext(data: data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: stride ?? 4*w,
              space: space, bitmapInfo: bitmap)!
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
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 9_000_000,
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

@main enum WalkOnly {
    @MainActor static func main() throws {
        let dest=URL(fileURLWithPath:CommandLine.arguments[1])
        let film=StrollRenderer(folder:URL(fileURLWithPath:CommandLine.arguments[2]))!
        let writer=try Movie(dest.appendingPathComponent("white.mp4"))
        let turn=try Movie(dest.appendingPathComponent("turn.mp4"))
        var last = -1
        var first:CGImage?
        for i in 0..<600 {
            try autoreleasepool {
                let n=i*24/60
                let frame:CGImage
                if n<190 {
                    if last != n {
                        let url=dest.appendingPathComponent(String(format:"original/Prefix/%03d.png",n))
                        let source=CGImageSourceCreateWithURL(url as CFURL,nil)!
                        first=CGImageSourceCreateImageAtIndex(source,0,nil)!
                        last=n
                    }
                    frame=first!
                } else {
                    let u=Double(i-475)/124
                    let v=40+46*u
                    frame=film.image(at:v)!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
                }
                var buffer:CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil,writer.adaptor.pixelBufferPool!,&buffer)
                let b=buffer!
                CVPixelBufferLockBaseAddress(b,[])
                let c=context(width,height,data:CVPixelBufferGetBaseAddress(b),stride:CVPixelBufferGetBytesPerRow(b))
                c.setFillColor(gray:1,alpha:1)
                c.fill(CGRect(x:0,y:0,width:width,height:height))
                c.interpolationQuality = .high
                // Keep the source framing, with the camera following the pair.
                let scale=1.64
                c.draw(frame,in:CGRect(x:640-225*scale,y:47-13*scale,width:450*scale,height:580*scale))
                CVPixelBufferUnlockBaseAddress(b,[])
                try writer.append(i,buffer:b)
                if i>=360 {try turn.append(i-360,buffer:b)}
            }
        }
        try writer.finish()
        try turn.finish()
    }
}
