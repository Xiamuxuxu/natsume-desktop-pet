import AppKit

// All layers are from the selected Looks/summer-N.png. The same layers stay
// on screen when the pose finishes, including the fan at its resting angle.
private func surface(_ w:Int, _ h:Int) -> CGContext {
    let c = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                      space:CGColorSpace(name:CGColorSpace.sRGB)!,
                      bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
    c.translateBy(x:0,y:CGFloat(h))
    c.scaleBy(x:1,y:-1)
    return c
}

private func outline(_ points:[CGFloat]) -> CGMutablePath {
    let path=CGMutablePath()
    path.move(to:CGPoint(x:points[0],y:points[1]))
    for i in stride(from:2,to:points.count,by:2) {
        path.addLine(to:CGPoint(x:points[i],y:points[i+1]))
    }
    return path
}

private extension CGContext {
    func paint(_ art:CGImage, x:CGFloat=0, y:CGFloat=0) {
        saveGState()
        translateBy(x:x,y:y+CGFloat(art.height))
        scaleBy(x:1,y:-1)
        draw(art,in:CGRect(x:0,y:0,width:art.width,height:art.height))
        restoreGState()
    }

    func removePart(_ contour:CGPath) {
        saveGState()
        addPath(contour)
        clip()
        clear(contour.boundingBox)
        restoreGState()
    }

