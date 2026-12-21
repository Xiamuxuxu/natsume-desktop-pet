// Compile with Sources/MotionFrames.swift. Export the exact bundled pixels,
// before the portrait cross-fades, as a standalone HEVC-with-alpha movie.
import AVFoundation
import AppKit

@main enum ExportTransparent {
    enum Failure: Error { case arguments, film, writer, frame(Int), verification(Int) }

    static func main() throws {
        let args = CommandLine.arguments
        let optionsByName: [String:MotionFilm] = ["--spirit":.winterSpirit, "--snowball":.snowball, "--walk":.winterWalk, "--snowman":.snowman, "--pickup":.pickup, "--sweep":.sweep, "--acorn":.acorn, "--book":.book, "--potato":.potato, "--leaves":.leaves]
        guard args.count == 3 || (args.count == 4 && optionsByName[args[3]] != nil),
              let app = Bundle(url: URL(fileURLWithPath: args[1])) else { throw Failure.arguments }
        let url = URL(fileURLWithPath: args[2])
        let film: MotionFilm = args.count == 3 ? .watermelon : optionsByName[args[3]]!
        let (w,h) = film.size
        let rate = Int32(film.frameRate)
        guard let frames = MotionFrames(film, bundle:app) else { throw Failure.film }
        let writer = try AVAssetWriter(outputURL:url, fileType:.mov)
        let input = AVAssetWriterInput(mediaType:.video, outputSettings:[
            AVVideoCodecKey: AVVideoCodecType.hevcWithAlpha,
            AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 9_000_000, AVVideoExpectedSourceFrameRateKey: rate,
                AVVideoAllowFrameReorderingKey: false, AVVideoMaxKeyFrameIntervalKey: rate]
        ])
        let options: [String:Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input, sourcePixelBufferAttributes:options)
        guard writer.canAdd(input) else { throw Failure.writer }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? Failure.writer }
        writer.startSession(atSourceTime:.zero)
        let color = CGColorSpace(name: CGColorSpace.sRGB)!
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        for i in 0..<film.frameCount {
            try autoreleasepool {
                while !input.isReadyForMoreMediaData {
                    guard writer.status == .writing else { throw writer.error ?? Failure.writer }
                    Thread.sleep(forTimeInterval:0.002)
                }
                var buffer: CVPixelBuffer?
                guard let pool = adaptor.pixelBufferPool,
                      CVPixelBufferPoolCreatePixelBuffer(nil,pool,&buffer) == kCVReturnSuccess,
                      let buffer, let image = frames.image(at:i) else { throw Failure.frame(i) }
                CVPixelBufferLockBaseAddress(buffer,[])
                let c = CGContext(data:CVPixelBufferGetBaseAddress(buffer), width:w, height:h,
                    bitsPerComponent:8, bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),
                    space:color, bitmapInfo:info)!
                c.setBlendMode(.copy)
                c.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
                CVPixelBufferUnlockBaseAddress(buffer,[])
                guard adaptor.append(buffer,withPresentationTime:CMTime(value:Int64(i),timescale:rate))
                else { throw writer.error ?? Failure.frame(i) }
            }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime:CMTime(value:Int64(film.frameCount),timescale:rate))
        let done = DispatchSemaphore(value:0)
        writer.finishWriting { done.signal() }
        done.wait()
        guard writer.status == .completed else { throw writer.error ?? Failure.writer }

        let asset = AVURLAsset(url:url)
        let reader = try AVAssetReader(asset:asset)
        guard let track = asset.tracks(withMediaType:.video).first,
              track.hasMediaCharacteristic(.containsAlphaChannel) else { throw Failure.film }
        let decoded = AVAssetReaderTrackOutput(track:track, outputSettings:options)
        reader.add(decoded)
        guard reader.startReading() else { throw reader.error ?? Failure.film }
        var n=0
        while let sample = decoded.copyNextSampleBuffer() {
            guard let buffer = CMSampleBufferGetImageBuffer(sample),
                  CMSampleBufferGetPresentationTimeStamp(sample) == CMTime(value:Int64(n),timescale:rate)
            else { throw Failure.verification(n) }
            CVPixelBufferLockBaseAddress(buffer,.readOnly)
            defer { CVPixelBufferUnlockBaseAddress(buffer,.readOnly) }
            let bytes = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to:UInt8.self)
            func alpha(_ x:Int, _ y:Int) -> UInt8 { bytes[y * CVPixelBufferGetBytesPerRow(buffer) + x*4 + 3] }
            if film == .winterSpirit {
                guard alpha(12,16)<5, alpha(348,465)<5, alpha(180,193)>248,
                      alpha(185,284)>248, n != 0 || alpha(112,388)>248,
                      n != 78 || alpha(187,389)>248,
                      n != film.frameCount-1 || alpha(110,347)>248 else { throw Failure.verification(n) }
            } else if film == .snowball {
                guard alpha(12,16)<5, alpha(348,465)<5, alpha(180,110)>248,
                      alpha(180,290)>248, n != 0 || alpha(286,170)>248,
                      n != film.frameCount-1 || alpha(207,230)>248 else { throw Failure.verification(n) }
            } else if film == .winterWalk {
                guard alpha(12,16)<5, alpha(348,465)<5, alpha(180,110)>248,
                      alpha(200,290)>248, alpha(239,214)>248, alpha(128,295)>248,
                      (85...155).contains(alpha(97,345)) else { throw Failure.verification(n) }
            } else if film == .snowman {
                guard alpha(12,16)<5, alpha(348,348)<5, alpha(140,116)>248,
                      alpha(180,220)>248, alpha(180,285)>248, alpha(259,219)>248,
                      alpha(263,276)>248 else { throw Failure.verification(n) }
            } else if film == .pickup {
                guard alpha(12,16)<5, alpha(348,465)<5, alpha(180,110)>248,
                      alpha(168,290)>248, n != 0 || alpha(254,350)>248,
                      n != film.frameCount-1 || alpha(139,202)>248 else { throw Failure.verification(n) }
            } else if film == .sweep {
                guard alpha(16,16)<5, alpha(891,490)<5, alpha(210,137)>248,
                      alpha(210,278)>248, n != 0 || alpha(625,354)>248,
                      n != film.frameCount-1 || alpha(480,391)>248 else { throw Failure.verification(n) }
            } else if film == .leaves {
                // A drifting maple reaches (100,450) at frame 261.
                guard alpha(12,16)<5, alpha(490,40)<5, alpha(328,136)>248,
                      alpha(182,321)>248, n != 301 || alpha(100,450)>240
                else { throw Failure.verification(n) }
            } else if film == .book || film == .potato {
                guard alpha(12,16)<5, alpha(372,101)<5, alpha(144,121)>248,
                      alpha(302,316)>248 else { throw Failure.verification(n) }
            } else if film == .acorn {
                guard alpha(12,16)<5, alpha(372,220)<5, alpha(144,121)>248,
                      alpha(302,316)>248 else { throw Failure.verification(n) }
            } else {
                guard alpha(30,32)<5, alpha(581,193)<5, alpha(250,316)>248,
                      alpha(676,395)>248, alpha(233,473)>245 else { throw Failure.verification(n) }
            }
            n+=1
        }
        guard reader.status == .completed, n == film.frameCount else { throw reader.error ?? Failure.verification(n) }
        print("Verified \(n) transparent frames, \(w) × \(h), \(rate) fps")
    }
}
