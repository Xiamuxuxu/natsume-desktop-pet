// Build with Sources/Rest*.swift, PetWarp.h and PetWarp.o.
// Arguments: the Stroll resource directory and a new movie path.
import AppKit
import AVFoundation

private let width = 1920, height = 1080, fps = 60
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
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 17_000_000,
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

@main enum PreviewRest {
    @MainActor static func main() throws {
        let art=URL(fileURLWithPath:CommandLine.arguments[1])
        let url=URL(fileURLWithPath:CommandLine.arguments[2])
        let scene=RestScene(folder:art)!
        let writer=try Movie(url)
        for tick in 0..<(fps*Int(RestScene.duration)) {
            try autoreleasepool {
                var pixel:CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil,writer.adaptor.pixelBufferPool!,&pixel)
                let b=pixel!
                CVPixelBufferLockBaseAddress(b,[])
                let c=context(width,height,data:CVPixelBufferGetBaseAddress(b),stride:CVPixelBufferGetBytesPerRow(b))
                scene.movie(in:c,at:Double(tick)/Double(fps))
                CVPixelBufferUnlockBaseAddress(b,[])
                try writer.append(tick,buffer:b)
            }
        }
        try writer.finish()
        print("Encoded 600 frames")
    }
}
