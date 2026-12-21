// Run from the project root after building the desktop app.
// swiftc Sources/{SpritePlay,SpringPose,SpringStride,SpringCat,SpringAtlas,SpringGait,SpringActor}.swift tests/TestSpringGait.swift -o /tmp/test-spring-gait && /tmp/test-spring-gait
import AppKit
@main enum TestSpringGait {
  static func main() {
    let atlas=SpringAtlas(directory:URL(fileURLWithPath:"夏目桌宠.app/Contents/Resources/SpriteActions"))!
    let gait=SpringGait(atlas)
    for size in [0.75,1,1.25] {
      var play=SpritePlay(available:Set(SpriteAction.allCases),automatic:false)
      var x=0.0
      var planted = [Double?](repeating:nil,count:2)
      var drift=0.0
      var lifting = [Int]()
      var front = [Double](), back = [Double]()
      play.request(.sideWalk)
      for i in 0..<180 {
        x=play.tick(at:Double(i)/60,origin:x,range:-600...600,pixelsPerPoint:2,interaction:false,asleep:false,reduced:false)
        let s=gait.stride(play,zoom:size)
        let phase = play.walked/(SpritePlay.walkSpeed*SpritePlay.strideTime/2)
        let arms = SpringActor.walkArms(phase,play.speed/SpritePlay.walkSpeed)
        let book = arms.frontWrist.x, free = arms.backWrist.x
        front.append(book)
        back.append(free)
        if (0.57...0.63).contains(phase) {
          precondition(book < 135 && free > 328 && s.near.x+18 > s.far.x)
        }
        if (1.57...1.63).contains(phase) {
          precondition(book > 180 && free < 275 && s.near.x+18 < s.far.x)
        }
        for (j,shoe) in [s.near,s.far].enumerated() {
          if shoe.lift>0.0001 {
            if lifting.last != j { lifting.append(j) }
            planted[j]=nil
          } else {
            let sole=x*2+shoe.x*(203*size*2/744)
            if let last=planted[j] {drift=max(drift,abs(last-sole))}
            planted[j]=sole
          }
        }
      }
      let bookRange = front.max()!-front.min()!, freeRange = back.max()!-back.min()!
      precondition(bookRange > 62 && freeRange > 66 && freeRange > bookRange)
      print("size",size,"wrist ranges",bookRange,freeRange,"lift order",lifting,"support drift (px)",drift)
      precondition(lifting == [0,1,0,1,0,1] && drift<0.08)
    }
  }
}
