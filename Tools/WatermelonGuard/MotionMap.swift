import Vision
import AppKit
import Foundation

// The autumn exchange uses a portrait camera. Keep landscape defaults for summer.
let w = CommandLine.arguments.count > 4 ? Int(CommandLine.arguments[4])! : 1280
let h = CommandLine.arguments.count > 5 ? Int(CommandLine.arguments[5])! : 720
precondition(w > 0 && h > 0 && w.isMultiple(of: 2) && h.isMultiple(of: 2))
let src=try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]),options:.alwaysMapped)
let outURL=URL(fileURLWithPath:CommandLine.arguments[2])
FileManager.default.createFile(atPath:outURL.path,contents:nil)
let out=try FileHandle(forWritingTo:outURL)
let count=Int(CommandLine.arguments[3])!
precondition(src.count == (count + 1) * w * h * 4)
let format=CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
func map(_ a:CGImage,_ b:CGImage) throws {
 let req=VNGenerateOpticalFlowRequest(targetedCGImage:b,options:[:])
 req.revision=VNGenerateOpticalFlowRequestRevision2
 req.computationAccuracy = .veryHigh
 req.outputPixelFormat=kCVPixelFormatType_TwoComponent32Float
 try VNImageRequestHandler(cgImage:a,options:[:]).perform([req])
 let flow=req.results![0].pixelBuffer
 CVPixelBufferLockBaseAddress(flow,.readOnly)
 defer{CVPixelBufferUnlockBaseAddress(flow,.readOnly)}
 let step=CVPixelBufferGetBytesPerRow(flow)
 precondition(CVPixelBufferGetWidth(flow)==w && CVPixelBufferGetHeight(flow)==h)
 var values=[SIMD2<Int16>]()
 values.reserveCapacity(w*h/4)
 for y in stride(from:0,to:h,by:2){
  let row=CVPixelBufferGetBaseAddress(flow)!+step*y
  let a=row.assumingMemoryBound(to:SIMD2<Float>.self)
  let b=(row+step).assumingMemoryBound(to:SIMD2<Float>.self)
  for x in stride(from:0,to:w,by:2){
   let f=(a[x]+a[x+1]+b[x]+b[x+1])*16
   values.append(SIMD2<Int16>(simd_clamp(f,SIMD2(repeating:-16000),SIMD2(repeating:16000)).rounded(.toNearestOrEven)))
  }
 }
 values.withUnsafeBytes{out.write(Data($0))}
}
try src.withUnsafeBytes { (data:UnsafeRawBufferPointer) in
 func image(_ i:Int)->CGImage {
  let ctx=CGContext(data:UnsafeMutableRawPointer(mutating:data.baseAddress!+w*h*i*4),width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:format)!
  return ctx.makeImage()!
 }
 // Every exposure from the provided longer film is retained.
 let poses=Array(0...count)
 let indices=poses.map{UInt32($0)}
 indices.withUnsafeBytes{out.write(Data($0))}
 for (i,j) in zip(poses,poses.dropFirst()) {
   try autoreleasepool {
    let a=image(i),b=image(j)
    try map(a,b);try map(b,a)
   }
   if i%40==0 {print(i)}
 }
}
try out.close()


