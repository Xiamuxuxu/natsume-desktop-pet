// swiftc -O Tools/PrepareStroll.swift -o /tmp/prepare-stroll
// /tmp/prepare-stroll /path/to/video.mp4 Assets/Stroll
// The matte, framing and leg tracks below are specific to the supplied 24 fps clip.
import AppKit
import AVFoundation

private let width = 1280, height = 720, canvasHeight = 950
private let outputWidth = 450, outputHeight = 580
private let space = CGColorSpace(name: CGColorSpace.sRGB)!
private func surface(_ w: Int, _ h: Int) -> CGContext {
    CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
              space: space, bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
}

private func track(_ frame: Int, _ keys: [(Int, Double)]) -> Double {
    var previous = keys[0]
    if frame <= previous.0 { return previous.1 }
    for key in keys.dropFirst() {
        if frame <= key.0 {
            let t = Double(frame-previous.0)/Double(key.0-previous.0)
            return previous.1 + (key.1-previous.1)*t
        }
        previous = key
    }
    return previous.1
}

// The camera follows the jump, then zooms out. Keep the ground fixed on the desktop.
private func floorY(_ frame: Int) -> Double {
    track(frame, [(0,687),(95,687),(98,693),(100,714),(103,748),(108,808),(112,856),
                  (117,897),(127,905),(132,891),(136,819),(140,788),(142,771),(145,751),
                  (151,729),(156,725),(163,722),(168,714),(175,702),(210,702),(224,687),(239,689)])
}

private func key(_ bytes: UnsafePointer<UInt8>, _ stride: Int, into dest: CGContext, frame: Int) {
    let pixels = dest.data!.assumingMemoryBound(to: UInt32.self)
    for y in 0..<height {
        let row = bytes+y*stride
        for x in 1..<(width-1) {
            let p = row+x*4
            let b = Int(p[0]), g = Int(p[1]), r = Int(p[2])
            // The blue-grey backing (including its moving wind streaks) has
            // more blue than red. Keep neutral whites, inks and warm highlights.
            let wind = (184...211).contains(frame) && g > 145
            let a = min(255, max(0, ((wind ? 11 : 18) - b + r)*19))
            if a == 0 { continue }
            let i = y*width+x
            let red = min(a, max(0,r - (255-a)*112/255))
            let green = min(a, max(0,g - (255-a)*135/255))
            let blue = min(a, max(0,b - (255-a)*148/255))
            pixels[i] = UInt32(a<<24 | red<<16 | green<<8 | blue)
        }
    }

    // Discard compression speckles, keeping the petals near the end.
    var seen = [Bool](repeating:false, count:width*height)
    var group = [Int]()
    for i in 0..<(width*height) where pixels[i] != 0 && !seen[i] {
        group.removeAll(keepingCapacity:true)
        group.append(i)
        seen[i] = true
        var j = 0
        while j < group.count {
            let k = group[j]
            for n in [k-width,k-1,k+1,k+width] where n >= 0 && n < seen.count && !seen[n] && pixels[n] != 0 {
                seen[n] = true
                group.append(n)
            }
            j += 1
        }
        if group.count < (frame >= 185 ? 42 : 160) {
            for k in group { pixels[k] = 0 }
        }
    }
}

