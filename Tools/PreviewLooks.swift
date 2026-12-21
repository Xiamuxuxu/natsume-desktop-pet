// clang -O3 -c Sources/Raster/PetWarp.c -o /tmp/looks-PetWarp.o
// swiftc -O -import-objc-header Sources/Raster/PetWarp.h Sources/{Season,CatZone,EyePair,EyeMotion,IdleAnimation,IdleTiming,SpringLook,SpringSnack,SpringInteraction,SpringCompanion,PetMotion,SummerSequence,SummerActor}.swift Tools/PreviewLooks.swift /tmp/looks-PetWarp.o -o /tmp/preview-looks
// /tmp/preview-looks 夏目桌宠.app/Contents/Resources <empty-output-folder> [--stills] [--interactions | --snack | --pat | --companion] [--detail]
// Use --pat --detail --realtime to show the wrist at the app's playback speed.
import AppKit
import AVFoundation

private let width = 840, height = 900
// Sample the slow-motion arm close-up at 120 poses per second, then play
// every pose once at 60 fps. Leave other exports at their original rate.
private let patDetail = CommandLine.arguments.contains("--pat") && CommandLine.arguments.contains("--detail")
private let realtimePat = patDetail && CommandLine.arguments.contains("--realtime")
private let fps = patDetail && !realtimePat ? 120 : 60
private let space = CGColorSpace(name: CGColorSpace.sRGB)!
private let bitmap = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

private func context(_ w: Int, _ h: Int, data: UnsafeMutableRawPointer? = nil, stride: Int? = nil) -> CGContext {
    CGContext(data: data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: stride ?? 4*w,
              space: space, bitmapInfo: bitmap)!
}

private func png(_ c: CGContext, _ url: URL) throws {
    let image = NSBitmapImageRep(cgImage: c.makeImage()!)
    try image.representation(using: .png, properties: [:])!.write(to: url, options: .atomic)
}

private func tint(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((rgb >> 16) & 255)/255, green: CGFloat((rgb >> 8) & 255)/255,
            blue: CGFloat(rgb & 255)/255, alpha: alpha)
}

private final class Portrait {
    let look: SpringLook
    let motion = PetMotion()
    let start = ProcessInfo.processInfo.systemUptime
    let backdrop: CGImage
    let rect: CGRect

