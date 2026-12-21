import AVFoundation
import Foundation
let asset=AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1]))
let reader=try AVAssetReader(asset:asset)
let v=asset.tracks(withMediaType:.video).first!
print(v.naturalSize,v.nominalFrameRate,CMTimeGetSeconds(v.timeRange.duration))
let out=AVAssetReaderTrackOutput(track:v,outputSettings:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
reader.add(out)
let file=URL(fileURLWithPath:CommandLine.arguments[2])
FileManager.default.createFile(atPath:file.path,contents:nil)
let dest=try FileHandle(forWritingTo:file)
var i=0
func write(_ sb:CMSampleBuffer) {
 let b=CMSampleBufferGetImageBuffer(sb)!
 CVPixelBufferLockBaseAddress(b,.readOnly)
 defer{CVPixelBufferUnlockBaseAddress(b,.readOnly)}
 let w=CVPixelBufferGetWidth(b),h=CVPixelBufferGetHeight(b),stride=CVPixelBufferGetBytesPerRow(b)
 let p=CVPixelBufferGetBaseAddress(b)!
 if w*4==stride {dest.write(Data(bytesNoCopy:p,count:h*stride,deallocator:.none))}
 else {for y in 0..<h{dest.write(Data(bytesNoCopy:p+y*stride,count:w*4,deallocator:.none))}}
 i+=1
}
guard reader.startReading() else{fatalError(String(describing:reader.error))}
while let sb=out.copyNextSampleBuffer(){autoreleasepool{write(sb)}}
try dest.close()
print(i,reader.status.rawValue,reader.error as Any)
if let audio=asset.tracks(withMediaType:.audio).first{
 let r=try AVAssetReader(asset:asset)
 let a=AVAssetReaderTrackOutput(track:audio,outputSettings:[AVFormatIDKey:kAudioFormatLinearPCM,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false])
 r.add(a)
 var maxSample=0
 if r.startReading(){while let sb=a.copyNextSampleBuffer(){
  let buf=CMSampleBufferGetDataBuffer(sb)!
  let n=CMBlockBufferGetDataLength(buf)
  var data=[Int16](repeating:0,count:n/2)
  CMBlockBufferCopyDataBytes(buf,atOffset:0,dataLength:n,destination:&data)
  for v in data{maxSample=max(maxSample,abs(Int(v)))}
 }}
 print("audio peak",maxSample,r.status.rawValue)
}
