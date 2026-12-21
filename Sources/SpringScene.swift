import AppKit

extension SpringDrawing {
    private func arm(_ a: InkPoint, _ e: InkPoint, _ b: InkPoint, near: Bool) {
        cloth(
            a, e, b, xy(near ? 34 : 31, near ? 31 : 29), 25,
            near ? 0xc4daab : 0xb7ce9e, near ? 0xa5c092 : 0x9fb68a, 0x556747, arm: true)
    }

    private func drawBoy(_ s: SpringPerformance) -> InkPoint {
        let shoulder = s.shoulder
        let reach = s.reach, read = s.read, fed = s.feed, sit = s.sit
        // Two-link reach in the image plane. Project the bend toward the camera
        // when the wrist comes across the body to support the open book.
        func solve(_ root: InkPoint, _ target: InkPoint, _ projection: Double) -> (InkPoint, InkPoint) {
            let distance = max(1, lengthInk(target))
            let axis = target / distance
            let span = min(217, distance)
            let along = span * 0.5 + (112 * 112 - 106 * 106) / (2 * span)
            let bend = sqrt(max(0, 112 * 112 - along * along)) * projection
            return (root + axis * along + xy(-axis.y, axis.x) * bend, root + axis * span)
        }
        let swing = s.follow * (1 - 0.38 * s.balance)
        let near = shoulder + xy(-80 - 4 * s.stride, 36 + 2 * s.stride - 5 * read)
        let far = shoulder + xy(63 + 5 * s.stride + 9 * reach, 39 - 2 * s.stride + 8 * fed)
        let fold = sin(.pi * sit)
        let turnPage = sin(.pi * s.page) * read
        let lift = s.anticipation
        let (elbowA, handA) = solve(near, xy(
            -27 - 10 * swing + 50 * read + 11 * sit + 10 * fold,
            211 - 118 * read - 45 * sit - 3 * swing * swing - 4 * lift), 0.78 - 0.42 * sit)
        let dx = 73 + 29 * swing + 52 * reach + 12 * s.catPat * reach - 47 * fed
        let dy = 199 - 12 * swing - 4 * swing * swing - 27 * reach + 13 * fed
        let wrist = xy(dx - 18 * read + 14 * lift - 17 * sit + 11 * s.breeze - 17 * turnPage,
                       dy - 130 * read - 63 * lift - 49 * sit - 15 * turnPage - 7 * s.breeze)
        let (elbowB, handB) = solve(far, wrist, 0.52 + 0.30 * read + 0.21 * lift)
        let tilt = 0.15 + 0.032 * swing - read * 0.29 - 0.25 * sit
        let bookCenter = handA + xy(18 + 78 * read, -29 + 16 * read)
        if sit > 0.01 {
            place(s.hips, 0, sit, sit) {
                path(xy(-58, -24), [[-109, 59, -52, 71], [19, 82, 79, 41], [65, -17]], 0xc5b7a9, ink, 3.1)
            }
        }
        leg(s, near: false)
        leg(s, near: true)
        arm(far, elbowB, handB, near: false)
        torso(s)
        if fed <= 0.001 && read < 0.5 { palm(handB, -0.38 - 0.14 * swing - 0.74 * reach - 0.49 * lift + 0.84 * read, -1) }
        book(bookCenter, tilt, stepInk(0.35, 1, read), s.page)
        arm(near, elbowA, handA, near: true)
        palm(handA, -0.19 - 0.032 * swing - read * 1.04)
        if read >= 0.5 { palm(handB, -0.38 + 0.84 * read, -1) }
        head(s)
        return handB
    }

    // Keep the original face and its markings while the body and paws act independently.
    private func catFace(_ p: InkPoint, _ s: SpringPerformance) {
        place(p, s.catAngle) {
            g.translateBy(x: -421, y: -685)
            patch([
                326, 672, 358, 636, 366, 615, 374, 598, 381, 594, 389, 596, 408, 614, 464, 601, 537, 591, 530, 710, 485,
                740, 454, 756, 420, 759, 374, 749, 347, 735, 315, 706,
            ])
            if s.catLid > 0.001 {
                for (x, y, tilt) in [(370.0, 677.0, 0.29), (442.0, 691.0, 0.09)] {
                    place(xy(x, y), tilt) {
                        oval(.zero, 23, 15, 0xfffcf6, nil, 1, s.catLid)
                        path(xy(-16, 4), [[-4, 13, 15, 3]], nil, 0x392824, 3.5, s.catLid)
                    }
                }
            }
        }
    }
    private func offer(_ s: SpringPerformance, _ mouth: InkPoint, hand: InkPoint) {
        guard s.feed > 0.001 else { return }
        let reach = s.feed
        let tip = lerpInk(hand + xy(15, 24), mouth + xy(-7, 0), reach)
        let d = (tip - hand) / max(lengthInk(tip - hand), 1)
        let bite = stepInk(1.22, 1.39, s.time)
        let extent = stepInk(0, 0.48, reach)
        line(hand, tip - d * 22 * bite, 0x8e613c, 6 * extent)
        for (i, c) in [0xeaa2a0, 0xffe9bc, 0x9cb970].enumerated() {
            let center = tip - d * (Double(i) * 25 * extent)
            let r = 13 * extent * (i == 0 ? 1 - bite : 1)
            if r > 0.3 {
                oval(center, r, r, c, ink, 2.5 * extent)
                oval(center - xy(r * 0.36, r * 0.35), r * 0.25, r * 0.18, 0xfff7ed, nil, 1, 0.87)
            }
        }
        palm(hand, -0.38 - 0.41 * reach, -1)
    }

