import AppKit

/// A cel has exactly one painted silhouette. Joint positions and exposure
/// timings are independent, so a moving hand never needs a transparent copy.
struct PaintedCel {
    let image: CGImage
    let rect: CGRect
    init(_ art: SpringAtlas, _ row: SpriteAction, _ col: Int, _ polygon: [Double]) {
        let cel = art[SpriteFrame(row,col)]
        let path = SpringAtlas.Cut(0,0,polygon).outline
        let crop = path.boundingBoxOfPath.integral.intersection(SpringAtlas.cell)
        let surface = SpringAtlas.surface()
        surface.translateBy(x:0,y:744)
        surface.scaleBy(x:1,y:-1)
        surface.addPath(path)
        surface.clip()
        surface.translateBy(x:CGFloat(cel.shift),y:744)
        surface.scaleBy(x:1,y:-1)
        surface.draw(cel.pixels,in:SpringAtlas.cell)
        image = surface.makeImage()!.cropping(to:crop)!
        rect = crop
    }
    func draw(_ ctx: CGContext, x: Double = 0, y: Double = 0) {
        ctx.saveGState()
        ctx.translateBy(x:x,y:y+rect.minY+rect.maxY)
        ctx.scaleBy(x:1,y:-1)
        ctx.draw(image,in:rect)
        ctx.restoreGState()
    }
}

extension CGContext {
    func pivot(_ x: Double, _ y: Double, _ angle: Double) {
        translateBy(x:x,y:y)
        rotate(by:angle)
        translateBy(x:-x,y:-y)
    }
}

struct SpringActor {
    let torso, nearSleeve, holdingBook, farSleeve, freeHand, pouch: PaintedCel
    let walkingHead, carryingHead, sideHead, restingHead, happyHead: PaintedCel
    let greetingHead: PaintedCel
    let windHeads: [PaintedCel]
    let pages: [PaintedCel]
    let cats: [PaintedCel]
    let sideCats: [PaintedCel]
    let feedingCats: [PaintedCel]
    let grip, treat: PaintedCel
    let catchHead: PaintedCel
    let landing: [PaintedCel]
    let leap: [PaintedCel]

    init(_ art: SpringAtlas) {
        func piece(_ points: [Double]) -> PaintedCel { PaintedCel(art,.jumpUp,0,points) }
        // Leave the strap, shirt placket, collar and neck together. Fill the
        // previously hidden side of the cardigan underneath the moving book.
        torso = piece([151,331,180,314,189,301,222,302,241,318,254,332,260,361,265,400,
                       269,431,274,448,266,458,270,494,263,501,254,499,236,494,
                       222,499,215,504,205,504,210,485,215,438,211,431,170,424,177,397,185,380])
        pouch = piece([251,407,272,440,283,445,289,481,286,481,289,522,270,532,262,527,
                       263,497,269,492,267,454,259,439])
        nearSleeve = piece([119,411,137,357,151,334,168,324,179,336,185,360,
                            185,382,175,403,171,421,166,431,129,429])
        holdingBook = piece([117,423,125,419,127,405,134,400,160,404,169,414,169,423,
                              214,433,211,458,209,484,210,504,156,511,107,486])
        farSleeve = piece([250,329,264,337,280,387,292,411,296,422,272,437,266,432,262,400,260,360])
        freeHand = piece([265,399,271,394,284,399,307,435,320,471,316,517,291,522,
                          286,476,282,449,273,442,267,427])
        func head(_ row: SpriteAction, _ i: Int, _ jaw: [Double]) -> PaintedCel {
            PaintedCel(art,row,i,[50,0,385,0,385,274]+jaw+[119,312,50,292])
        }
        sideHead = head(.jumpUp,0,[281,314,245,319,230,319,198,305,190,310,179,311])
        walkingHead = head(.sideWalk,2,[296,324,240,324,216,321,197,314,185,318,165,321])
        carryingHead = head(.headWalk,2,[292,313,255,317,224,314,202,309,191,312,168,308])
        restingHead = head(.jumpUp,5,[286,312,243,312,222,311,190,302,181,307,156,309])
        happyHead = head(.sideIdle,1,[277,315,240,316,218,312,193,304,180,309,155,309])
        greetingHead = head(.sideIdle,2,[275,315,240,317,218,314,193,304,180,309,155,309])
        windHeads = (0..<6).map { head(.breeze,$0,[282,312,247,313,218,312,190,303,180,310,156,310]) }
        pages = (0..<6).map {
            PaintedCel(art,.headRead,$0,[42,0,380,0,380,534,263,534,260,508,224,505,192,508,120,504,42,495])
        }
        catchHead = head(.jumpUp,1,[275,315,240,315,218,312,193,303,180,309,155,310])
        landing = [head(.jumpUp,3,[287,335,244,335,216,329,193,321,180,325,155,325]),
                   head(.jumpUp,4,[280,313,238,315,216,312,191,303,180,310,155,310])]
        leap = (0..<3).map { k in
            let cut = SpringAtlas.cuts[k]
            let shift = Double(art[SpriteFrame(.jumpUp,k)].shift)
            var points=[Double]()
            cut.outline.applyWithBlock { ptr in
                if ptr.pointee.type != .closeSubpath {
                    let p = ptr.pointee.points[0]
                    points += [p.x+shift,p.y]
                }
            }
            return PaintedCel(art,.jumpUp,k,points)
        }
        cats = (0..<6).map { i in
            let x = Double([262,273,278,275,275,277][i])
            let paw = Double([287,273,292,295,308,293][i])
            return PaintedCel(art,.sideWalk,i,[x,543,446,543,446,721,paw,721,paw,645,x,645])
        }
        sideCats = (0..<6).map { i in
            PaintedCel(art,.sideIdle,i,[274,520,447,520,447,723,278,723,277,657,268,623])
        }
        feedingCats = [0,1,5].map { i in
            PaintedCel(art,.dango,i,[282,557,296,541,313,520,374,520,446,535,446,720,
                                     286,720,282,659,281,618])
        }
        grip = PaintedCel(art,.dango,1,[276,361,291,349,307,348,320,354,318,379,304,391,286,394,276,382])
        treat = PaintedCel(art,.dango,1,[293,291,329,277,327,351,294,351])
    }

