// swiftc -O Sources/SpringStrollPose.swift Tools/BakeStrollFlow.swift -o /tmp/bake-flow
// /tmp/bake-flow Assets/Stroll Assets/Stroll/Flow.lzfse
// Run only when the source drawings change. Playback does not need Vision.
import AppKit
import Vision
import simd

private typealias V = SIMD2<Float>
private let width = 450, height = 580
private let count = StrollFilm.cells
private let strideX = StrollFilm.columns+1

private func flow(_ a:CGImage,_ b:CGImage) throws -> [V] {
    let request = VNGenerateOpticalFlowRequest(targetedCGImage:b,options:[:])
    request.revision = VNGenerateOpticalFlowRequestRevision1
    request.computationAccuracy = .high
    request.outputPixelFormat = kCVPixelFormatType_TwoComponent32Float
    try VNImageRequestHandler(cgImage:a,options:[:]).perform([request])
    let map = request.results![0].pixelBuffer
    CVPixelBufferLockBaseAddress(map,.readOnly)
    defer { CVPixelBufferUnlockBaseAddress(map,.readOnly) }
    precondition(CVPixelBufferGetWidth(map)==width && CVPixelBufferGetHeight(map)==height)
    var data = [V]()
    data.reserveCapacity(width*height)
    for y in 0..<height {
        let row = CVPixelBufferGetBaseAddress(map)! + y*CVPixelBufferGetBytesPerRow(map)
        data.append(contentsOf:UnsafeBufferPointer(start:row.assumingMemoryBound(to:V.self),count:width))
    }
    return data
}

// Project both directions to the midpoint. A small spatial filter stops
// a single flickering outline from steering its neighbours.
private func field(_ a:[V],_ b:[V]) -> [V] {
    func read(_ map:[V], _ xy:V) -> V {
        let p = SIMD2<Int>(simd_clamp(xy,V(1,1),V(448,578)).rounded(.toNearestOrEven))
        let k = p.y*width+p.x
        return (map[k]*4 + map[k-1]+map[k+1]+map[k-width]+map[k+width])/8
    }
    var result = [V](repeating:.zero,count:count)
    for j in 0..<count {
        let p = V(Float((j%strideX)*5),Float((j/strideX)*5))
        var f = read(a,p), g = read(b,p)
        for _ in 0..<2 {
            f = read(a,p-0.5*f)
            g = read(b,p-0.5*g)
        }
        result[j] = (f-g)*0.5
    }
    let raw = result
    for j in strideX..<(count-strideX) where j%strideX>0 && j%strideX<strideX-1 {
        let neighbours = raw[j-1]+raw[j+1]+raw[j-strideX]+raw[j+strideX]
        result[j] = (raw[j]*6 + neighbours)/10
    }
    return result
}

// One motion field for the cut between the two supplied takes. Each pair
// follows the same ink feature on 236 and 032. Never reverse the gaze.
private typealias Match=(Float,Float,Float,Float)
private func join() -> [V] {
    let boy:[Match] = [
        (121,192,108,214),(91,206,81,215),(56,221,34,239),(79,234,57,256),
        (36,261,18,288),(173,253,174,261),(150,237,133,225),(147,295,151,320),
        (69,287,60,323),(99,284,89,311),(136,285,134,310),(116,297,111,330),
        (109,309,109,338),(111,320,107,350),(86,327,90,352),
        (65,332,53,359),(127,329,132,361),(86,363,95,391),
        (58,367,24,402),(50,402,16,432),(48,430,21,461),(52,440,27,476),
        (60,435,41,460),(83,434,85,465),(78,404,88,432),
        (112,367,128,390),(136,370,148,396),(110,407,141,422),
        (121,411,157,422),(120,432,166,438),(131,429,175,439),
        (118,443,149,462),(163,439,158,473),(128,455,136,479),
        (54,453,54,474),(45,483,51,498),(76,483,87,502),
        (60,508,62,513),(73,532,70,533),(58,537,44,531),
        (45,554,42,553),(68,555,66,564),(89,477,94,476),(126,475,140,483),
        (107,501,123,505),(94,538,109,538),(123,539,134,539),
        (84,560,109,558),(104,566,122,566),(120,562,140,562)
    ]
    let cat:[Match] = [
        (265,406,278,388),(335,419,345,400),(304,426,311,411),
        (233,461,240,454),(246,443,254,437),(284,451,291,442),
        (258,465,269,459),(272,509,283,497),(328,473,340,465),
        (379,445,382,435),(416,468,419,460),(264,548,277,559),
        (320,562,307,564),(389,562,392,563)
    ]
    return (0..<count).map { j -> V in
        let p=V(Float(j%strideX)*5,Float(j/strideX)*5)
        var sum=V.zero,weight:Float=0
        for (x,y,u,v) in p.x>201 ? cat:boy {
            let a=V(x,y), b=V(u,v)
            let d=simd_distance_squared(p,(a+b)*0.5)+36
            let w:Float=1/(d*d)
            weight+=w
            sum+=w*(b-a)
        }
        return sum/weight
    }
}