    private func paw(_ a: InkPoint, _ b: InkPoint, radius: Double, pad: Bool = false) {
        line(a, b, ink, radius * 2 + 6)
        line(a, b, 0xfbf8f2, radius * 2)
        oval(a, radius + 2, radius + 2, 0xfbf8f2)
        if pad {
            oval(b + xy(0, 3), radius * 0.47, radius * 0.38, 0xeab5ae)
            for n in -1...1 { oval(b + xy(Double(n) * 6, -6 + Double(abs(n)) * 1.7), 1.9, 2.3, 0xeab5ae) }
        } else {
            for n in [-1, 1] { line(b + xy(Double(n) * 4, 8), b + xy(Double(n) * 4.8, 12), 0x8b7267, 1.3) }
        }
    }
    private func drawCat(_ s: SpringPerformance, hand: InkPoint) {
        let loaf = s.catTop
        let body = s.cat + xy(-1 - 33 * loaf, -99 + 50 * loaf + 22 * s.catBend - 12 * s.catStretch - 3 * s.breath)
        let headCenter = body + xy(-15 + 61 * loaf, -130 + 80 * loaf + 34 * s.catBend - 22 * s.catStretch)
        let tail = body + xy(73 - 160 * loaf, 19 - 28 * loaf)
        let radius = 74 + 21 * loaf + 7 * s.catBend - 9 * s.catStretch
        let height = 83 - 34 * loaf - 20 * s.catBend + 12 * s.catStretch
        catArea = CGRect(x: headCenter.x - 89, y: headCenter.y - 90, width: 178, height: 167).union(
            CGRect(x: body.x - radius - 23, y: body.y - height, width: 2 * radius + 46, height: height * 2 + 37))
        let tip = tail + xy((1 - 2 * loaf) * 12, 7 - 24 * s.catWave)
        line(tail, tip, ink, 43); line(tail, tip, 0xeae1dc, 37)
        oval(tip, 18, 18, 0xfaf6ee)
        for left in [false, true] {
            let step = left ? s.pawA : s.pawB
            let sign = left ? -1.0 : 1.0
            let a = body + xy(34 * sign, height * 0.64)
            let foot = xy(s.cat.x + sign * 34 + step.advance, s.cat.y - 13 - step.lift + (left ? 0 : -5))
            paw(a, lerpInk(foot, body + xy(sign * 53, 33), loaf), radius: 14)
        }
        oval(body, radius, height, 0xe7e0dd, ink, 3.7)
        oval(body + xy(-5, -6), radius - 7, height - 9, 0xfcfaf5)
        place(body) {
            g.addEllipse(in: CGRect(x: -radius + 1, y: -height + 1, width: 2 * radius - 2, height: 2 * height - 2));
            g.clip()
            oval(xy(86 - 145 * loaf, -39), 36, 55, 0x928781)
            if loaf > 0 { oval(xy(-58, -40), 44 * loaf, 33 * loaf, 0xe5a06a) }
        }
        for left in [true, false] {
            let sign = left ? -1.0 : 1.0
            let a = body + xy(53 * sign + 26 * loaf, -28 + 45 * loaf)
            let b =
                body
                + xy(
                    sign * (85 + 13 * s.catWave * sign - 14 * s.catRun),
                    -63 + 19 * sign * s.catWave - 51 * s.catStretch - 23 * s.catPat + 35 * s.catRun + 78 * s.sleep)
            let lower = body + xy(33 + 41 * sign, 39 + 8 * sign * s.catPat)
            paw(a, lerpInk(b, lower, loaf), radius: 14, pad: loaf < 0.55)
        }
        let collar = headCenter + xy(-14, 68)
        place(collar, s.catAngle, 1 - 0.48 * loaf, 1 - 0.48 * loaf) {
            path(xy(-49, -11), [[-37, 15, 57, 3], [64, -5, 68, -16], [0, -6, -49, -23]], 0xac3736, dark, 3.4)
            oval(xy(-5, 16), 13, 13, 0xdfa94c, dark, 3.3)
            line(xy(-10, 14), xy(1, 14), dark, 4); line(xy(-5, 15), xy(-5, 23), dark, 3)
            oval(xy(-9, 9), 4, 2, 0xffecb5)
        }
        catFace(headCenter, s)
        offer(s, headCenter + xy(-22, 31), hand: hand)
    }

    func placement(_ play: SpritePlay, in rect: CGRect) -> CGAffineTransform {
        let zoom = rect.width / 180
        let scale = SpringPerformance.scale * zoom
        return CGAffineTransform(translationX: rect.midX, y: rect.maxY - 4 * zoom)
            .scaledBy(x: Double(play.facing) * scale, y: scale).translatedBy(x: -265, y: -921)
    }

    func paint(_ play: SpritePlay, in rect: CGRect, context: CGContext, includePetals: Bool = true) {
        let zoom = rect.width / 180
        let pose = SpringPerformance(play, zoom: zoom)
        g = context
        defer { g = nil }
        g.saveGState()
        g.setLineCap(.round); g.setLineJoin(.round); g.interpolationQuality = .high
        g.clip(to: rect)
        g.concatenate(placement(play, in: rect))
        if includePetals && pose.gust > 0 {
            for j in 0..<5 {
                let n = Double(j)
                let t = (pose.time * 0.64 + n * 0.23).truncatingRemainder(dividingBy: 1)
                place(xy(-127 + 780 * t, 40 + n * 89 + 29 * sin(t * 8 + n)), n + t * 8) {
                    path(
                        xy(-19, 0), [[-7, -17, 16, -10], [12, -4], [18, 0], [3, 14, -19, 0]], 0xf7c4c3, 0xc18a86, 1.5,
                        pose.gust * sin(t * .pi))
                }
            }
        }
        let hand = drawBoy(pose)
        drawCat(pose, hand: hand)
        g.restoreGState()
    }
}