    /// The supporting foot determines the opposite shoulder's lead. The wrist
    /// follows the upper arm with a small delay. Positive X is always forward.
    struct Arms {
        var bookUpper = 0.0
        var bookElbow = 0.0
        var farUpper = 0.0
        var farElbow = 0.0
        var shrug = 0.0
        var bag = 0.0
        var bookY = 0.0
        var reach = 0.0
        var holding = false
        var frontWrist: CGPoint {
            let a = bookUpper, b = a+bookElbow
            return CGPoint(x:161-13*cos(a)-70*sin(a)+6*cos(b)-70*sin(b),
                           y:343-13*sin(a)+70*cos(a)+6*sin(b)+70*cos(b)+bookY)
        }
        var backWrist: CGPoint {
            let a = farUpper, b = a+farElbow
            return CGPoint(x:255+24*cos(a)-68*sin(a)+17*cos(b)-(62+reach)*sin(b),
                           y:344+24*sin(a)+68*cos(a)+17*sin(b)+(62+reach)*cos(b)+shrug)
        }
    }

    static func walkArms(_ phase: Double, _ weight: Double) -> Arms {
        let beat = Double.pi*(phase-0.6)
        // When our near leg reaches forward, the near hand trails the hip.
        let shoulder = cos(beat+0.08)*weight
        let elbow = cos(beat-0.17)*weight
        var arms = Arms()
        arms.bookUpper = 0.235*shoulder
        arms.bookElbow = 0.052*elbow-0.038*weight
        arms.farUpper = -0.23*shoulder-0.032*weight
        arms.farElbow = -0.165*elbow-0.126*weight
        arms.shrug = 2.8*shoulder
        arms.bookY = -2*shoulder
        arms.bag = 0.057*cos(beat-0.48)*weight
        return arms
    }

