import AppKit

// Coordinates in the original artwork are measured down from the top left.
struct SpringAtlas {
    static let width = 464, height = 744
    static let cell = CGRect(x:0,y:0,width:width,height:height)
    static let space = CGColorSpace(name:CGColorSpace.sRGB)!
    static func surface() -> CGContext {
        CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                  space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
    }

    // Sole and collar registration is applied before tracking. The bitmap
    // and its landmarks must be in the same space even in a mirrored window.
    static let registration: [SpriteAction:[Int]] = [
        .headRead: [8,10,17,16,15,18], .headWalk: [0,3,2,4,9,9],
        .sideIdle: [0,-1,-3,-4,-4,-3], .sideWalk: [-10,1,6,2,4,6],
        .jumpUp: [0,-1,-5,-5,-4,-4], .nap: [0,-3,0,0,1,1],
        .breeze: [-1,-1,-2,-4,-4,-4], .dango: [0,-2,5,2,2,4]
    ]

    struct Cut {
        let center: CGPoint
        let outline: CGPath
        init(_ x: Double, _ y: Double, _ vertices: [Double]) {
            center = CGPoint(x:x,y:y)
            let p = CGMutablePath()
            p.move(to:CGPoint(x:vertices[0],y:vertices[1]))
            for i in stride(from:2,to:vertices.count,by:2) {
                p.addLine(to:CGPoint(x:vertices[i],y:vertices[i+1]))
            }
            p.closeSubpath()
            outline = p
        }
    }
    static let cuts = [
        Cut(347,630,[270,536,445,536,445,720,279,720,279,666,264,646]),
        Cut(361,420,[341,347,444,347,444,550,307,550,299,465,281,422,283,408,305,389,319,369]),
        Cut(330,108,[239,20,429,20,429,219,347,219,300,149,293,143,268,136,243,119])
    ]

    final class Cel {
        let pixels: CGImage
        let body: CGContext
        let shift: Int
        var data: UnsafeMutablePointer<UInt32> { body.data!.assumingMemoryBound(to:UInt32.self) }

        init(_ image: CGImage, frame: SpriteFrame) {
            pixels = image
            shift = registration[frame.row]![frame.column]
            body = surface()
            body.translateBy(x:CGFloat(shift),y:CGFloat(height))
            body.scaleBy(x:1,y:-1)
            if frame.row == .jumpUp && frame.column < 3 {
                body.addRect(cell)
                body.addPath(cuts[frame.column].outline)
                body.clip(using:.evenOdd)
            }
            body.translateBy(x:0,y:CGFloat(height))
            body.scaleBy(x:1,y:-1)
            body.draw(image,in:cell)
        }

        func contains(_ local: CGPoint) -> Bool {
            guard cell.contains(local) else { return false }
            let col = Int(local.x) + shift
            return col >= 0 && col < width && data[Int(local.y)*width+col] >> 24 > 66
        }
        private lazy var full = NSBitmapImageRep(cgImage:pixels)
        func containsCat(_ point: CGPoint) -> Bool {
            cell.contains(point) && (full.colorAt(x:Int(point.x),y:Int(point.y))?.alphaComponent ?? 0) > 0.26
        }
    }

    let clips: [SpriteAction:[Cel]]
    subscript(_ f: SpriteFrame) -> Cel { clips[f.row]![f.column] }

    init?(directory: URL) {
        var atlas = [SpriteAction:[Cel]]()
        for sheet in SpriteAction.sheets {
            let file = directory.appendingPathComponent(sheet.file+".png")
            guard let source = CGImageSourceCreateWithURL(file as CFURL,nil),
                  let image = CGImageSourceCreateImageAtIndex(source,0,nil),
                  image.width == Self.width*6, image.height == Self.height*4 else { return nil }
            for (row,action) in sheet.rows.enumerated() {
                var frames = [Cel]()
                for col in 0..<6 {
                    let rect = Self.cell.offsetBy(dx:CGFloat(Self.width*col),dy:CGFloat(Self.height*row))
                    guard let crop=image.cropping(to:rect) else { return nil }
                    frames.append(Cel(crop,frame:SpriteFrame(action,col)))
                }
                atlas[action] = frames
            }
        }
        clips = atlas
    }
}

extension SpriteFrame {
    var tag: String { row.rawValue + "-" + String(column) }
    static func trackName(_ a: SpriteFrame, _ b: SpriteFrame) -> String { a.tag + "_" + b.tag }
}
