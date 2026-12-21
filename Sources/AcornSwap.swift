import Foundation

/// Hit regions in the registered 400 × 488 film, after checking visible alpha.
enum AcornSwap {
    // Left edge of the offered acorn, then of the paw taking the potato.
    // Frame numbers refer to the 60 Hz desktop sequence.
    private static let offer = IdleCurve([
        [0, 232], [51, 230], [75, 216], [92, 208], [193, 208],
        [234, 216], [267, 220], [292, 229], [360, 243], [379, 218],
        [401, 225], [460, 231], [600, 231], [647, 232]
    ])

    static func target(_ uv: UV, frame: Int) -> PetMotion.Target {
        let x = uv.x * 400, y = uv.y * 488
        // Fallen leaves, the loose acorn and the detached steam do not
        // intercept clicks on the desktop.
        if y >= 440 || (y > 390 && x < 94) { return .background }
        if y >= 375 && x >= 193 {
            if x < 213 || x > 351 || y > 432 || (y < 390 && x < 225) ||
                (y > 415 && x < 234) || (x > 337 && y < 392) { return .background }
            return .cat
        }
        if (frame < 210 || frame > 623) && x < 90 && y > 153 && y < 201 { return .background }
        if y < 245 { return .natsume }
        let edge = offer.value(at: Float(frame))
        if y < 284 { return x >= 253 ? .cat : .natsume }
        if (frame < 72 || frame > 390) && x > 216 && x < 240 && y < 330 { return .background }
        // During the exchange the near mitten and potato pass in front of
        // the cat's paw. Keep the click on the visible owner of each gift.
        if (275...374).contains(frame) {
            let cheek: Float = y < 304 ? 244 : (y < 344 ? 265 : edge)
            return x >= cheek ? .cat : .natsume
        }
        if y < 310 && (frame < 73 || frame > 232) { return x >= 240 ? .cat : .natsume }
        return x >= edge ? .cat : .natsume
    }
}
