import Foundation

// Eye rectangles in original PNG pixels, measured from the top left.
// The source dimensions preserve alignment at any desktop display scale.
struct EyePair {
    let left: CGRect
    let right: CGRect
    let isSmiling: Bool

    init(_ l: SIMD4<Int>, _ r: SIMD4<Int>, smiling: Bool = false) {
        func rect(_ p: SIMD4<Int>) -> CGRect { CGRect(x:p[0], y:p[1], width:p[2]-p[0], height:p[3]-p[1]) }
        left = rect(l); right = rect(r); isSmiling = smiling
    }

    static let bySprite: [String: EyePair] = [
        "spring-1": EyePair([164, 442, 254, 525], [328, 433, 401, 514]),
        "spring-2": EyePair([150, 385, 226, 453], [298, 380, 364, 446]),
        "spring-3": EyePair([131, 198, 202, 260], [264, 210, 325, 268]),
        "spring-4": EyePair([155, 187, 222, 243], [276, 189, 329, 243]),
        "summer-1": EyePair([195, 253, 270, 330], [356, 258, 443, 344]),
        "summer-2": EyePair([186, 242, 254, 280], [320, 238, 384, 274], smiling: true),
        "summer-3": EyePair([161, 169, 191, 197], [220, 160, 243, 186]),
        "summer-4": EyePair([102, 140, 143, 165], [174, 149, 203, 173]),
        "autumn-1": EyePair([91, 125, 117, 151], [146, 124, 178, 150]),
        "autumn-2": EyePair([114, 119, 144, 144], [171, 126, 194, 151]),
        "autumn-3": EyePair([104, 132, 134, 158], [164, 134, 188, 160]),
        "autumn-4": EyePair([280, 141, 304, 164], [329, 137, 359, 161]),
        "winter-1": EyePair([135, 140, 158, 155], [186, 131, 213, 147]),
        "winter-2": EyePair([166, 134, 188, 156], [213, 130, 241, 152]),
        "winter-3": EyePair([153, 149, 178, 169], [198, 146, 224, 166]),
        "winter-4": EyePair([129, 116, 146, 126], [162, 114, 178, 131]),
        "spring-seated": EyePair([163, 151, 201, 179], [240, 135, 278, 165]),
        "summer-seated": EyePair([162, 151, 199, 179], [241, 134, 278, 165]),
        "autumn-seated": EyePair([162, 151, 201, 179], [242, 135, 280, 165]),
        "winter-seated": EyePair([161, 151, 200, 179], [239, 134, 278, 165]),
        "spring-rising": EyePair([137, 153, 176, 183], [216, 134, 252, 164]),
        "summer-rising": EyePair([137, 153, 177, 183], [215, 134, 252, 164]),
        "autumn-rising": EyePair([158, 153, 198, 184], [237, 134, 274, 165]),
        "winter-rising": EyePair([179, 152, 218, 182], [256, 134, 293, 164]),
        "spring-standing": EyePair([100, 140, 139, 167], [175, 125, 210, 155]),
        "summer-standing": EyePair([97, 140, 136, 168], [172, 125, 208, 155]),
        "autumn-standing": EyePair([99, 141, 139, 169], [174, 125, 210, 155]),
        "winter-standing": EyePair([96, 139, 136, 167], [172, 123, 209, 153]),
    ]
}
