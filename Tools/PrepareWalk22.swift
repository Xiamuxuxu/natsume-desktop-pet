// swiftc -O Tools/PrepareWalk22.swift -o /tmp/prepare-walk22
// /tmp/prepare-walk22 video22.mp4 Assets/Stroll/Walk22
// Add --whole to prepare the untrimmed white-background preview.
import AppKit
import AVFoundation
private let width = 1280, height = 720
private let root = URL(fileURLWithPath: CommandLine.arguments[2])
private let space = CGColorSpace(name:CGColorSpace.sRGB)!
private let info = CGImageAlphaInfo.premultipliedFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue
private func canvas(_ w:Int,_ h:Int) -> CGContext {
    CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,space:space,bitmapInfo:info)!
}

// Exterior flood rather than color keying the entire image. In particular
// the white cheeks and paws of the cat have almost the same RGB as the set.
private func matte(_ bytes:UnsafePointer<UInt8>,_ stride:Int, frame:Int) throws {
    let w=width,h=height,n=w*h
    var ink = [UInt8](repeating:0,count:n)
    var outside = ink, wall = ink
    var bottom = [Int](repeating:0,count:w)
    for y in 27..<680 {
        for x in 220..<998 {
            let p=bytes+y*stride+x*4
            let b=Int(p[0]),g=Int(p[1]),r=Int(p[2])
            if y>659 && g<130 {bottom[x]=y}
            if min(b,g,r)<214 || abs(r-b)>23 {
                let i = y*w+x
                ink[i] = 1
                if y>=661 && g>134 && abs(r-b)<15 {ink[i]=0}
            }
        }
    }
    for y in 25..<683 {
        for x in 215..<1000 {
            let i=y*w+x
            if y>=661 && y<=bottom[x] {ink[i]=1}
            if ink[i]>0 {
                wall[i]=1;wall[i+1]=1;wall[i-1]=1;wall[i+w]=1;wall[i-w]=1
            }
        }
    }
    // Close hairline gaps in the white outline before flooding. Dilate
    // only the barrier. The same radius is removed from the final edge.
    func expand(_ mask:inout [UInt8], count:Int) {
        for _ in 0..<count {
            let snapshot=mask
            for y in 22..<684 {
                for x in 214..<1006 {
                    let i=y*w+x
                    mask[i]=snapshot[i]|snapshot[i-w]|snapshot[i+w]|snapshot[i-1]|snapshot[i+1]
                }
            }
        }
    }
    expand(&wall,count:4)
    var pending=[Int]()
    pending.reserveCapacity(500000)
    func flood(_ x:Int,_ y:Int) {
        pending.removeAll(keepingCapacity:true)
        let start=y*w+x
        if outside[start] != 0 || wall[start] != 0 {return}
        pending.append(start)
        outside[start]=1
        var k=0
        while k<pending.count {
            let i=pending[k]
            k+=1
            if i%w<=210 || i%w>=1010 || i<21*w || i>690*w {continue}
            for j in [i-1,i+1,i-w,i+w] where wall[j]==0 && outside[j]==0 {
                pending.append(j)
                outside[j]=1
            }
        }
    }
    flood(215,22)
    // Preserve enclosed whites. The empty space between crossing legs
    // can be closed off from the exterior for a few frames.
    for y in 489...641 {
        for x in 282..<590 {
            let i=y*w+x
            if outside[i]==0 && wall[i]==0 { flood(x,y) }
        }
    }
    expand(&outside,count:5)
    var fringe=outside
    expand(&fringe,count:2)
    let src=canvas(w,h)
    let dst=src.data!.assumingMemoryBound(to:UInt8.self)
    for y in 25..<681 {
        for x in 218..<1000 {
            let i = y*w+x
            if outside[i] != 0 {continue}
            let p=bytes+y*stride+x*4, q=dst+i*4
            let shadow = y>=660 && y>bottom[x] && Int(p[1])>132 && abs(Int(p[2])-Int(p[0]))<15
            if shadow {continue}
            let level = min(Int(p[0]),Int(p[1]),Int(p[2]))
            let a = fringe[i] != 0 ? min(255,max(0,(242-level)*2)) : 255
            if a<=0 {continue}
            q[3]=UInt8(a)
            for channel in 0...2 {q[channel]=UInt8(min(a,max(0,Int(p[channel])-(255-a)*246/255)))}
        }
    }
    let cg=src.makeImage()!
    let out=canvas(450,580)
    out.interpolationQuality = .high
    // Register each character separately to the portrait camera. Bring the
    // cat to its old position just before the exchange without stretching it.
    let blend=min(1,max(0,Double(frame-190)/43))
    let turn=blend*blend*(3-2*blend)
    for cat in [false,true] {
        let left = cat ? 604 : 210
        let side = cat ? 405 : 394
        let part = cg.cropping(to:CGRect(x:left,y:0,width:side,height:h))!
        let scale = cat ? 0.613 : 0.603
        let x = cat ? 324.0+turn*4 : 99.0-turn*6
        let base = cat ? 780.0:451.0
        out.draw(part,in:CGRect(x:x+(Double(left)-base)*scale,y:13-(720-672)*scale,
                                width:Double(side)*scale,height:720*scale))
    }
    let png=NSBitmapImageRep(cgImage:out.makeImage()!).representation(using:.png,properties:[:])!
    try png.write(to:root.appendingPathComponent(String(format:"%03d.png",frame)),options:.atomic)
}

try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
let url = URL(fileURLWithPath:CommandLine.arguments[1])
let asset=AVURLAsset(url:url)
let reader=try AVAssetReader(asset:asset)
let track=asset.tracks(withMediaType:.video)[0]
let output=AVAssetReaderTrackOutput(track:track,outputSettings:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
reader.add(output)
guard reader.startReading() else {throw reader.error!}
let firstFrame=CommandLine.arguments.contains("--whole") ? 0:144
var frame=0
while let sample=output.copyNextSampleBuffer() {
    try autoreleasepool {
        guard frame>=firstFrame && frame<240 else {return}
        let b=CMSampleBufferGetImageBuffer(sample)!
        precondition(CVPixelBufferGetWidth(b)==width && CVPixelBufferGetHeight(b)==height)
        CVPixelBufferLockBaseAddress(b,.readOnly)
        defer {CVPixelBufferUnlockBaseAddress(b,.readOnly)}
        try matte(CVPixelBufferGetBaseAddress(b)!.assumingMemoryBound(to:UInt8.self),CVPixelBufferGetBytesPerRow(b),frame:frame)
    }
    frame+=1
}
if let error=reader.error {throw error}
precondition(frame==240)
