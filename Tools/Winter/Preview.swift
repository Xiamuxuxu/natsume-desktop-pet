// Render all four bundled films at their native cadence on one snowfield.
import AppKit
import AVFoundation

@main enum WinterPreview {
    enum Failure: Error { case media, encoding }
    static func main() throws {
        let args = CommandLine.arguments
        let bundle = Bundle(url: URL(fileURLWithPath: args[1]))!
        let films = (0..<4).map { MotionFrames(.winterLook($0)!, bundle: bundle)! }
        let width = 1440, height = 488, rate: Int32 = 24
        let url = URL(fileURLWithPath: args[2])
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000, AVVideoExpectedSourceFrameRateKey: rate]])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height])
        writer.add(input)
        guard writer.startWriting() else { throw Failure.encoding }
        writer.startSession(atSourceTime: .zero)
        let space=CGColorSpace(name: CGColorSpace.sRGB)!
        let colors=[CGColor(srgbRed:0.26,green:0.39,blue:0.51,alpha:1),
                    CGColor(srgbRed:0.74,green:0.83,blue:0.89,alpha:1)]
        let sky=CGGradient(colorsSpace:space, colors:colors as CFArray, locations:nil)!
        let rects = [CGRect(x:-18,y:11,width:360,height:480), CGRect(x:333,y:7,width:369,height:492),
                     CGRect(x:706,y:10,width:360,height:480), CGRect(x:1063,y:20,width:360,height:360)]
        for i in 0..<193 {
            try autoreleasepool {
                while !input.isReadyForMoreMediaData {
                    guard writer.status == .writing else {throw Failure.encoding}
                    Thread.sleep(forTimeInterval:0.003)
                }
                var frame: CVPixelBuffer?
                guard let pool=adaptor.pixelBufferPool,
                      CVPixelBufferPoolCreatePixelBuffer(nil,pool,&frame)==kCVReturnSuccess, let frame else {throw Failure.encoding}
                CVPixelBufferLockBaseAddress(frame,[])
                let c=CGContext(data:CVPixelBufferGetBaseAddress(frame),width:width,height:height,
                    bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(frame),space:space,
                    bitmapInfo:CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
                c.drawLinearGradient(sky,start:CGPoint(x:0,y:488),end:.zero,options:[])
                c.setFillColor(CGColor(srgbRed:0.88,green:0.93,blue:0.97,alpha:1))
                c.fillEllipse(in:CGRect(x:-120,y:-108,width:1680,height:184))
                for k in 0..<115 {
                    let f=CGFloat(k), t=CGFloat(i)
                    let x = CGFloat((k*1097)%1440) + 6*sin(f+t*0.024)
                    let y = (CGFloat((k*1531)%504) + 504 - t*(0.45+0.13*CGFloat(k%7))).truncatingRemainder(dividingBy:504)-8
                    let size=CGFloat(k%5+2)
                    c.setFillColor(CGColor(gray:1, alpha:0.22+0.09*CGFloat(k%6)))
                    c.fillEllipse(in:CGRect(x:x,y:y,width:size,height:size))
                }
                c.interpolationQuality = .high
                for j in 0..<4 {
                    guard let img=films[j].image(at:i) else {throw Failure.media}
                    c.draw(img,in:rects[j])
                }
                if i==0 {
                    let png=NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!
                    try png.write(to:url.deletingPathExtension().appendingPathExtension("png"))
                }
                CVPixelBufferUnlockBaseAddress(frame,[])
                guard adaptor.append(frame,withPresentationTime:CMTime(value:Int64(i),timescale:rate)) else { throw Failure.encoding }
            }
        }
        input.markAsFinished()
        let done=DispatchSemaphore(value:0)
        writer.finishWriting { done.signal() }
        done.wait()
        guard writer.status == .completed else {throw Failure.encoding}
    }
}