    let resolution: CGFloat
    init(_ look: SpringLook, _ root: URL, detail: Bool) {
        resolution = detail ? 2 : 1
        self.look = look
        let key = look.key
        let image = NSImage(contentsOf: root.appendingPathComponent("Looks/\(key).png"))!
        let h: CGFloat = 363, w = h * CGFloat(look.size.x / look.size.y)
        rect = CGRect(x: (420-w)/2, y: 24, width: w, height: h)
        let canvas = rect.applying(CGAffineTransform(scaleX:resolution, y:resolution))
        motion.display(image, in: canvas, cat: CatZone.bySeason[.spring]![look.rawValue],
                       eyePair: EyePair.bySprite[key]!, tailTip: CatZone.tailTipBySprite[key], springLook: look)
        motion.inviteCat(at: start)
        let c = context(width, height)
        let i = look.rawValue
        let tone = [0xf5e5d9, 0xdcece8, 0xfae6df, 0xe1ead6][i]
        let green = [0x895843, 0x35635e, 0x93514d, 0x4c6445][i]
        let gradient = CGGradient(colorsSpace: space, colors: [tint(0xfffdf6), tint(tone)] as CFArray, locations: [0,1])!
        c.drawRadialGradient(gradient, startCenter: CGPoint(x: 363, y: 535), startRadius: 84,
                             endCenter: CGPoint(x: 363, y: 535), endRadius: 741, options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
        let wPortrait = w
        func shadow(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            c.saveGState()
            c.translateBy(x: 420 - wPortrait + 726*x, y: 126 + 726*(1-y))
            c.scaleBy(x: w, y: h)
            let shade = CGGradient(colorsSpace: space, colors: [tint(0x644e3a, 0.21),tint(0x644e3a,0)] as CFArray,
                                   locations: [0,1])!
            c.drawRadialGradient(shade, startCenter: .zero, startRadius: 0.18, endCenter: .zero, endRadius: 1, options: [.drawsBeforeStartLocation])
            c.restoreGState()
        }
        switch look {
        case .reading: shadow(0.21, 0.989, 137, 17)
        case .breeze: shadow(0.197, 0.985, 104, 18)
        case .snack: shadow(0.25, 0.989, 84, 14)
        case .pat: shadow(0.441, 0.982, 84, 15)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        let name = look.title as NSString
        let attributes: [NSAttributedString.Key:Any] = [
            .font: NSFont(name: "Songti SC Bold", size: 32) ?? NSFont.systemFont(ofSize: 32, weight: .medium),
            .kern: 5, .foregroundColor: NSColor(cgColor: tint(green))!]
        let number = "0\(i+1)" as NSString
        let digits: [NSAttributedString.Key:Any] = [
            .font: NSFont(name:"Georgia-Italic", size: 25) ?? NSFont.systemFont(ofSize: 25),
            .foregroundColor: NSColor(cgColor: tint(green, 0.80))!]
        let x = (CGFloat(width) - name.size(withAttributes: attributes).width - 65) / 2
        number.draw(at: CGPoint(x: x, y: 48), withAttributes: digits)
        c.setFillColor(tint(green, 0.52))
        c.fillEllipse(in: CGRect(x: x + 45, y: 59, width: 5, height: 5))
        name.draw(at: CGPoint(x: x + 66, y: 39), withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
        backdrop = c.makeImage()!
    }

    func draw(_ c: CGContext, frame: Int) {
        motion.animate(at: start + Double(frame)/Double(fps))
        c.saveGState()
        c.draw(backdrop, in: CGRect(x: 0, y: 0, width: width, height: height))
        if look == .snack {
            let pose = SpringSnack(age:Float(frame)/Float(fps))
            if pose.floorOpacity > 0 {
                c.saveGState()
                c.translateBy(x:2*rect.minX + 2*rect.width*pose.center.x,y:136)
                c.scaleBy(x:80,y:12)
                let shade = CGGradient(colorsSpace:space,colors:[tint(0x644e3a,0.19*pose.floorOpacity),
                        tint(0x644e3a,0)] as CFArray,locations:nil)!
                c.drawRadialGradient(shade,startCenter:.zero,startRadius:0.14,endCenter:.zero,endRadius:1,
                                     options:[.drawsBeforeStartLocation])
                c.restoreGState()
            }
        }
        if look == .pat {
            func contact(_ x: Double, _ y: Double, _ opacity: Double) {
                c.saveGState()
                c.translateBy(x: 2*rect.minX + 726*x/927, y: 126 + 726*(1-y/927))
                c.scaleBy(x: 69, y: 12)
                let shade = CGGradient(colorsSpace: space, colors: [tint(0x644e3a,opacity), tint(0x644e3a,0)] as CFArray, locations:nil)!
                c.drawRadialGradient(shade, startCenter:.zero, startRadius:0.12, endCenter:.zero, endRadius:1, options:[.drawsBeforeStartLocation])
                c.restoreGState()
            }
            contact(184, 886, 0.16)
            contact(231, 918, 0.22)
        }
        c.translateBy(x: 0, y: CGFloat(height))
        c.scaleBy(x: 2/resolution, y: -2/resolution)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        motion.draw()
        NSGraphicsContext.restoreGraphicsState()
        c.restoreGState()
    }

    // One pose and clock for both views. Render the joint detail at twice
    // the standard resolution, with no interpolation between video frames.
    func inspect(_ c: CGContext, frame: Int) {
        c.saveGState()
        c.clip(to:CGRect(x:0,y:0,width:600,height:900))
        c.translateBy(x:-120,y:0)
        draw(c,frame:frame)
        c.restoreGState()
        let jumping = look == .snack
        let t = Float(frame)/Float(fps)
        let close = CGFloat(idleEase((t-0.24)/1.30)*(1-idleEase((t-4.00)/1.15)))
        let approach = CGFloat(idleEase((t-2.06)/0.52))
        let zoom: CGFloat = jumping ? 1.26+0.45*approach : patDetail ? 2.18 : 1.42+0.12*close
        c.saveGState()
        c.clip(to:CGRect(x:600,y:116,width:840,height:784))
        c.translateBy(x:1020,y:508)
        c.scaleBy(x:zoom,y:zoom)
        if jumping {
            // Keep the frame still from contact through recovery.
            c.translateBy(x:-444+17*approach, y:-416-245*approach)
        } else if patDetail {
            c.translateBy(x:-475, y:-466)
        } else {
            c.translateBy(x:-442-51*close,y:-477+11*close)
        }
        draw(c,frame:frame)
        c.restoreGState()
        let ink = jumping ? 0x93514d : 0x4c6445
        c.setFillColor(tint(jumping ? 0xfae6df : 0xe1ead6))
        c.fill(CGRect(x:600,y:0,width:840,height:116))
        c.setFillColor(tint(ink,0.24))
        c.fill(CGRect(x:599,y:0,width:2,height:900))
        c.fill(CGRect(x:600,y:115,width:840,height:1))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:c, flipped:false)
        let label = (jumping ? (t < SpringSnack.takeoff ? "靠近与对视" : t < 3.80 ? "落顶与回晃" : "头顶吃团子") : patDetail ? "伸手与收手" : "俯身与摸头") as NSString
        let type: [NSAttributedString.Key:Any] = [
            .font:NSFont(name:"Songti SC Bold",size:30) ?? NSFont.systemFont(ofSize:30,weight:.medium),
            .kern:4, .foregroundColor:NSColor(cgColor:tint(ink))!]
        label.draw(at:CGPoint(x:(jumping ? 970 : 985)-label.size(withAttributes:type).width/2,y:40),withAttributes:type)
        let speed = (realtimePat ? "1×" : "0.5×") as NSString
        speed.draw(at:CGPoint(x:jumping ? 1090 : 1094,y:45),withAttributes:[
            .font:NSFont(name:"Georgia-Italic", size:26) ?? NSFont.systemFont(ofSize:26),
            .foregroundColor:NSColor(cgColor:tint(ink,0.85))!])
        NSGraphicsContext.restoreGraphicsState()
    }
}

private final class Movie {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    let adaptor: AVAssetWriterInputPixelBufferAdaptor
    let rate: Int32
    init(_ url: URL, detail: Bool = false) throws {
        let width = detail ? 1440 : 840
        let patOnly = CommandLine.arguments.contains("--pat")
        rate = Int32(detail && !realtimePat ? fps/2 : fps)
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: patOnly ? 14_000_000 : 5_500_000,
                                              AVVideoMaxKeyFrameIntervalKey: patOnly ? 240 : 30,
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

@main struct ExportLooks {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        let output = URL(fileURLWithPath: CommandLine.arguments[2])
        let stills = CommandLine.arguments.contains("--stills")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        if CommandLine.arguments.contains("--companion") {
            try CompanionPreview.render(root,output,stills:stills)
            return
        }
        let detail = CommandLine.arguments.contains("--detail")
        let patOnly = CommandLine.arguments.contains("--pat")
        let snackOnly = CommandLine.arguments.contains("--snack")
        let pair = detail || CommandLine.arguments.contains("--interactions")
        let patTitle = realtimePat ? "04-弯腰摸头-同速特写" : "弯腰摸头-半速特写"
        let title = detail ? (snackOnly ? "03-头顶吃团子-半速特写" : patOnly ? patTitle : "吃团子与摸头-半速特写")
                           : pair ? "头顶吃团子与弯腰摸头" : "春装四款-连播"
        let reel = stills || ((patOnly || snackOnly) && !detail) ? nil : try Movie(output.appendingPathComponent(title+".mp4"), detail:detail)
        let board = context(4*534, height)
        var offset = 0
        for look in SpringLook.allCases {
            // Keep the full return to idle visible in the standalone pat preview.
            let tailFrames = patOnly && look == .pat ? fps*14/10 : fps*3/10
            let frames = Int((Double(look.animation.duration) * Double(fps)).rounded()) + tailFrames
            let index = look.rawValue
            if snackOnly && look != .snack { continue }
            let omit = snackOnly ? false : patOnly ? look != .pat : pair && index < 2
            if omit && detail { continue }
            let model = Portrait(look, root, detail:detail)
            let movie = stills || omit || detail ? nil : try Movie(output.appendingPathComponent("0\(index+1)-\(look.title).mp4"))
            let peak = [99, 68, 145 + Int((SpringSnack.prelude*60).rounded()), Int((3.82 * Double(fps)).rounded())][index]
            for frame in 0..<frames {
                if omit && frame != peak { continue }
                if stills && !(look == .snack && (120...216).contains(frame) && frame.isMultiple(of:3)) && ![0,8,15,23,28,33,38,40,42,45,48,51,55,60,65,69,73,77,82,87,91,94,98,102,109,121,131,139,148,155,163,171,181,192,peak,224,240,255,270,286,298,314,324,335,341,344,357,369,380,389,397,410,421,432,449].contains(frame) { continue }
                try autoreleasepool {
                    var buffer: CVPixelBuffer?
                    if let pool = (reel ?? movie)?.adaptor.pixelBufferPool, !omit {
                        precondition(CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess)
                    }
                    if let buffer { CVPixelBufferLockBaseAddress(buffer, []) }
                    let c = context(detail ? 1440 : width, height, data: buffer.flatMap(CVPixelBufferGetBaseAddress),
                                    stride: buffer.map(CVPixelBufferGetBytesPerRow))
                    if detail { model.inspect(c,frame:frame) }
                    else { model.draw(c,frame:frame) }
                    if !detail && frame == peak {
                        let tile = c.makeImage()!.cropping(to: CGRect(x: 153, y: 0, width: 534, height: height))!
                        board.draw(tile, in: CGRect(x: index*534, y: 0, width: 534, height: height))
                    }
                    if stills { try png(c, output.appendingPathComponent("\(index+1)-\(frame).png")) }
                    if let buffer {
                        CVPixelBufferUnlockBaseAddress(buffer, [])
                        try movie?.append(frame, buffer: buffer)
                        try reel?.append(offset + frame, buffer: buffer)
                    }
                }
            }
            try movie?.finish()
            if !omit { offset += frames }
            print(look.title, "OK")
        }
        try reel?.finish()
        if !detail && !snackOnly { try png(board, output.appendingPathComponent("春装四款.png")) }
    }
}

/// Feed a reproducible cursor path into the same hit testing, idle clock
/// and rendering loop as the app. Only the wait before the greeting is cut.
private enum CompanionPreview {
    static func render(_ root: URL, _ output: URL, stills: Bool) throws {
        let movie = stills ? nil : try Movie(output.appendingPathComponent("春装互动演示.mp4"))
        let scenes: [SpringLook] = [.pat, .breeze, .snack, .reading]
        let labels = ["靠近时，目光跟着你", "轻扫头发，蹭蹭手心", "摸摸猫咪老师", "闲下来，和你打招呼"]
        let palette = [0xe0ede1,0xe1eee9,0xf9e8e2,0xf5e8d9]
        let ink = [0x436244,0x335f5a,0x934f48,0x85513e]
        let rectHeight: CGFloat = 313
        let seconds = [3.7,3.6,3.3,3.6]
        var next = 0
        for (i,look) in scenes.enumerated() {
            let motion = PetMotion()
            let sprite = NSImage(contentsOf:root.appendingPathComponent("Looks/\(look.key).png"))!
            let w = rectHeight * CGFloat(look.size.x/look.size.y)
            let rect = CGRect(x:210-w/2,y:60,width:w,height:rectHeight)
            motion.display(sprite,in:rect,cat:CatZone.bySeason[.spring]![look.rawValue],
                           eyePair:EyePair.bySprite[look.key]!,tailTip:CatZone.tailTipBySprite[look.key],springLook:look)
            let start = ProcessInfo.processInfo.systemUptime
            motion.noteInteraction(at:start - (i==3 ? 30:0))
            var line = ""
            var lineTime = -10.0
            let backdrop = context(width,height)
            let wash = CGGradient(colorsSpace:space,colors:[tint(0xfffdf7),tint(palette[i])] as CFArray,locations:nil)!
            backdrop.drawRadialGradient(wash,startCenter:CGPoint(x:388,y:539),startRadius:120,
                                        endCenter:CGPoint(x:388,y:539),endRadius:668,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
            let bg = backdrop.makeImage()!
            let frames = Int((seconds[i]*Double(fps)).rounded())
            for j in 0..<frames {
                let t = Double(j)/Double(fps)
                func ease(_ a:Double,_ b:Double)->CGFloat {
                    CGFloat(idleEase(Float((t-a)/(b-a))))
                }
                func spot(_ x:CGFloat,_ y:CGFloat) -> CGPoint {
                    CGPoint(x:rect.minX+x*w,y:rect.minY+y*rectHeight)
                }
                let cursor: CGPoint?
                switch i {
                case 0:
                    let move = ease(1.04,2.48)
                    cursor = spot(-0.61 + 0.60*ease(0.04,0.74) + 0.94*move + 0.63*ease(2.86,3.55),
                                  0.32 - 0.08*ease(0,0.85) + 0.153*sin(.pi*move) - 0.04*move)
                case 1:
                    let arrive = ease(0.18,0.98)
                    cursor = spot(1.52-0.82*arrive-0.37*ease(1.00,1.55)+0.29*ease(1.58,2.12)
                                  + 0.92*ease(2.25,2.98),0.19+0.075*arrive-0.009*sin(8*t))
                case 2:
                    cursor = spot(1.4-0.55*ease(0.16,1.03)-0.18*ease(1.03,1.47)
                                   + 0.78*ease(1.67,2.56),0.76+0.037*sin(3*t))
                default: cursor = nil
                }
                if let reply = motion.animate(at:start+t,pointer:cursor,canGreet:t>0.54) {
                    line=reply.line
                    lineTime=t
                    print(look.title, j, line)
                }
                let sample = [0,34,58,81,97,109,129,146,173,193].contains(j)
                try autoreleasepool {
                    var buffer: CVPixelBuffer?
                    if let movie {
                        precondition(CVPixelBufferPoolCreatePixelBuffer(nil,movie.adaptor.pixelBufferPool!,&buffer) == kCVReturnSuccess)
                    }
                    if let buffer { CVPixelBufferLockBaseAddress(buffer,[]) }
                    let c = context(width,height,data:buffer.flatMap(CVPixelBufferGetBaseAddress),
                                    stride:buffer.map(CVPixelBufferGetBytesPerRow))
                    c.draw(bg,in:CGRect(x:0,y:0,width:width,height:height))
                    c.saveGState()
                    c.translateBy(x:0,y:900)
                    c.scaleBy(x:2,y:-2)
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = NSGraphicsContext(cgContext:c,flipped:true)
                    func text(_ value:String,_ center:CGFloat,_ y:CGFloat,_ size:CGFloat,_ name:String,_ opacity:CGFloat=1) {
                        let style:[NSAttributedString.Key:Any] = [
                            .font:NSFont(name:name,size:size) ?? NSFont.systemFont(ofSize:size,weight:.medium),
                            .foregroundColor:NSColor(cgColor:tint(ink[i],opacity))!, .kern:0.8]
                        let line = value as NSString
                        line.draw(at:CGPoint(x:center-line.size(withAttributes:style).width/2,y:y), withAttributes:style)
                    }
                    func shadow(_ center:CGPoint,_ width:CGFloat) {
                        c.saveGState()
                        c.translateBy(x:center.x,y:center.y)
                        c.scaleBy(x:width,y:6)
                        let shade = CGGradient(colorsSpace:space,colors:[tint(0x644e3a,0.18),tint(0x644e3a,0)] as CFArray,locations:nil)!
                        c.drawRadialGradient(shade,startCenter:.zero,startRadius:0.10,endCenter:.zero,endRadius:1,options:[.drawsBeforeStartLocation])
                        c.restoreGState()
                    }
                    if i==2 {
                        shadow(spot(0.42,0.989),34)
                        shadow(spot(0.75,0.982),30)
                    } else if i==0 {
                        shadow(spot(0.36,0.982),42)
                        shadow(spot(0.77,0.976),35)
                    } else { shadow(spot(0.52,0.984),51) }
                    motion.draw()
                    if t-lineTime < 3 {
                        c.saveGState()
                        let a = ease(lineTime,lineTime+0.15)*(1-ease(lineTime+2.70,lineTime+3))
                        c.setAlpha(a)
                        c.translateBy(x:0,y:4*(1-a))
                        let b = CGRect(x:113,y:12,width:194,height:34)
                        c.addPath(CGPath(roundedRect:b,cornerWidth:17,cornerHeight:17,transform:nil))
                        c.setFillColor(tint(0xffffff,0.97))
                        c.setStrokeColor(tint(ink[i],0.16))
                        c.setLineWidth(0.7)
                        c.drawPath(using:.fillStroke)
                        text(line,210,19,14,"PingFangSC-Medium")
                        c.restoreGState()
                    }
                    text("0\(i+1)   /   04",210,386,11,"Georgia-Italic",0.78)
                    text(labels[i],210,404,17,"Songti SC Bold")
                    if let cursor {
                        c.saveGState()
                        c.translateBy(x:cursor.x,y:cursor.y)
                        c.setAlpha(ease(0,0.19)*(1-ease(seconds[i]-0.40,seconds[i]-0.08)))
                        let points:[CGPoint] = [CGPoint(x:0,y:0),CGPoint(x:0,y:18),CGPoint(x:4.6,y:13.5),
                                                CGPoint(x:8.5,y:21.5),CGPoint(x:12,y:19.7),
                                                CGPoint(x:8.3,y:12.3),CGPoint(x:14.3,y:12.3)]
                        c.addLines(between:points)
                        c.closePath()
                        c.setLineJoin(.round)
                        c.setLineWidth(1.4)
                        c.setFillColor(tint(0x382f29))
                        c.setStrokeColor(tint(0xffffff))
                        c.drawPath(using:.fillStroke)
                        c.restoreGState()
                    }
                    NSGraphicsContext.restoreGraphicsState()
                    c.restoreGState()
                    if stills && sample { try png(c,output.appendingPathComponent("\(i)-\(j).png")) }
                    if let buffer {
                        CVPixelBufferUnlockBaseAddress(buffer,[])
                        try movie?.append(next+j,buffer:buffer)
                    }
                }
            }
            next += frames
        }
        try movie?.finish()
    }
}