    func drawChest(_ pose: Arms, in ctx: CGContext) {
        // The empty arm swings behind the strap. Its elbow and wrist have
        // different pivots, including when the arm is partially occluded.
        ctx.saveGState()
        ctx.translateBy(x:0,y:pose.shrug)
        ctx.pivot(255,344,pose.farUpper)
        // Extend the fabric hidden behind the bag on the original sheet.
        // Its painted outside contour lies on top of this inside seam.
        ctx.setStrokeColor(red:0.20,green:0.12,blue:0.08,alpha:1)
        ctx.setFillColor(red:0.63,green:0.71,blue:0.51,alpha:1)
        ctx.setLineWidth(2.6)
        ctx.move(to:CGPoint(x:238,y:331))
        ctx.addCurve(to:CGPoint(x:265,y:421),control1:CGPoint(x:241,y:372),control2:CGPoint(x:250,y:400))
        ctx.addQuadCurve(to:CGPoint(x:285,y:408),control:CGPoint(x:275,y:430))
        ctx.addLine(to:CGPoint(x:262,y:349))
        ctx.closePath()
        ctx.drawPath(using:.fillStroke)
        farSleeve.draw(ctx)
        ctx.pivot(279,412,pose.farElbow)
        ctx.move(to:CGPoint(x:265,y:402))
        ctx.addQuadCurve(to:CGPoint(x:263,y:426),control:CGPoint(x:259,y:418))
        ctx.addLine(to:CGPoint(x:287,y:472+pose.reach))
        ctx.addLine(to:CGPoint(x:302,y:462+pose.reach))
        ctx.addLine(to:CGPoint(x:284,y:405))
        ctx.closePath()
        ctx.drawPath(using:.fillStroke)
        ctx.translateBy(x:0,y:pose.reach)
        if pose.holding {
            ctx.saveGState()
            ctx.clip(to:CGRect(x:0,y:0,width:464,height:470))
            freeHand.draw(ctx)
            ctx.restoreGState()
        } else {
            freeHand.draw(ctx)
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.pivot(267,450,pose.bag)
        pouch.draw(ctx)
        ctx.restoreGState()
        let hidden=CGMutablePath()
        hidden.move(to:CGPoint(x:168,y:328))
        hidden.addCurve(to:CGPoint(x:151,y:493),control1:CGPoint(x:153,y:358),control2:CGPoint(x:144,y:421))
        hidden.addQuadCurve(to:CGPoint(x:208,y:498),control:CGPoint(x:170,y:501))
        hidden.addLine(to:CGPoint(x:216,y:397))
        hidden.closeSubpath()
        ctx.saveGState()
        ctx.addPath(hidden)
        ctx.clip()
        let paint = CGGradient(colorsSpace:SpringAtlas.space,colors:[
            CGColor(red:0.48,green:0.55,blue:0.39,alpha:1),CGColor(red:0.66,green:0.73,blue:0.54,alpha:1),
            CGColor(red:0.74,green:0.81,blue:0.62,alpha:1)] as CFArray,locations:[0,0.6,1])!
        ctx.drawLinearGradient(paint,start:CGPoint(x:150,y:406),end:CGPoint(x:208,y:414),
                               options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        ctx.restoreGState()
        ctx.addPath(hidden)
        ctx.setStrokeColor(red:0.20,green:0.12,blue:0.08,alpha:1);ctx.setLineWidth(2.6);ctx.strokePath()
        // The leading shoulder remains under the collar even when the
        // elbow folds behind the book.
        if pose.farUpper > 0.30 {
            ctx.setFillColor(red:0.64,green:0.73,blue:0.54,alpha:1)
            ctx.setLineWidth(2.7)
            ctx.move(to:CGPoint(x:237,y:322))
            ctx.addCurve(to:CGPoint(x:265,y:386),control1:CGPoint(x:263,y:332),control2:CGPoint(x:266,y:353))
            ctx.addLine(to:CGPoint(x:258,y:412))
            ctx.addLine(to:CGPoint(x:231,y:361))
            ctx.closePath()
            ctx.drawPath(using:.fillStroke)
        }
        ctx.setFillColor(red:0.74,green:0.80,blue:0.60,alpha:1)
        ctx.fillEllipse(in:CGRect(x:225,y:326,width:38,height:53))
        torso.draw(ctx)
        ctx.saveGState()
        ctx.translateBy(x:0,y:pose.bookY)
        ctx.pivot(161,343,pose.bookUpper)
        nearSleeve.draw(ctx)
        ctx.pivot(148,413,pose.bookElbow)
        holdingBook.draw(ctx)
        ctx.restoreGState()
    }
}

extension SpringActor {
    func walk(_ play: SpritePlay, gait: SpringGait, zoom: Double, in ctx: CGContext) {
        let distance = SpritePlay.walkSpeed*SpritePlay.strideTime/2
        let phase = play.walked/distance
        let weight = play.speed/SpritePlay.walkSpeed
        let step = gait.stride(play,zoom:zoom)
        let arms = Self.walkArms(phase,weight)
        let beat = Double.pi*(phase-0.6)
        let swing = cos(beat)*weight
        let lead = weight * 4
        gait.drawLegs(step,in:ctx)
        ctx.saveGState()
        ctx.translateBy(x:1.7*swing,y:step.bob)
        ctx.pivot(215,498,0.029*weight + 0.012*swing)
        drawChest(arms,in:ctx)
        ctx.pivot(214,308,-0.021*weight+0.017*sin(beat*2-0.8)*weight)
        if play.stance == .head {
            if weight < 0.25 { restingHead.draw(ctx,x:4) }
            else { carryingHead.draw(ctx,x:-2,y:-3) }
        } else {
            if weight < 0.25 { sideHead.draw(ctx) }
            else { walkingHead.draw(ctx,x:-3,y:-11) }
        }
        ctx.restoreGState()
        if play.stance == .side {
            if weight < 0.15 { sideCats[0].draw(ctx); return }
            let i = play.sample.dominant
            let j = i.row == .sideWalk ? i.column : 0
            let dx = [0,-12,-18,-27,-27,-12][j],dy = [0,0,-4,-4,2,0][j]
            ctx.saveGState()
            ctx.translateBy(x:lead+3*sin(beat-0.3),y:-4.5*pow(sin(2*beat),2)*weight)
            ctx.pivot(347,652,0.025*sin(2*beat)*weight)
            cats[j].draw(ctx,x:Double(dx)+13,y:Double(dy)+7)
            ctx.restoreGState()
        }
    }
}

extension SpringActor {
    typealias Gait = SpringGait
    private func ease(_ t: Double,_ a: Double,_ b: Double) -> Double {
        SpritePlay.ease((t-a)/(b-a))
    }
    private func stand(_ gait: Gait, _ down: Double, in ctx: CGContext) {
        gait.drawLegs(.init(near:.init(x:191,lift:0,tilt:0),far:.init(x:234,lift:0,tilt:0),bob:down),in:ctx)
    }

    func rest(_ play: SpritePlay, gait: Gait, in ctx: CGContext) {
        // Keep both shoes planted. Breathing starts at the same pose used
        // by the last frame of each action and eases out before the next.
        let t = play.elapsed
        let envelope = ease(t,0,0.36) * ease(play.duration-t,0,0.36)
        let breath = (1-cos(t * 2.36)) * envelope
        let look = (1-cos(t * 1.79)) * envelope
        var pose = Arms()
        pose.farUpper = 0.009 * breath
        pose.bookElbow = -0.015 * breath
        pose.bag = 0.008 * look
        stand(gait,0,in:ctx)
        ctx.saveGState()
        ctx.translateBy(x:0,y:-1.55*breath)
        drawChest(pose,in:ctx)
        ctx.pivot(215,307,0.015*look)
        if play.stance == .head { restingHead.draw(ctx,x:4) }
        else { sideHead.draw(ctx) }
        ctx.restoreGState()
        if play.stance == .side {
            ctx.saveGState()
            ctx.pivot(346,697,-0.024 * (1-cos(2.8*t))*envelope)
            sideCats[0].draw(ctx)
            ctx.restoreGState()
        }
    }

    // Look at the cat, bend, make contact twice, then release in reverse
    // order. The fingers and the ear share the same contact time.
    func petCat(_ play: SpritePlay, gait: Gait, in ctx: CGContext) {
        let t=play.elapsed/play.duration
        let reach=ease(t,0.19,0.54)-ease(t,0.78,0.98)
        let look=ease(t,0.04,0.34)-ease(t,0.80,1)
        let rub=(ease(t,0.54,0.62)-ease(t,0.62,0.695)) + (ease(t,0.695,0.76)-ease(t,0.76,0.83))
        let down=reach*8
        let catFrame=play.sample.dominant.column
        sideCats[catFrame].draw(ctx,x:3*reach,y:2*rub)
        stand(gait,down,in:ctx)
        var pose=Arms()
        pose.bookUpper=0.092*reach
        pose.bookElbow = -0.10*reach
        pose.farUpper = -0.13*reach + 0.096*rub
        pose.farElbow = -0.16*sin(.pi*reach)-0.04*reach
        pose.reach = 7.5*reach
        pose.shrug = 4*reach
        pose.bag = 0.08*reach
        ctx.saveGState()
        ctx.translateBy(x:0,y:down)
        ctx.pivot(215,493,0.117*reach)
        drawChest(pose,in:ctx)
        ctx.pivot(214,308,0.084*look-0.027*rub)
        if catFrame == 1 { happyHead.draw(ctx) }
        else if catFrame == 2 { greetingHead.draw(ctx) }
        else { sideHead.draw(ctx) }
        ctx.restoreGState()
    }

    // Inverse kinematics for the hand holding the sweet. Pick the elbow
    // below the hand and preserve the original painted forearm length.
    private func aim(_ x: Double, _ y: Double) -> Arms {
        let dx=x-255, dy=y-344
        let a=hypot(24.0,68.0), b=hypot(17.0,62.0)
        let d=max(12,min(a+b-0.002,hypot(dx,dy)))
        let theta=atan2(dy,dx)
        let upper=theta+acos(max(-1,min(1,(a*a+d*d-b*b)/(2*a*d))))
        let lower=theta-acos(max(-1,min(1,(b*b+d*d-a*a)/(2*b*d))))
        var result=Arms()
        result.farUpper=upper-atan2(68.0,24.0)
        result.farElbow=lower-atan2(62.0,17.0)-result.farUpper
        result.holding=true
        return result
    }

    func feed(_ play: SpritePlay, gait: Gait, in ctx: CGContext) {
        let t=play.elapsed/play.duration
        let show=ease(t,0.07,0.245)-ease(t,0.275,0.58)
        let offer=ease(t,0.27,0.59)-ease(t,0.78,0.95)
        let turn=ease(t,0.26,0.57)-ease(t,0.79,0.95)
        let bite=ease(t,0.60,0.69)-ease(t,0.735,0.83)
        let down=27*offer
        let presenting = t > 0.07 && t < 0.932
        let lifted = t > 0.055 && t < 0.94
        let cat = t < 0.16 ? 0 : (t < 0.63 ? 1 : 2)
        if lifted {
            feedingCats[cat].draw(ctx,x:6*offer,y:-8*offer+3*bite)
        } else { sideCats[0].draw(ctx) }
        var pose = presenting ? aim(295+5*show-18*offer,473-102*show+5*offer) : Arms()
        pose.bookUpper=0.09*offer-0.05*show
        pose.bag=0.10*offer
        stand(gait,down,in:ctx)
        ctx.saveGState()
        ctx.translateBy(x:0,y:down)
        ctx.pivot(215,490,0.105*offer)
        drawChest(pose,in:ctx)
        if presenting {
            let hand=pose.backWrist
            ctx.saveGState()
            ctx.translateBy(x:hand.x+11,y:hand.y+5)
            let angle=turn*2.48 + 0.26*(1-show)*(1-offer)
            let showStick = ease(t,0.075,0.16)-ease(t,0.82,0.924)
            ctx.saveGState()
            ctx.rotate(by:angle)
            ctx.clip(to:CGRect(x:-24,y:-90,width:75,height:78))
            let pull = 65*(1-showStick)+23*ease(t,0.64,0.72)
            treat.draw(ctx,x:-300-pull*0.178,y:-370+pull)
            ctx.restoreGState()
            ctx.rotate(by:0.70*turn)
            grip.draw(ctx,x:-298,y:-370)
            ctx.restoreGState()
        }
        ctx.pivot(213,305,0.066*offer-0.04*show-0.035*bite)
        if t < 0.12 || t > 0.9 { sideHead.draw(ctx) }
        else if t < 0.405 { happyHead.draw(ctx) }
        else if t < 0.73 { sideHead.draw(ctx) }
        else { happyHead.draw(ctx) }
        ctx.restoreGState()
    }

    // One unblended exposure per pose. Read the entire take backwards on
    // descent, including the shoulder, gaze, contact dip and recovery.
    func jump(_ play: SpritePlay,gait: Gait,in ctx: CGContext) {
        let sample=play.sample
        let t=play.action == .jumpDown ? play.duration-play.elapsed : play.elapsed
        let col=sample.dominant.column
        let react=ease(t,0.08,0.36)-ease(t,0.45,0.78)
        let nod=ease(t,0.58,0.678)-ease(t,0.68,0.88)
        let down=8*nod+3*(ease(t,0,0.092)-ease(t,0.092,0.18))
        stand(gait,down,in:ctx)
        var pose=Arms()
        pose.bookUpper=0.092*react-0.04*nod
        pose.bookElbow = -0.045*react
        pose.farUpper = 0.27*react
        pose.farElbow = -1.89*react
        pose.shrug = -3.5*react
        pose.bag = -0.025*react+0.055*nod
        ctx.saveGState()
        ctx.translateBy(x:0,y:down)
        ctx.pivot(216,493,0.042*nod-0.022*react)
        drawChest(pose,in:ctx)
        ctx.pivot(218,308,-0.105*react+0.048*nod)
        switch col {
        case 0: sideHead.draw(ctx)
        case 1,2: catchHead.draw(ctx)
        case 3: landing[0].draw(ctx,x:0,y:-14)
        case 4: landing[1].draw(ctx,x:2,y:-2)
        default: restingHead.draw(ctx,x:4)
        }
        ctx.restoreGState()
        if col<3 {
            let p=sample.flight ?? CGPoint(x:347,y:630)
            let center=SpringAtlas.cuts[col].center
            let shift = Double(SpringAtlas.registration[.jumpUp]![col])
            ctx.saveGState()
            ctx.pivot(p.x,p.y,col == 2 ? 0.18*(ease(t,0.32,0.59)-0.5) : 0)
            leap[col].draw(ctx,x:p.x-center.x-shift,y:p.y-center.y)
            ctx.restoreGState()
        }
    }
}

extension SpringActor {
    // The cat reacts to the gust slightly after the coat and before it settles.
    func wind(_ play: SpritePlay,gait: Gait,in ctx: CGContext) {
        let t=play.elapsed/play.duration
        let gust=ease(t,0.08,0.31)-ease(t,0.35,0.75)
        let follow=ease(t,0.20,0.41)-ease(t,0.51,0.91)
        let tail=sin(4*Double.pi*t)*sin(.pi*t)
        var pose=Arms()
        pose.bookUpper = -0.11*gust
        pose.bookElbow = -0.125*follow
        pose.farUpper = 0.08*gust
        pose.farElbow = -0.18*follow
        pose.shrug = -3*gust
        pose.bag = 0.107*follow+0.035*tail
        let down=2*gust
        stand(gait,down,in:ctx)
        ctx.saveGState()
        ctx.translateBy(x:0,y:down)
        ctx.pivot(215,499,-0.045*gust)
        drawChest(pose,in:ctx)
        ctx.pivot(212,309,0.065*follow+0.019*tail)
        if t < 0.077 || t > 0.966 { restingHead.draw(ctx,x:4) }
        else { windHeads[play.sample.frame.column].draw(ctx) }
        ctx.restoreGState()
    }

    // Hold a line of text, turn one page, and bring the book back down.
    // The page flip uses the two different painted hands in sequence.
    func read(_ play: SpritePlay,gait: Gait,in ctx: CGContext) {
        let t=play.elapsed/play.duration
        let raise=ease(t,0,0.096)-ease(t,0.895,1)
        let page=ease(t,0.46,0.56)-ease(t,0.61,0.735)
        let attention=ease(t,0.205,0.42)-ease(t,0.426,0.56)
        stand(gait,0,in:ctx)
        if raise < 0.69 {
            var pose=Arms()
            pose.bookUpper = -0.415*raise
            pose.bookElbow = -1.15*raise
            pose.farUpper = 0.24*raise+0.82*ease(raise,0.15,0.69)
            pose.farElbow = -1.89*raise-0.82*ease(raise,0.15,0.69)
            pose.bookY = -9*ease(raise,0.22,0.69)
            drawChest(pose,in:ctx)
            ctx.saveGState()
            let nod = ease(raise,0.24,0.72)
            ctx.translateBy(x:6*nod,y:19*nod)
            ctx.pivot(207,307,0.19*raise)
            restingHead.draw(ctx,x:4)
            ctx.restoreGState()
            return
        }
        let index = t>0.917 ? 0 : play.sample.frame.column
        let fall = (1-raise)*54
        let breath = sin(4.2*Double.pi*t)*2.6
        ctx.saveGState()
        ctx.translateBy(x:0,y:fall+breath+3*attention)
        ctx.pivot(215,501,0.017*attention-0.035*page+0.002*fall)
        pages[index].draw(ctx)
        ctx.restoreGState()
    }
}