// Use the two shins and shoes just before the camera pans up. Fit each
// to the visible trouser cuff/knee at the lower edge and anchor its sole.
private func extendLegs(_ c: CGContext, reference: CGContext, frame: Int) {
    guard (101...163).contains(frame) else { return }
    let p = c.data!.assumingMemoryBound(to: UInt32.self)
    let ref = reference.data!.assumingMemoryBound(to: UInt32.self)
    func spans(_ pixels: UnsafePointer<UInt32>, _ y: Int) -> [Range<Int>] {
        var ranges = [Range<Int>]()
        var l = -1
        for x in 280...760 {
            if pixels[y*width+x]>>24 > 90 {
                if l < 0 { l = x }
            } else if l >= 0 {
                if x-l >= 12 { ranges.append(l..<x) }
                l = -1
            }
        }
        return ranges
    }
    let cut = 716
    let sole = Int(floorY(frame).rounded())
    var legs = spans(p,cut)
    if frame < 145 && legs.count == 1, let both = legs.first {
        let mid = both.lowerBound + both.count/2
        legs = [both.lowerBound..<mid,mid..<both.upperBound]
    }
    guard !legs.isEmpty else { return }
    for k in ((cut+1)*width)..<(height*width) { p[k] = 0 }
    for (index, leg) in legs.enumerated() {
        let left = index == 0 && legs.count > 1
        let end = left ? Int(track(frame,[(101,725),(103,748),(108,808),(112,856),(117,897),
                 (127,905),(132,891),(136,818),(140,780),(142,764),(145,740),(148,725),(157,721)])) : sole
        let center = Double(leg.lowerBound+leg.upperBound)/2
        // Near the end of the stride only a sliver of the sole is offscreen.
        if frame >= 150 || (left && frame >= 143) || frame == 101 {
            for y in (cut+1)...end {
                let t = Double(y-cut)/Double(end-cut)
                let radius = Double(leg.count)/2*sqrt(max(0,1-t*t))
                let dx = left ? t*8 : t*3
                for x in Int(center+dx-radius)..<Int(center+dx+radius) {
                    let sx = min(leg.upperBound-1,max(leg.lowerBound,Int(Double(x)-dx)))
                    let color = p[cut*width+sx]
                    p[y*width+x] = t > 0.78 ? 0xff42352d : color
                }
            }
            continue
        }
        let start = max(590, 714-(end-cut))
        var sourceLegs = spans(ref,start)
        if sourceLegs.count == 1, let joined = sourceLegs.first {
            let mid = 473
            sourceLegs = [joined.lowerBound..<mid,mid..<joined.upperBound]
        }
        precondition(sourceLegs.count == 2, "Check frame \(frame), reference row \(start)")
        let source = sourceLegs[left ? 0 : 1]
        let srcCenter = Double(source.lowerBound+source.upperBound)/2
        let shoe = left ? 390.0 : 487.0
        let planted = left ? track(frame,[(102,397),(108,410),(112,417),(119,437),(132,460),(139,444),(142,417)])
                           : track(frame,[(102,494),(108,507),(112,517),(119,537),(132,554),(136,559),(142,602),(144,590),(147,575),(149,577)])
        let scale = track(frame,[(103,1),(131,0.97),(142,0.82)])
        for y in (cut+1)...end {
            let t = Double(y-cut)/Double(end-cut)
            let sy = Int((Double(start) + t*Double(714-start)).rounded())
            let u = min(1,t*1.32)
            let w = u*u*(3-2*u)
            let anchor = center + w*(planted-center)
            let origin = srcCenter + w*(shoe-srcCenter)
            let magnification = (1-w)*Double(leg.count)/Double(source.count)+w*scale
            let split = Int(track(sy,[(590,474),(610,467),(630,456),(650,445),(714,449)]))
            for x in Int(anchor-94)..<Int(anchor+94) {
                let sx = Int((origin + (Double(x)-anchor)/magnification).rounded())
                guard left ? sx < split : sx >= split else { continue }
                var color = ref[sy*width+sx]
                // Feather the fabric shading across the edge of the pan.
                if y-cut < 22, end-cut > 75, color>>24 == 255 {
                    let offset = (Double(sx)-srcCenter)*Double(leg.count)/Double(source.count)
                    let sample = p[cut*width+Int(center+offset)]
                    if sample>>24 == 255 && (sample>>16)&255 > 100 && (color>>16)&255 > 100 {
                        let a = UInt32((y-cut)*256/22)
                        let b = 256-a
                        let rb = ((color&0xff00ff)*a + (sample&0xff00ff)*b)>>8
                        let g = ((color&0xff00)*a + (sample&0xff00)*b)>>8
                        color = 0xff000000 | (rb&0xff00ff) | (g&0xff00)
                    }
                }
                if color != 0 { p[y*width+x] = color }
            }
        }
    }
}

private func bake(_ c: CGContext, frame: Int, folder: URL) throws {
    let result = surface(outputWidth,outputHeight)
    let center = track(frame,[(0,686),(31,694),(95,703),(101,678),(109,605),(117,551),(132,551),
                              (149,582),(165,640),(206,640),(221,690),(239,711)])
    let scale = track(frame,[(0,0.575),(95,0.575),(101,0.60),(110,0.62),(131,0.62),(146,0.70),
                             (162,0.747),(192,0.747),(207,0.725),(220,0.632),(239,0.616)])
    result.interpolationQuality = .high
    result.draw(c.makeImage()!, in:CGRect(x: Double(outputWidth)/2-center*scale,
                            y: 12-(Double(canvasHeight)-floorY(frame))*scale,
                            width: Double(width)*scale, height: Double(canvasHeight)*scale))
    let url = folder.appendingPathComponent(String(format:"%03d.png",frame))
    let rep = NSBitmapImageRep(cgImage:result.makeImage()!)
    try rep.representation(using:.png,properties:[:])!.write(to:url,options:.atomic)
}

private func prepare() throws {
    guard CommandLine.arguments.count == 3 else { fatalError("Expected video.mp4 and output directory") }
    let folder = URL(fileURLWithPath:CommandLine.arguments[2], isDirectory:true)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    let movie = AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1]))
    let reader = try AVAssetReader(asset:movie)
    let output = AVAssetReaderTrackOutput(track:movie.tracks(withMediaType:.video)[0],
                    outputSettings:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
    reader.add(output)
    reader.startReading()
    var frame = 0
    var reference: CGContext?
    while let sample = output.copyNextSampleBuffer() {
        try autoreleasepool {
            let buffer = CMSampleBufferGetImageBuffer(sample)!
            precondition(CVPixelBufferGetWidth(buffer) == width && CVPixelBufferGetHeight(buffer) == height)
            CVPixelBufferLockBaseAddress(buffer,.readOnly)
            defer { CVPixelBufferUnlockBaseAddress(buffer,.readOnly) }
            let c = surface(width,canvasHeight)
            key(CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to:UInt8.self),
                CVPixelBufferGetBytesPerRow(buffer),into:c,frame:frame)
            if frame == 100 { reference = c }
            if let reference { extendLegs(c,reference:reference,frame:frame) }
            try bake(c,frame:frame,folder:folder)
            frame += 1
        }
    }
    if let error = reader.error { throw error }
    precondition(frame == 240)
}
try prepare()
