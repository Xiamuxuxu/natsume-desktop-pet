// Compile with -O -D SPRING_TRIAL, all Sources/*.swift, PetWarp.h and the two app raster objects.
// Arguments: app bundle, new .mp4 path, optionally --detail or --ending for half speed.
// Exercise the same clock, drawing and alpha sampling as a desktop outfit change.
import AppKit
import AVFoundation

private let detail = CommandLine.arguments.contains("--detail")
private let ending = CommandLine.arguments.contains("--ending")
private let width = 1440, height = detail ? 1080 : 480, fps = 60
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

@main enum PreviewSummer {
    @MainActor static func main() throws {
        let app=Bundle(url:URL(fileURLWithPath:CommandLine.arguments[1]))!
        let actors=(0..<4).map { i -> PetMotion in
            let key="summer-\(i+1)"
            let art=NSImage(contentsOf:app.url(forResource:key,withExtension:"png",subdirectory:"Looks")!)!
            let actor=PetMotion()
            let w=186*art.size.width/art.size.height
            actor.display(art,in:CGRect(x:90-w/2,y:42,width:w,height:186),
                          cat:CatZone.bySeason[.summer]![i],eyePair:EyePair.bySprite[key]!,
                          tailTip:CatZone.tailTipBySprite[key],idleAnimation:IdleAnimation.bySprite[key],
                          summer:SummerSequence(look:i,bundle:app))
            return actor
        }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            print("Skipping movie while Reduce Motion is enabled")
            return
        }
        let url=URL(fileURLWithPath:CommandLine.arguments[2])
        let movie=try Movie(url)
        let start=ProcessInfo.processInfo.systemUptime
        var previous=[Int?](repeating:nil,count:4)
        var repeats=[Int](repeating:0,count:4)
        var runs=repeats, counts=repeats
        var times=[Double]()
        let sampleRate = (detail || ending) ? 2*fps : fps
        let columns = detail ? 2 : 4
        let tileWidth = width/columns, tileHeight = detail ? height/2 : height
        let scale = CGFloat(tileWidth)/PetView.desktopSize.width
        let top:CGFloat = detail ? 36 : 15
        let lead = ending ? 0 : sampleRate*3/4
        // Keep drawing after the action, and align each end to 3.5s in the slow cut.
        let total = ending ? sampleRate*3 : sampleRate*7
        for i in 0..<total {
            try autoreleasepool {
                var pixel:CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil,movie.adaptor.pixelBufferPool!,&pixel)
                let b=pixel!
                CVPixelBufferLockBaseAddress(b,[])
                let step=CVPixelBufferGetBytesPerRow(b)
                let data=CVPixelBufferGetBaseAddress(b)!
                let c=context(width,height,data:data,stride:step)
                c.setFillColor(CGColor(gray:1,alpha:1))
                c.fill(CGRect(x:0,y:0,width:width,height:height))
                c.translateBy(x:0,y:CGFloat(height))
                c.scaleBy(x:1,y:-1)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current=NSGraphicsContext(cgContext:c,flipped:true)
                for (j,actor) in actors.enumerated() {
                    let t=ProcessInfo.processInfo.systemUptime
                    c.saveGState()
                    let x = j%columns*tileWidth, y = j/columns*tileHeight
                    c.translateBy(x:CGFloat(x),y:CGFloat(y))
                    c.clip(to:CGRect(x:0,y:0,width:tileWidth,height:tileHeight))
                    c.scaleBy(x:scale,y:scale)
                    c.translateBy(x:0,y:-top)
                    c.clip(to:CGRect(origin:.zero,size:PetView.desktopSize))
                    if i==lead { actor.inviteCat(at:start+Double(lead)/Double(sampleRate)) }
                    let skip = ending ? Double(actor.summer!.duration)-1.75 : 0
                    actor.animate(at:start+Double(i)/Double(sampleRate)+skip,canGreet:false,allowIdleAction:false)
                    _ = actor.target(at:CGPoint(x:90,y:88))
                    actor.draw()
                    c.restoreGState()
                    guard actor.outfitAge != nil else { continue }
                    times.append((ProcessInfo.processInfo.systemUptime-t)*1000)
                    var hash=Hasher()
                    for line in y..<(y+tileHeight) {
                        hash.combine(bytes:UnsafeRawBufferPointer(start:data.advanced(by:line*step+4*x),count:tileWidth*4))
                    }
                    let value=hash.finalize()
                    counts[j]+=1
                    runs[j]=value==previous[j] ? runs[j]+1 : 0
                    repeats[j]=max(repeats[j],runs[j])
                    previous[j]=value
                }
                NSGraphicsContext.restoreGraphicsState()
                CVPixelBufferUnlockBaseAddress(b,[])
                try movie.append(i,buffer:b)
            }
        }
        try movie.finish()
        times.sort()
        print("Active samples at",sampleRate,"Hz",counts,"longest run of duplicates",repeats)
        print("Median, p95, p99 ms per active actor including hit test",times[times.count/2],times[times.count*95/100],times[times.count*99/100])
        precondition(counts.allSatisfy{$0>200} && repeats.max()!<=1)
    }
}

