import AVFoundation
import AppKit
import ImageIO
import UniformTypeIdentifiers

let color = CGColorSpace(name: CGColorSpace.sRGB)!
func surface(_ width: Int, _ height: Int) -> CGContext {
  CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8,
    bytesPerRow: width * 4, space: color,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
}
func read(_ name: String) -> CGImage {
  CGImageSourceCreateImageAtIndex(
    CGImageSourceCreateWithURL(URL(fileURLWithPath: name) as CFURL, nil)!, 0, nil)!
}
func save(_ img: CGImage, _ name: String) {
  let dest = CGImageDestinationCreateWithURL(
    URL(fileURLWithPath: name) as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(dest, img, nil)
  CGImageDestinationFinalize(dest)
}

let looks = "夏目桌宠.app/Contents/Resources/Looks/"
let plate = read(looks + "spring-4.png")
let legs = read("Tools/WalkPreview/legs.png")
let w = 546
let h = 927
extension CGContext {
  func pivot(_ x: Double, _ y: Double, _ r: Double) {
    translateBy(x: x, y: y)
    rotate(by: r)
    translateBy(x: -x, y: -y)
  }
  func art(_ image: CGImage, _ rect: CGRect) {
    saveGState()
    translateBy(x: 0, y: rect.minY + rect.maxY)
    scaleBy(x: 1, y: -1)
    draw(image, in: rect)
    restoreGState()
  }
  func cut(_ p: [Double]) {
    beginPath()
    move(to: CGPoint(x: p[0], y: p[1]))
    for i in stride(from: 2, to: p.count, by: 2) { addLine(to: CGPoint(x: p[i], y: p[i + 1])) }
    closePath()
    clip()
  }
  func part(_ path: [Double]) {
    saveGState()
    cut(path)
    art(plate, CGRect(x: 0, y: 0, width: w, height: h))
    restoreGState()
  }
}
let top = surface(w, h)
top.translateBy(x: 0, y: 927)
top.scaleBy(x: 1, y: -1)
// Paint only the small fingertip hidden by the cat in the source pose.
top.setStrokeColor(red: 0.28, green: 0.19, blue: 0.14, alpha: 1)
top.setFillColor(red: 0.976, green: 0.827, blue: 0.704, alpha: 1)
top.setLineWidth(3.8)
top.move(to: CGPoint(x: 366, y: 597))
top.addQuadCurve(to: CGPoint(x: 370, y: 627), control: CGPoint(x: 358, y: 616))
top.addQuadCurve(to: CGPoint(x: 399, y: 600), control: CGPoint(x: 395, y: 642))
top.addLine(to: CGPoint(x: 386, y: 583))
top.closePath()
top.drawPath(using: .fillStroke)
top.part([
  0, 0, 546, 0, 546, 566, 412, 590, 401, 606, 388, 596, 381, 593, 374, 597, 368, 609, 360, 619, 351,
  623, 348, 644, 336, 661, 294, 667, 295, 687, 113, 687, 0, 655,
])
let src = top.data!.assumingMemoryBound(to: UInt32.self)
let warped = surface(w, h)
let upper = warped.data!.assumingMemoryBound(to: UInt32.self)
func body(_ t: Double, _ drive: Double) {
  var v = [Float]()
  func ease(_ a: Double) -> Double {
    let x = min(1, max(0, a))
    return x * x * (3 - 2 * x)
  }
  for j in 0...60 {
    for i in 0...48 {
      let x = Double(i) * 546 / 48
      let y = Double(j) * 927 / 60
      let a = ease((226 - x) / 85) * ease((y - 327) / 232)
      let b = ease((x - 288) / 77) * ease((y - 319) / 249)
      let slide = drive * (-12 * a + 24 * b) * cos(t - 0.15)
      let lift = drive * (-2 * a + 2 * b) * sin(t - 0.17)
      let hip = ease((y - 341) / 212) * ease((692 - y) / 48)
      v += [Float(slide * ease((666 - y) / 53)), Float(lift + hip * 2.2 * sin(2 * t))]
    }
  }
  drawPetWarp(src, upper, Int32(w), Int32(h), v, 48, 60)
  // Every pixel in the original head must be retained before compositing.
  precondition(memcmp(upper, src, w * 300 * 4) == 0, "Face or hair changed")
}
func draw(_ ctx: CGContext, phase: Double, speed: Double) {
  let k = Int((phase + 0.5).rounded(.down)) % 16
  let r = phase * Double.pi / 8
  let block = legs.cropping(to: CGRect(x: k % 4 * 240, y: k / 4 * 264, width: 240, height: 264))!
  let last = [249.0, 249, 247, 247, 250, 250, 250, 249, 247, 247, 247, 247, 245, 245, 245, 245][k]
  let sc = 1.19
  let foot = 921.0 - last * sc
  ctx.interpolationQuality = .high
  ctx.saveGState()
  // Screen-space registration of the supporting shoe (not the airborne shoe).
  let planted = [152.0, 141, 134, 121, 113, 104, 94, 89, 182, 176, 171, 157, 142, 135, 120, 107]
  let sub = phase - (phase + 0.5).rounded(.down)
  let start = k < 8 ? 245.0 : 280.0
  let stride = 42 * (3 - 0.28) * 927 / 372 / 32
  let center = start - (Double(k % 8) + sub) * stride
  let scaleX = 1.27
  let off = center - scaleX * planted[k]
  body(r, speed)
  let trouser = surface(546, 927)
  trouser.translateBy(x: 0, y: 927)
  trouser.scaleBy(x: 1, y: -1)
  trouser.interpolationQuality = .high
  trouser.art(block, CGRect(x: off, y: foot, width: 240 * scaleX, height: 264 * sc))
  let px = trouser.data!.assumingMemoryBound(to: UInt32.self)
  // At the handoff both soles should touch down in the same place across cels.
  // Adjust the free leg up to the gap between the shoes, never the planted leg.
  // Each entry tracks the start of the open space between the calves, the
  // change along the shin, the final translation and the inner edge of the shoe.
  // The cut follows the back edge of the stationary shoe at sub-frame positions.
  let marks: [Int: (from: Int, rise: Int, shift: Int, edge: Int)] = [
    7: (737, 108, -10, 238),
    8: (745, 132, 22, 219),
    9: (792, 74, 41, 213),
    10: (792, 75, 40, 201),
    11: (818, 51, 19, 194),
  ]
  if let m = marks[k] {
    let edge = m.edge - Int((sub * stride).rounded())
    for y in m.from..<h {
      let line = px.advanced(by: y * w)
      let fraction = min(1, Double(y - m.from) / Double(m.rise))
      let shift = Int((Double(abs(m.shift)) * fraction).rounded())
      if shift == 0 { continue }
      if m.shift > 0 {
        memmove(line.advanced(by: shift), line, (edge - shift) * 4)
      } else {
        let cut = y > 884 ? min(edge + 13, edge + 2 * (y - 884) / 3) : edge
        memmove(line.advanced(by: cut - shift), line.advanced(by: cut), (420 - cut) * 4)
      }
    }
  }
  func match(_ y: Int) -> (Int, Int) {
    var x1 = 400
    var x2 = 0
    for x in 60...363 where (px[y * w + x] >> 24) > 115 {
      x1 = min(x, x1)
      x2 = max(x, x2)
    }
    return (x1, x2)
  }
  let edges = match(700)
  let t = surface(w, h)
  let dest = t.data!.assumingMemoryBound(to: UInt32.self)
  memcpy(dest, upper, w * 673 * 4)
  // Match the width of the two trouser contours at the thigh, preserving the original waistband.
  for y in 664..<h {
    if y >= 700 {
      memcpy(dest.advanced(by: y * w), px.advanced(by: y * w), w * 4)
      continue
    }
    let f = Double(y - 664) / 36
    let x0 = (1 - f) * 140 + Double(edges.0) * f
    let x1 = (1 - f) * 294 + Double(edges.1) * f
    for x in 0..<w {
      let u = (Double(x) - x0) / (x1 - x0)
      let a = Int((140 + u * 154).rounded())
      let b = Int((Double(edges.0) + u * Double(edges.1 - edges.0)).rounded())
      if u < -0.02 || u > 1.02 || b < 0 || b >= w || a < 0 || a >= w {
        dest[y * w + x] = 0
        continue
      }
      let orig = upper[(664 + (y - 664) / 2) * w + a]
      let next = px[700 * w + b]
      let shade = Float(f * f * (3 - 2 * f))
      var value = UInt32(0)
      for c in [0, 8, 16, 24] {
        let l = Float((orig >> c) & 255)
        let b = Float((next >> c) & 255)
        value |= UInt32(l + shade * (b - l)) << c
      }
      dest[y * w + x] = value
    }
  }
  ctx.art(t.makeImage()!, CGRect(x: 0, y: 0, width: 546, height: 927))
  ctx.restoreGState()
  let hop = pow(sin(2 * r), 2) * speed
  ctx.saveGState()
  ctx.translateBy(x: 11 + 4 * sin(2 * r) * speed, y: 4 - 12 * hop)
  ctx.pivot(421, 894, 0.024 * sin(2 * r) * speed)
  ctx.part([
    318, 711, 333, 710, 328, 676, 354, 642, 364, 618, 371, 602, 379, 593, 385, 594, 409, 615, 471,
    598, 546, 590, 546, 927, 304, 927, 304, 743,
  ])
  ctx.restoreGState()
}

func animate(_ frame: Int, _ ctx: CGContext) {
  // Integrate a smooth start and stop. Use the same distance for the foot contacts.
  let t = Double(frame) * 3 / 179
  let q = min(t, 3 - t)
  let u = min(1, q / 0.28)
  let v = u * u * (3 - 2 * u)
  let first = q < 0.28 ? 0.28 * (pow(u, 3) - 0.5 * pow(u, 4)) : q - 0.14
  let f = (t <= 1.5 ? first : 2.72 - first) / 2.72
  let phase = 5.0 + 32 * f
  ctx.saveGState()
  ctx.translateBy(x: 0, y: 640)
  ctx.scaleBy(x: 1, y: -1)
  ctx.setFillColor(red: 0.79, green: 0.856, blue: 0.89, alpha: 1)
  ctx.fill(CGRect(x: 0, y: 0, width: 960, height: 640))
  let scale = 0.58
  let dx = 480 - 273 * scale + (f - 0.5) * 42 * 2.72 * 927 / 372 * scale
  ctx.translateBy(x: dx, y: 50)
  ctx.scaleBy(x: scale, y: scale)
  ctx.setFillColor(red: 0.20, green: 0.28, blue: 0.31, alpha: 0.13)
  ctx.fillEllipse(in: CGRect(x: 85, y: 907, width: 243, height: 26))
  ctx.fillEllipse(in: CGRect(x: 342, y: 906, width: 184, height: 22))
  draw(ctx, phase: phase, speed: v)
  ctx.restoreGState()
}

guard CommandLine.arguments.count == 2 else {
  print("Provide a new MP4 output path")
  exit(1)
}
let mp4URL = URL(fileURLWithPath: CommandLine.arguments[1])
let compare = surface(1080, 456)
compare.setFillColor(red: 0.91, green: 0.935, blue: 0.943, alpha: 1)
compare.fill(CGRect(x: 0, y: 0, width: 1080, height: 456))
compare.interpolationQuality = .high
for j in 0..<4 {
  let pic = read(looks + "spring-\(j+1).png")
  let ww = Double(pic.width) / Double(pic.height) * 390
  compare.draw(pic, in: CGRect(x: Double(135 + j * 270) - ww / 2, y: 34, width: ww, height: 390))
}
save(
  compare.makeImage()!, mp4URL.deletingLastPathComponent().appendingPathComponent("春装四款原画.png").path
)
let writer = try AVAssetWriter(outputURL: mp4URL, fileType: .mp4)
let input = AVAssetWriterInput(
  mediaType: .video,
  outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 960, AVVideoHeightKey: 640,
    AVVideoCompressionPropertiesKey: [
      AVVideoAverageBitRateKey: 6_600_000, AVVideoMaxKeyFrameIntervalKey: 15,
      AVVideoAllowFrameReorderingKey: false,
    ],
  ])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(
  assetWriterInput: input,
  sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: 960, kCVPixelBufferHeightKey as String: 640,
    kCVPixelBufferCGImageCompatibilityKey as String: true,
    kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
  ])
