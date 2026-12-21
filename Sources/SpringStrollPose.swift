import Foundation

struct StrollPose {
    enum Track { case original, walking, carrying }
    let track: Track
    let position: Double
    let index: Int
    let halfStep: Bool
    let file: String
    static let last = 239+89
    static let outwardContacts = [8,24,40,56,74]
    static let homewardContacts = [195.0,207,219,231,243]

    fileprivate init(_ t:Double, _ track:Track, _ frame:Int, _ path:String) {
        position = t
        self.track = track
        index = frame
        file = path
        halfStep = path.hasSuffix("-half.png")
    }
    init(_ position:Double, poses: [StrollPose] = StrollFilm.poses) {
        let (i,t) = StrollFilm.sample(position, poses: poses)
        self = poses[t == 1 ? i+1 : i]
    }
}

struct StrollFilm {
    static let columns = 90, rows = 116
    static let cells = (columns+1)*(rows+1)
    static let bytesPerGrid = cells*8

    static let strideFrames = (150...236).filter { $0%2==0 || (160...175).contains($0) }
    static let poses = reel(originalWalk: false)
    static let originalPoses = reel(originalWalk: true)

    private static func reel(originalWalk: Bool) -> [StrollPose] {
        var reel=[StrollPose]()
        func original(_ n:Double,_ i:Int) {
            reel.append(StrollPose(n,.original,i,String(format:"%03d.png",i)))
        }
        // 0.47 has two fewer walking drawings and rejoins on 031.
        // Keep the revised reel intact for the later preview tools.
        let folder = originalWalk ? "Walk22" : "Gait"
        for n in strideFrames where !originalWalk || n <= 232 {
            reel.append(StrollPose(Double(n-150),.walking,n,"\(folder)/\(n).png"))
        }
        for i in (originalWalk ? 31 : 32)...131 { original(Double(i + (originalWalk ? 53 : 55)), i) }
        for i in 132...141 {
            let time = originalWalk ? Double(i+53) : 187+Double(i-132)*0.75
            reel.append(StrollPose(time,.original,i,"Steps/head-\(i).png"))
        }
        for i in 144...214 where i%2==0 || (160...175).contains(i) {
            reel.append(StrollPose(195+0.75*Double(i-144),.carrying,i,"Walk22/carry-\(i).png"))
        }
        for i in 147...149 {
            reel.append(StrollPose(248+Double(i-147),.original,i,"Steps/stop-\(i).png"))
        }
        for i in 162...239 {
            original(Double(i+89),i)
            if i<=174 {
                reel.append(StrollPose(Double(i)+89.5,.original,i,"\(i)-half.png"))
            }
        }
        return reel
    }
    static var gridCount:Int {poses.count-1}
    static func sample(_ position: Double, poses: [StrollPose] = StrollFilm.poses) -> (ordinal: Int, fraction: Double) {
        let p = max(0,min(Double(StrollPose.last),position))
        var lo = 0, hi = poses.count-1
        while hi-lo>1 {
            let mid=(hi+lo)/2
            if poses[mid].position<=p {lo=mid} else {hi=mid}
        }
        return (lo,(p-poses[lo].position)/(poses[hi].position-poses[lo].position))
    }
}