    // Continue contours underneath a moving prop only. The original face,
    // hand, fingernails, fan ribs, clothing and shading remain in the artwork.
    func behind(_ points:[CGFloat], _ rgb:UInt32, edge:[CGFloat]=[], pen:CGFloat=3) {
        setFillColor(red:CGFloat(rgb>>16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
        addPath(outline(points))
        fillPath()
        if !edge.isEmpty {
            setLineCap(.round)
            setLineJoin(.round)
            setLineWidth(pen)
            setStrokeColor(red:0.18,green:0.11,blue:0.08,alpha:1)
            addPath(outline(edge))
            strokePath()
        }
    }
}

private struct Cutout {
    let art:CGImage
    let origin:CGPoint
    let mask:CGContext
    var transform=CGAffineTransform.identity

    init(_ source:CGImage, _ path:CGPath) {
        let r=path.boundingBoxOfPath.integral
        origin=r.origin
        let c=surface(Int(r.width),Int(r.height))
        c.translateBy(x:-r.minX,y:-r.minY)
        c.addPath(path)
        c.clip()
        c.paint(source)
        mask=c
        art=c.makeImage()!
    }

    func paint(_ c:CGContext) {
        c.saveGState()
        c.concatenate(transform)
        c.paint(art,x:origin.x,y:origin.y)
        c.restoreGState()
    }

    func contains(_ p:CGPoint) -> Bool {
        let q=p.applying(transform.inverted())
        let x=Int(floor(q.x-origin.x)), y=Int(floor(q.y-origin.y))
        guard x>=0, x<art.width, y>=0, y<art.height else { return false }
        return mask.data!.load(fromByteOffset:y*mask.bytesPerRow+4*x+3,as:UInt8.self)>40
    }
}

final class SummerActor {
    let base: CGImage
    let size:UV
    private let grip:CGPoint
    private let lips:CGRect?
    private var fan:Cutout
    private var melon, forearm:Cutout?
    private var joints=[SummerVertex]()

    init(look:Int, image art:CGImage) {
        size=UV(Float(art.width),Float(art.height))
        let mouths:[CGRect?]=[nil,CGRect(x:246,y:320,width:79,height:38),
                              CGRect(x:262,y:307,width:61,height:42),
                              CGRect(x:155,y:241,width:59,height:38)]
        lips=mouths[look]
        let body=surface(art.width,art.height)
        body.paint(art)
        let fanMask:CGPath
        switch look {
        case 0:
            grip=CGPoint(x:125,y:521)
            fanMask=outline([69,350,178,350,196,369,214,379,229,390,242,404,
                             252,419,260,440,261,453,255,469,244,489,231,501,
                             213,514,192,521,167,526,138,524,130,522,119,518,
                             102,504,72,477])
            body.removePart(fanMask)
            body.removePart(outline([157,357,197,369,220,383,260,426,263,461,243,497,215,516,178,532,142,526,149,491]))
            body.behind([192,359,234,372,259,406,276,425,244,413,217,396,197,375],0xffe6ca,
                        edge:[192,357,196,372,212,388,232,404,249,414,270,423])
            body.behind([190,519,217,484,249,456,275,447,250,490,221,515],0xf6f7f3,
                        edge:[181,531,209,496,236,471,262,453])
        case 1:
            grip=CGPoint(x:228,y:576)
            fanMask=outline([194,523,196,503,203,482,214,469,230,459,249,454,275,455,296,465,
                             311,478,323,494,331,515,330,539,322,557,308,571,
                             285,581,267,585,245,584,232,581,218,573,202,553])
            body.removePart(fanMask)
            // Shirt panel and button line hidden by the fan at rest.
            body.behind([191,522,194,494,208,468,230,455,256,453,280,457,303,469,319,485,
                         333,509,332,543,313,574,287,587,244,587,216,575,200,554],0xfff8e8)
            body.behind([275,458,280,461,279,583,275,587],0xeaddc4,
                        edge:[276,459,272,495,275,546,278,583],pen:1.7)
            body.behind([210,567,235,576,278,579,317,560,296,578,274,583,238,581],0xeee2cc)
            let fruit=outline([330,385,369,375,393,367,411,369,441,356,503,341,505,423,
                               469,463,444,480,436,496,398,484,401,460,373,455,
                               353,443,339,425,330,406])
            let arm=outline([397,489,404,481,438,486,431,498,415,552,397,572,373,578,
                             356,560,366,540,377,516])
            melon=Cutout(art,fruit)
            forearm=Cutout(art,arm)
            body.removePart(fruit)
            body.removePart(outline([390,494,399,451,467,451,423,558,398,581,366,581,351,559,358,535]))
            body.behind([329,401,346,412,361,438,375,464,364,460,343,427,330,418],0xfff4dc,
                        edge:[328,401,346,410,360,437,373,467,390,491])
            body.behind([352,540,367,517,381,503,391,493,397,500,400,520,403,539,395,565,
                         383,574,367,566],0xffdfbc,
                        edge:[350,540,361,559,375,572,383,574,394,566,402,543,398,507,393,493])
            body.behind([361,517,380,497,385,487,394,492,379,503],0xfff4dc,
                        edge:[370,464,391,492,394,496,382,501,369,511])
        case 2:
            grip=CGPoint(x:427,y:445)
            fanMask=outline([323,377,323,358,331,340,344,323,362,310,380,307,408,301,
                             487,290,491,425,451,439,434,447,419,447,388,446,
                             363,438,345,423,330,402])
            body.removePart(fanMask)
            body.removePart(outline([320,355,336,327,385,303,466,325,470,418,446,441,
                                     414,450,376,445,345,429,325,403]))
            body.behind([317,344,341,323,378,297,375,314,353,337,326,354,307,362],0xffe7ce,
                        edge:[309,361,332,350,355,335,374,316,380,301])
            body.behind([304,375,330,387,350,404,372,441,347,435,324,407],0xf2f5f3,
                        edge:[310,378,329,386,346,404,374,444])
        default:
            grip=CGPoint(x:43,y:368)
            fanMask=outline([-1,228,89,228,104,249,119,256,132,269,142,282,149,302,
                             145,323,137,340,126,351,106,363,86,370,56,371,
                             44,370,34,362,2,336])
            body.removePart(fanMask)
            body.removePart(outline([56,243,103,248,132,268,149,296,144,333,126,358,86,374,56,370]))
            body.behind([103,242,130,255,146,277,154,286,133,279,117,268,104,252],0xffe5cd,
                        edge:[103,242,104,250,114,263,133,277,150,285],pen:2.3)
            body.behind([97,370,114,340,145,313,164,310,148,344,124,360],0xf1f4f3,
                        edge:[95,373,114,346,132,326,152,310],pen:2.3)
        }
        fan=Cutout(art,fanMask)
        base=body.makeImage()!
    }

    func addVertex(_ p:UV, look:Int) {
        joints.append(SummerVertex(look,at:p,size:size))
    }

    func offset(_ i:Int, pose:SummerPose) -> UV { joints[i].offset(pose) }

    // Compress the original mouth around its smile arc. Reuse the skin and
    // darkest lip colour from each column, including on subpixel closures.
    func smile(_ amount:Float, in face:CGContext, from source:CGContext, padding:Int) {
        guard amount>0, let lips else { return }
        let sx=Float(face.width-2*padding)/size.x, sy=Float(face.height-2*padding)/size.y
        let x0=Int(Float(lips.minX)*sx)+padding, x1=Int(Float(lips.maxX)*sx)+padding
        let y0=Int(Float(lips.minY)*sy)+padding, y1=Int(Float(lips.maxY)*sy)+padding
        let src=source.data!.assumingMemoryBound(to:UInt8.self)
        let dst=face.data!.assumingMemoryBound(to:UInt8.self)
        let stride=face.bytesPerRow
        let open=1-0.96*amount, shut=idleEase((amount-0.74)/0.24)
        for x in x0...x1 {
            let u=Float(x-x0)/Float(x1-x0)
            let feather=idleEase(min(u,1-u)*9)
            let arc=Float(y0)+(0.44+0.15*sin(.pi*u))*Float(y1-y0)
            let first=y0*stride+4*x
            var ink=first
            for y in y0...y1 {
                let i=y*stride+4*x
                if src[i+1]<src[ink+1] { ink=i }
            }
            for y in y0...y1 {
                let delta=Float(y)-arc
                let row=min(Float(y1),max(Float(y0),arc+delta/open))
                let a=Int(row)*stride+4*x, b=min(y1,Int(row)+1)*stride+4*x
                let blend=row-Float(Int(row))
                let line=min(1,max(0,0.55+sy*1.1-abs(delta)))
                for k in 0..<3 {
                    let original=Float(src[a+k])*(1-blend)+Float(src[b+k])*blend
                    let upper=Float(src[first+k]), lower=Float(src[y1*stride+4*x+k])
                    let skin=upper+(lower-upper)*Float(y-y0)/Float(y1-y0)
                    let closed=skin*(1-line)+Float(src[ink+k])*line
                    let value=original*(1-shut)+closed*shut
                    let old=Float(src[y*stride+4*x+k])
                    dst[y*stride+4*x+k]=UInt8(clamping:Int((old+(value-old)*feather).rounded()))
                }
            }
        }
    }

    // Carry the grip along with the actual deformed wrist. The fan and
    // watermelon stay rigid, even when they sweep across the moving face.
    func pose(_ v:SummerPose?, project:(UV)->UV) {
        func position(_ p:CGPoint) -> CGPoint {
            let q=project(UV(Float(p.x),Float(p.y))/size)*size
            return CGPoint(x:CGFloat(q.x),y:CGFloat(q.y))
        }
        let hand=position(grip)
        fan.transform=CGAffineTransform(translationX:hand.x,y:hand.y)
            .rotated(by:v?.fan ?? 0).translatedBy(x:-grip.x,y:-grip.y)
        guard melon != nil else { return }
        let t=v?.bite ?? 0
        let pivot=CGPoint(x:382,y:548), wrist=CGPoint(x:419,y:483)
        let elbow=position(pivot), palm=position(wrist)
        let end=CGPoint(x:palm.x-111*t,y:palm.y-25*t-9*sin(.pi*t))
        let a=atan2(wrist.y-pivot.y,wrist.x-pivot.x)
        let b=atan2(end.y-elbow.y,end.x-elbow.x)
        let extensionRatio=hypot(end.x-elbow.x,end.y-elbow.y)/hypot(wrist.x-pivot.x,wrist.y-pivot.y)
        forearm?.transform=CGAffineTransform(translationX:elbow.x,y:elbow.y)
            .rotated(by:b).scaledBy(x:extensionRatio,y:1).rotated(by:-a)
            .translatedBy(x:-pivot.x,y:-pivot.y)
        melon?.transform=CGAffineTransform(translationX:end.x,y:end.y)
            .rotated(by:-0.14*t).translatedBy(x:-wrist.x,y:-wrist.y)
    }

    func draw(in output:CGContext, bounds:CGRect) {
        output.saveGState()
        output.translateBy(x:bounds.minX,y:bounds.maxY)
        output.scaleBy(x:bounds.width/CGFloat(size.x),y:-bounds.height/CGFloat(size.y))
        output.interpolationQuality = .high
        forearm?.paint(output)
        melon?.paint(output)
        fan.paint(output)
        output.restoreGState()
    }

    func contains(_ point:UV) -> Bool {
        let p=CGPoint(x:CGFloat(point.x*size.x),y:CGFloat(point.y*size.y))
        return fan.contains(p) || melon?.contains(p)==true || forearm?.contains(p)==true
    }
}

