import AppKit

extension SpringDrawing {
    func leg(_ s: SpringPerformance, near: Bool) {
        let step = near ? s.near : s.far
        let sign = near ? -1.0 : 1.0
        let hip = s.hips + xy(sign * 37, -6)
        let base = xy(209 + sign * 27 + step.advance, near ? 919 : 895)
        let pivot = step.roll > 0 ? xy(58, 0) : xy(-28, 0)
        let foot = base + pivot - rotateInk(pivot, step.roll) - xy(0, step.lift)
        let ankle = foot + rotateInk(xy(0, -44), step.roll)
        let half = lerpInk(hip, ankle, 0.49)
        let fold = max(0, (s.hips.y - 607) * 0.43)
        // Projection of a bent two-link chain. A lifting heel brings the knee forward.
        let knee = half + xy(5 + fold + step.swing * 29, step.swing * 4)
        let sitting = s.sit
        let front = lerpInk(knee, near ? xy(230, 779) : xy(299, 773), sitting)
        let end = lerpInk(ankle, near ? xy(306, 870) : xy(366, 851), sitting)
        let shoe = lerpInk(foot, near ? xy(306, 916) : xy(367, 892), sitting)
        let roll = step.roll - sitting * (near ? 0.26 : 0.37)
        place(shoe, roll, near ? 1.02 : 0.97, 1) {
            // Low leather shoe. Heel and toe rotate about the contact, not the ankle.
            path(
                xy(-36, -42),
                [
                    [-32, -62, -5, -60], [24, -57], [33, -34, 58, -31], [72, -29, 74, -11],
                    [74, -4, 53, -2], [21, 2, -31, 0], [-40, -1, -39, -11],
                ], 0x735043, dark, 3.8)
            path(
                xy(-35, -46),
                [
                    [-20, -62, 16, -49], [30, -31, 50, -32], [70, -30, 71, -15], [40, -20, 25, -11], [2, -9, -32, -12],
                ], near ? 0xa68266 : 0x96725e)
            path(xy(-34, -44), [[-3, -40, 20, -36], [4, -24, 7, -10], [-38, -14]], 0x5d4036, nil, 0, 0.5)
            path(xy(14, -13), [[32, -31, 55, -28], [69, -27, 70, -16], [48, -20, 14, -13]], 0xe5c6a3, nil, 1, 0.64)
            path(
                xy(-39, -10), [[-8, -5, 7, -8], [41, -16, 73, -11], [74, -4, 65, -4], [32, 1, -36, 0]], 0xc0a88b, dark,
                2.4)
            for i in 0...2 {
                let n = Double(i)
                path(
                    xy(11 + n * 7, -30 + n * 3), [[19 + n * 6, -43 + n * 3, 30 + n * 6, -39 + n * 3]], nil, 0xffe7c8,
                    2.9)
            }
        }
        // Draw one uninterrupted crease over the knee throughout the descent.
        let start = hip + xy(-9 * sitting, 32 * sitting)
        let mid = front + xy(8 * sitting, 0)
        cloth(
            start, mid, end + xy(0, 3), xy(46 + 6 * sitting, 39 + 3 * sitting), 32,
            near ? 0xf6eee3 : 0xe5dacd, near ? 0xddd0c5 : 0xc7baae, 0x8f7d73)
    }
    func torso(_ s: SpringPerformance) {
        // The knit and shirt front are sampled from the original, with an
        // underdrawing behind the book so the belt line is never cut away.
        place(s.shoulder, s.chestRoll, 1 + s.turn, 1 + (s.hips.y - s.shoulder.y - 265) / 295) {
            g.translateBy(x: -207, y: -342)
            path(
                xy(279, 526), [[319, 532], [342, 546, 347, 628], [348, 657, 297, 658], [272, 640]], 0x997a63, ink, 4)
            place(xy(313, 538), s.bagAngle) {
                g.translateBy(x: -313, y: -538)
                path(xy(288, 527), [[327, 536], [342, 544, 345, 626], [348, 659, 294, 658]], 0xb69b83, ink, 3.8)
                patch([295, 506, 330, 543, 338, 562, 350, 643, 336, 659, 290, 665, 292, 646])
            }
            path(
                xy(111, 356),
                [
                    [157, 319, 173, 317], [237, 308], [291, 345, 300, 404], [303, 615], [283, 625, 193, 610],
                    [133, 603, 103, 597], [95, 492],
                ], 0xb4cc9c, ink, 3.8)
            polygon([xy(107, 460), xy(152, 480), xy(170, 617), xy(110, 600)], 0x607a58, 0.31)
            line(xy(112, 573), xy(192, 590), 0x6c7955, 2)
            for j in 0...7 {
                let x = 119 + Double(j) * 9
                line(xy(x, 580 + Double(j) * 1.7), xy(x - 2, 597 + Double(j) * 1.7), 0x626b51, 1.3)
            }
            patch([
                100, 352, 136, 310, 175, 298, 251, 309, 287, 340, 302, 428, 301, 477, 311, 523, 332, 541, 321, 611, 308,
                628, 274, 632, 251, 621, 244, 592, 232, 622, 198, 621, 190, 620, 184, 615, 202, 529, 199, 521, 122, 506,
                117, 404,
            ])
            // Remove the strip of the source prop exposed when the hand lifts.
            path(xy(119, 492), [[182, 503, 201, 519], [186, 621], [161, 620, 118, 610]], 0xafc497, 0x536449, 2)
            path(xy(123, 573), [[141, 586, 191, 593]], nil, 0x61664c, 2.1)
            for j in 0...6 {
                let x = 132 + Double(j) * 9
                line(xy(x, 583 + Double(j) * 2.7), xy(x - 3, 602 + Double(j) * 2.7), 0x687354, 1.3)
            }
            line(xy(201, 519), xy(188, 618), 0x544638, 3)
        }
    }
    func book(_ p: InkPoint, _ angle: Double, _ open: Double, _ turn: Double) {
        place(p, angle) {
            // Pivot the covers about the spine and lift one page into an arc.
            let x = 70.0 + 28 * open
            let y = 60.0 - 6 * open
            let h = 21 * open
            path(xy(-x, -y), [[0, -y + h], [x, -y], [x, y], [0, y + 5], [-x, y]], 0x41583d, dark, 4)
            path(
                xy(-x + 6, -y + 5), [[0, -y + h + 4], [x - 6, -y + 5], [x - 8, y - 5], [0, y], [-x + 5, y - 5]],
                0xe9d3a6, ink, 2.5)
            if open > 0 {
                place(xy(0, 0), 0, open, 1) {
                    path(
                        xy(-x + 6, -y + 3),
                        [
                            [-44, -65, 0, -y + h + 4], [x * 0.64, -59, x - 6, -y + 3], [x - 8, y - 6],
                            [23, 35, 0, y - 1], [-38, 38, -x + 5, y - 5],
                        ], 0xf9efd3, 0x866c53, 2)
                    for i in 0..<6 {
                        let v = Double(i) * 12 - 27
                        path(xy(10, v), [[39, v - 11, 75, v - 8]], nil, 0xa0886d, 1.4, 0.5)
                        path(xy(-12, v), [[-40, v - 11, -71, v - 9]], nil, 0xa0886d, 1.4, 0.5)
                    }
                    line(xy(0, -y + h), xy(0, y), 0x825d4c, 2)
                    let q = cos(turn * .pi)
                    let r = sin(turn * .pi)
                    path(
                        xy(0, -y + h + 4),
                        [
                            [q * 48, -52 - r * 57, q * 85, -y - r * 34], [q * 82, y - 5 - r * 26],
                            [q * 31, 41 - r * 35, 0, y - 2],
                        ], 0xfff6de, 0xaa9172, 1.7)
                }
            }
            if open < 1 {
                place(xy(-x, 0), 0, 1 - open, 1) {
                    path(xy(0, -y), [[2 * x - 12, -y + 5], [2 * x - 12, y], [0, y]], 0x455c3f, ink, 3)
                    polygon([xy(4, -y + 3), xy(2 * x - 17, -y + 7), xy(2 * x - 21, 13), xy(10, 36)], 0x78895c, 0.33)
                    line(xy(3, -y + 11), xy(2 * x - 16, -y + 14), 0x592e26, 5.6)
                    line(xy(2 * x - 42, -y + 1), xy(2 * x - 42, -y + 17), 0x774637, 7)
                    path(
                        xy(2 * x - 72, -20), [[2 * x - 26, -20], [2 * x - 26, 24], [2 * x - 72, 24]], 0xf8ebca,
                        0x584631, 2)
                    let m = 2 * x - 50
                    path(
                        xy(m - 12, 13),
                        [
                            [m - 4, 5, m - 6, -8], [m + 6, -2, m + 12, -5], [m + 6, 3, m + 10, 10], [m, 5, m - 12, 13],
                        ], 0x51432d)
                }
            }
        }
    }
    func palm(_ p: InkPoint, _ angle: Double, _ mirror: Double = 1) {
        place(p, angle, mirror, 1) {
            path(
                xy(-22, -7),
                [
                    [-25, 17, -15, 26], [-8, 34, -3, 30], [6, 36, 9, 30], [20, 33, 20, 24], [18, 13, 16, 8],
                    [26, 22, 31, 18], [35, 13, 21, -10], [12, -15],
                ], 0xf5d3b8, dark, 3.3)
            path(xy(-21, 0), [[-17, 20, -4, 29], [-16, 29, -22, 17]], 0xc57250, nil, 0, 0.39)
            for i in 0...2 { let n = Double(i) * 10; line(xy(n - 9, 21), xy(n - 5, 29), 0x9f654b, 1.45) }
            line(xy(-17, -5), xy(18, -6), 0xe3ae94, 5)
        }
    }
}
