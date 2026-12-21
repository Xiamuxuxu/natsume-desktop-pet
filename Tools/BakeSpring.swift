import Foundation

@main enum BakeSpring {
    // Guide the large, partially occluded movements. All keys refer to
    // the registered atlas, before the desktop's size and direction transform.
    static func pins(_ a: SpriteFrame, _ b: SpriteFrame) -> [Float] {
        if a.row == .nap && b.row == .nap {
            switch (a.column,b.column) {
            case (0,1):
                return [162,182,160,279, 232,115,233,213, 222,265,232,347, 280,272,288,346,
                        216,317,221,402, 175,344,176,425, 150,490,154,548, 183,462,180,530,
                        298,493,317,496, 226,484,220,540, 194,580,220,584, 242,578,271,574,
                        186,664,188,664, 234,660,235,660, 319,620,319,620, 368,668,366,668]
            case (1,2):
                return [234,213,225,248, 232,347,220,382, 288,346,276,383, 219,404,210,446,
                        162,428,166,468,154,548,193,581, 180,530,224,572,317,496,248,582,
                        218,582,182,606, 270,573,265,606, 191,674,192,677,236,668,242,670,
                        318,620,342,621, 369,668,386,665]
            case (2,3), (2,4):
                return [224,248,216,269, 220,382,211,409, 277,382,267,412, 215,444,208,465,
                        194,581,180,606, 248,582,243,609, 182,608,149,633, 271,611,267,631,
                        194,676,181,682, 239,670,253,681, 344,622,334,635]
            default: return []
            }
        }
        return []
    }
    // In the two crouching drawings the bag passes behind the book and
    // the cover rotates into view. Lock each rigid prop to its painted
    // grip. Let the sleeve and trousers take up the change of pose.
    static func registerProps(_ track: inout [Int16], from: Int) {
        guard from < 3 else { return }
        let columns = SpringAtlas.width/4+1
        for row in 0...SpringAtlas.height/4 {
            for column in 0..<columns {
                let x=Double(column*4), y=Double(row*4)
                let i=2*(row*columns+column)
                var dx=Double(track[i])/64, dy=Double(track[i+1])/64
                func guide(_ u: Double, _ v: Double, _ weight: Double) {
                    dx += weight*(u-dx)
                    dy += weight*(v-dy)
                }
                func band(_ x: Double,_ a: Double,_ b: Double,_ margin: Double) -> Double {
                    SpritePlay.ease((x-a+margin)/margin)*SpritePlay.ease((b+margin-x)/margin)
                }
                switch from {
                case 0:
                    guide(0,68,band(x,110,200,41)*band(y,454,536,42))
                    guide(18,7,band(x,288,330,39)*band(y,464,515,39))
                case 1:
                    guide(-10,36,band(y,0,430,60))
                    guide(-8,36,band(x,115,341,55)*band(y,415,585,55))
                    guide(38+0.14*(y-550),39-0.13*(x-195),
                          band(x,163,237,82)*band(y,518,569,65))
                    guide(-17,46,band(x,309,339,65)*band(y,494,512,56))
                    guide(9,0,band(x,305,440,26)*band(y,546,725,31))
                default:
                    guide(-6,23,band(x,178,251,28)*band(y,551,609,27))
                }
                track[i]=Int16((64*dx).rounded())
                track[i+1]=Int16((64*dy).rounded())
            }
        }
    }
    static func main() throws {
        let url=URL(fileURLWithPath:CommandLine.arguments[1])
        guard let atlas=SpringAtlas(directory:url) else { throw CocoaError(.fileReadCorruptFile) }
        let dir=url.appendingPathComponent("Tracks")
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        // Only the seated sequence needs dense motion tracks. All other
        // actions now use the painted layers and joints in SpringActor.
        let pairs = [(0,1),(1,2),(2,3),(3,4),(4,5),(2,4),(2,5)]
        let w=SpringAtlas.width,h=SpringAtlas.height
        for (i,j) in pairs {
            let a = SpriteFrame(.nap,i), b = SpriteFrame(.nap,j)
            let controls=pins(a,b)
            var track=[Int16](repeating:0,count:(w/4+1)*(h/4+1)*2)
            fitSpringTrack(atlas[a].data,atlas[b].data,Int32(w),Int32(h),controls,Int32(controls.count/4),&track)
            registerProps(&track,from:i)
            try track.withUnsafeBytes { try Data($0).write(to:dir.appendingPathComponent(SpriteFrame.trackName(a,b))) }
        }
        print("Spring motion tracks:",pairs.count)
    }
}