writer.add(input)
guard writer.startWriting() else {
  print("encoder", writer.error as Any)
  exit(2)
}
writer.startSession(atSourceTime: .zero)
for i in 0..<180 {
  while !input.isReadyForMoreMediaData {
    if writer.status == .failed {
      print("failed", writer.error as Any)
      exit(3)
    }
    Thread.sleep(forTimeInterval: 0.002)
  }
  autoreleasepool {
    var out: CVPixelBuffer?
    let status = CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &out)
    precondition(status == kCVReturnSuccess)
    let px = out!
    CVPixelBufferLockBaseAddress(px, [])
    let ctx = CGContext(
      data: CVPixelBufferGetBaseAddress(px), width: 960, height: 640, bitsPerComponent: 8,
      bytesPerRow: CVPixelBufferGetBytesPerRow(px), space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
        | CGBitmapInfo.byteOrder32Little.rawValue)!
    animate(i, ctx)
    CVPixelBufferUnlockBaseAddress(px, [])
    if !adaptor.append(px, withPresentationTime: CMTime(value: Int64(i), timescale: 60)) {
      print("encoding error", writer.error as Any)
      exit(4)
    }
  }
}
input.markAsFinished()
let finish = DispatchSemaphore(value: 0)
writer.finishWriting { finish.signal() }
finish.wait()
print("status", writer.status.rawValue, writer.error as Any)
precondition(writer.status == .completed)
