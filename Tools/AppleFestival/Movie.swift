import AVFoundation
import Foundation
import CoreVideo

// Default: six seconds of 4:5 BGRA. Optionally pass height, frame count and RGBA order.
enum RenderError: Error { case input(Int), writer, buffer, invalidArguments }
let args = CommandLine.arguments
guard [4,6,7].contains(args.count), let width=Int(args[1]), let rate=Int32(args[2]) else {
    throw RenderError.invalidArguments
}
let height = args.count >= 6 ? Int(args[4]) ?? 0 : width*5/4
let frames = args.count >= 6 ? Int(args[5]) ?? 0 : Int(rate)*6
let rgba = args.count == 7 && args[6] == "RGBA"
guard width > 0, height > 0, width%2 == 0, height%2 == 0, frames > 0, rate > 0,
      args.count != 7 || rgba else { throw RenderError.invalidArguments }
let url=URL(fileURLWithPath: args[3])
let writer=try AVAssetWriter(outputURL:url, fileType:.mp4)
let input=AVAssetWriterInput(mediaType:.video,outputSettings:[
    AVVideoCodecKey:AVVideoCodecType.h264,
    AVVideoWidthKey:width,
    AVVideoHeightKey:height,
    AVVideoColorPropertiesKey:[
        AVVideoColorPrimariesKey:AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey:AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey:AVVideoYCbCrMatrix_ITU_R_709_2
    ],
    AVVideoCompressionPropertiesKey:[
        AVVideoAverageBitRateKey:24_000_000,
        AVVideoMaxKeyFrameIntervalKey:rate,
        AVVideoExpectedSourceFrameRateKey:rate,
        AVVideoAllowFrameReorderingKey:false,
        AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel
    ]
])
let adaptor=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
    kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
    kCVPixelBufferWidthKey as String:width, kCVPixelBufferHeightKey as String:height
])
guard writer.canAdd(input) else { throw RenderError.writer }
writer.add(input)
writer.shouldOptimizeForNetworkUse=true
guard writer.startWriting() else { throw writer.error ?? RenderError.writer }
writer.startSession(atSourceTime:.zero)
let stride=width*4
// Feed the codec Rec. 709 planes directly. The platform RGB conversion
// otherwise turns the still white field into low-contrast grey patches.
let raw = UnsafeMutablePointer<UInt8>.allocate(capacity:stride*height)
defer { raw.deallocate() }
func convert(_ src:UnsafePointer<UInt8>, _ buffer:CVPixelBuffer, _ w:Int, _ h:Int) {
    let plane=CVPixelBufferGetBaseAddressOfPlane(buffer,0)!.assumingMemoryBound(to:UInt8.self)
    let chroma=CVPixelBufferGetBaseAddressOfPlane(buffer,1)!.assumingMemoryBound(to:UInt8.self)
    let ys=CVPixelBufferGetBytesPerRowOfPlane(buffer,0)
    let cs=CVPixelBufferGetBytesPerRowOfPlane(buffer,1)
    for y in Swift.stride(from:0,to:h,by:2){
        for x in Swift.stride(from:0,to:w,by:2){
            var blue:Int32=0,red:Int32=0
            for v in 0...1 {
                let row=src+((y+v)*w+x)*4
                let dst=plane+((y+v)*ys+x)
                for u in 0...1 {
                    let b=Int32(row[4*u+(rgba ? 2 : 0)]),g=Int32(row[4*u+1]),r=Int32(row[4*u+(rgba ? 0 : 2)])
                    let luma=871 &* r &+ 2929 &* g &+ 296 &* b
                    // One code of highlight headroom compensates for the rounding
                    // in the hardware encoder and avoids dimming the white canvas.
                    let encoded=(luma &* 220 &+ 522240) / 1044480
                    dst[u]=UInt8(truncatingIfNeeded:16 &+ encoded)
                    blue &+= (b &<< 12) &- luma
                    red &+= (r &<< 12) &- luma
                }
            }
            let cb = (blue &* 121 &+ (blue < 0 ? -2088960 : 2088960)) / 4177920
            let cr = (red &* 142 &+ (red < 0 ? -2088960 : 2088960)) / 4177920
            chroma[(y/2)*cs+x]=UInt8(truncatingIfNeeded:128 &+ cb)
            chroma[(y/2)*cs+x+1]=UInt8(truncatingIfNeeded:128 &+ cr)
        }
    }
}
for i in 0..<frames {
    try autoreleasepool {
        while !input.isReadyForMoreMediaData {
            if writer.status != .writing {throw writer.error ?? RenderError.writer }
            Thread.sleep(forTimeInterval:0.003)
        }
        var pb:CVPixelBuffer?
        guard let pool=adaptor.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil,pool,&pb)==kCVReturnSuccess, let buffer=pb else {throw RenderError.buffer}
        CVPixelBufferLockBaseAddress(buffer,[])
        guard fread(raw,1,stride*height,stdin)==stride*height else {throw RenderError.input(i)}
        convert(raw,buffer,width,height)
        CVPixelBufferUnlockBaseAddress(buffer,[])
        let pts=CMTime(value:Int64(i),timescale:rate)
        guard adaptor.append(buffer,withPresentationTime:pts) else {throw writer.error ?? RenderError.writer}
    }
}
input.markAsFinished()
writer.endSession(atSourceTime:CMTime(value:Int64(frames),timescale:rate))
let finished=DispatchSemaphore(value:0)
writer.finishWriting {finished.signal()}
finished.wait()
guard writer.status == .completed else {throw writer.error ?? RenderError.writer}
print("Wrote \(frames) frames at \(rate) fps, \(width) × \(height).")