// Sole, free ankle and paw centres, every other frame of video22.
// A narrow shoe or a white paw moving in front of another is too small for
// patch matching. Move each in its own direction right through the crossing.
private let feet:[[Float]] = [
    [56,552,146,548,258,552,319,556,351,557,411,550],
    [71,557,144,541,268,556,314,551,359,557,406,546],
    [82,557,139,536,279,557,304,549,366,559,398,551],
    [93,557,126,532,286,557,296,546,377,556,393,551],
    [105,557,104,530,298,555,281,546,385,556,380,552],
    [119,557,92,539,315,552,274,542,391,553,369,549],
    [129,557,69,547,309,549,282,548,400,550,367,553],
    [139,556,46,550,303,548,290,552,398,549,364,556],
    [148,555,41,552,289,544,301,556,387,547,372,558],
    [155,549,46,555,273,545,308,556,377,549,386,556],
    [158,543,58,556,262,542,315,556,357,549,402,555],
    [150,533,70,556,261,549,327,557,355,554,402,552],
    [133,528,81,556,269,552,315,555,366,557,393,549],
    [113,534,92,555,279,557,306,551,375,556,386,549],
    [94,544,100,556,289,557,294,549,384,556,379,550],
    [70,547,115,556,298,556,282,546,392,555,369,549],
    [50,550,125,554,311,553,276,544,399,553,365,552],
    [44,552,133,552,305,551,284,550,410,553,353,554],
    [64,557,142,546,299,544,294,554,410,549,359,556],
    [76,557,138,539,284,544,302,556,398,546,370,556],
    [86,557,126,531,269,542,311,556,385,547,386,557],
    [94,557,108,530,261,540,319,556,370,550,399,555],
    [99,557,83,535,260,546,324,556,362,554,399,553],
    [102,557,64,545,263,551,317,555,366,556,392,550]
]
private func register(_ n:Int,_ field:inout [V]) {
    let k=(n-190)/2
    let a=feet[k], b=feet[k+1]
    let crest:[V]=[V(84,197),V(90,196),V(104,194),V(115,190),V(121,186),V(126,186),V(125,189)]
    let pins:[V]=[V(48,243),V(53,241),V(61,238),V(70,232),V(76,231),V(83,230),V(83,232)]
    for j in 0..<count {
        let p=V(Float(j%strideX)*5,Float(j/strideX)*5)
        if k<6 && p.x<195 {
            func guide(_ points:[V],_ inner:Float,_ outer:Float) {
                let u=points[k],v=points[k+1]
                let r=simd_distance(p,(u+v)*0.5)
                let t=max(0,min(1,(outer-r)/(outer-inner)))
                field[j] += ((v-u)-field[j])*(t*t*(3-2*t))
            }
            guide(crest,14,37);guide(pins,10,26)
        }
        let cat=p.x>210
        let t=max(0,min(1,cat ? (p.y-518)/32 : (p.y-453)/84))
        if t==0 {continue}
        var d=V.zero,wt:Float=0
        for i in stride(from:cat ? 4:0,to:cat ? 12:4,by:2) {
            let u=V(a[i],a[i+1]),v=V(b[i],b[i+1])
            let diff=p-(u+v)*0.5
            let h=diff.x*diff.x+diff.y*diff.y*0.28+(cat ? 35:55)
            let w=1/(h*h)
            d+=(v-u)*w
            wt+=w
        }
        field[j]+=(d/wt-field[j])*(t*t*(3-2*t))
    }
}

@main enum BakeStrollFlow {
    static func main() throws {
        let folder=URL(fileURLWithPath:CommandLine.arguments[1])
        let output=URL(fileURLWithPath:CommandLine.arguments[2])
        let poses=StrollFilm.poses
        let archive=try NSData(contentsOf:folder.appendingPathComponent("Reference047.lzfse"))!.decompressed(using:.lzfse) as Data
        let size=StrollFilm.bytesPerGrid
        precondition(archive.count==298*size && poses.count==300)
        func image(_ n:Int)->CGImage {
            NSImage(contentsOf:folder.appendingPathComponent(poses[n].file))!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        }
        let start=poses.firstIndex(where:{$0.position==40})!
        let end=poses.firstIndex(where:{$0.position==87})!
        var bytes=Data(archive[..<(start*size)])
        var fields=[[V]]()
        for i in start..<end {
            if i==end-1 {fields.append(join()); continue}
            let grid=try autoreleasepool {
                let a=image(i),b=image(i+1)
                return try field(flow(a,b),flow(b,a))
            }
            var pose=grid
            register(poses[i].index,&pose)
            fields.append(pose)
        }
        // At both ends use the original corrections to avoid introducing
        // a discontinuity. Keep all other original motion intervals verbatim.
        func correction(_ i:Int,_ j:Int)->V {
            if i==0 || i==fields.count {
                let offset = (i==0 ? (start-1)*size+6 : (end-1)*size+4)+j*8
                return V(Float(Int8(bitPattern:archive[offset])),Float(Int8(bitPattern:archive[offset+1])))/12
            }
            let height=Float(j/strideX)*5
            let weight=max(0.025,min(1,(518-height)/105))
            if i==fields.count-1 {return .zero}
            var delta=V.zero
            for (k,s) in [Float(0.26),0.105,0.035].enumerated() where i-1>=k && i+k<fields.count-1 {
                delta += s*(fields[i+k][j]-fields[i-1-k][j])
            }
            return delta*weight
        }
        for i in fields.indices {
            for j in 0..<count {
                var d=SIMD2<Int16>(clamping:SIMD2<Int>((fields[i][j]*32).rounded(.toNearestOrEven)))
                let u=correction(i,j),w=correction(i+1,j)
                var off=SIMD4<Int8>(clamping:SIMD4<Int>((SIMD4(u.x,u.y,w.x,w.y)*12).rounded(.toNearestOrEven)))
                withUnsafeBytes(of:&d){bytes.append(contentsOf:$0)}
                withUnsafeBytes(of:&off){bytes.append(contentsOf:$0)}
            }
        }
        bytes.append(archive[((end-1)*size)...])
        precondition(bytes.count==StrollFilm.gridCount*size)
        let packed=try (bytes as NSData).compressed(using:.lzfse)
        try (packed as Data).write(to:output,options:.atomic)
        print("Replaced intervals",start,"to",end-1,"from",StrollFilm.gridCount)
    }
}
