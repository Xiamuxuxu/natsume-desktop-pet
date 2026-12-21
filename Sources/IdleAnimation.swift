import simd

struct IdleAnimation {
    struct Patch {
        struct Sample {
            let amplitude, sine, cosineDelta: Float
        }

        struct Field {
            let shift, tangent, radial: UV

            func displacement(_ sample: Sample) -> UV {
                shift * sample.amplitude + tangent * sample.sine + radial * sample.cosineDelta
            }
        }

        let center, radius: UV
        var move: UV = .zero
        var pivot: UV? = nil
        var angle: Float = 0
        var onCat = false
        let timing: IdleCurve

        func field(at point: UV, scale: UV) -> Field {
            let distance = simd_length_squared((point - center) / radius)
            let weight = idleEase((1 - distance) / 0.87)
            let arm = point - (pivot ?? center)
            let pixels = arm * scale
            return Field(shift: weight * move, tangent: weight * UV(-pixels.y, pixels.x) / scale,
                         radial: weight * arm)
        }

        func sample(at age: Float) -> Sample {
            let amount = timing.value(at: age) * 0.78
            let turn = max(-0.20, min(0.20, angle)) * amount
            return Sample(amplitude: amount, sine: sin(turn), cosineDelta: 1 - cos(turn))
        }
    }

    struct Toy {
        let origin, move: UV
        let timing, travel: IdleCurve
    }

    let duration: Float
    let attention: IdleCurve
    let subjectX: Float
    var tilt: Float = 0
    var nod: Float = 0
    var blink = IdleCurve()
    var catStep = IdleCurve()
    var catLift = IdleCurve()
    var toy: Toy? = nil
    let patches: [Patch]
}

extension IdleAnimation {
    static let bySprite: [String: Self] = [
        "summer-1": Self(duration: 3.70, attention: .hold(0.48, 1.13, 2.41, 3.47), subjectX: 0.79,
            tilt: 0.047, nod: 0.004, blink: .pulse(2.16, 2.26, 2.48), patches: [
                Patch(center: [0.239, 0.424], radius: [0.226, 0.174], move: [-0.017, -0.009],
                      pivot: [0.172, 0.522], angle: -0.46,
                      timing: IdleCurve([[0, 0], [0.53, 1], [0.97, -0.36], [1.41, 0.87], [1.86, -0.22], [2.35, 0]])),
                Patch(center: [0.804, 0.627], radius: [0.235, 0.144], move: [0.005, 0.014],
                      onCat: true, timing: IdleCurve([[0.94, 0], [1.38, 1], [1.62, 0.16], [1.97, 0.76], [2.30, 0]])),
                Patch(center: [0.351, 0.889], radius: [0.135, 0.110], move: [0.012, -0.009],
                      pivot: [0.38, 0.773], angle: 0.056, timing: .pulse(1.44, 2.13, 3.16)),
            ]),
        "summer-2": Self(duration: 3.50, attention: .hold(0.12, 0.75, 2.05, 3.22), subjectX: 0.74,
            tilt: 0.044, nod: 0.009, blink: .hold(1.17, 1.39, 1.58, 2.08), patches: [
                Patch(center: [0.625, 0.431], radius: [0.205, 0.143], move: [0.020, -0.025],
                      pivot: [0.61, 0.540], angle: 0.15, timing: .hold(0.12, 0.94, 1.52, 2.53)),
                Patch(center: [0.795, 0.595], radius: [0.168, 0.111], move: [-0.008, 0.014],
                      onCat: true, timing: IdleCurve([[0.90, 0], [1.37, 1], [1.62, 0.26], [1.94, 0.72], [2.63, 0]])),
                Patch(center: [0.408, 0.510], radius: [0.160, 0.16], move: [-0.012, 0.009],
                      pivot: [0.366, 0.578], angle: 0.10, timing: .pulse(0.90, 1.63, 2.75)),
            ]),
        "summer-3": Self(duration: 3.60, attention: .hold(0, 0.68, 1.88, 3.35), subjectX: 0.62,
            tilt: -0.056, nod: -0.003, blink: .pulse(0.90, 1.03, 1.34), patches: [
                Patch(center: [0.332, 0.176], radius: [0.342, 0.134], move: [0.003, -0.009],
                      pivot: [0.42, 0.141], angle: 0.12, timing: .pulse(0.14, 0.68, 1.64)),
                Patch(center: [0.615, 0.415], radius: [0.205, 0.170], move: [0.018, -0.008],
                      pivot: [0.663, 0.513], angle: 0.40,
                      timing: IdleCurve([[0.42, 0], [1.00, 1], [1.51, -0.28], [2.01, 0.65], [2.67, 0]])),
                Patch(center: [0.729, 0.851], radius: [0.170, 0.102], move: [0.010, 0.012],
                      pivot: [0.67, 0.891], angle: -0.08, onCat: true, timing: .pulse(1.50, 2.14, 3.09)),
            ]),
        "summer-4": Self(duration: 3.90, attention: .hold(0.27, 0.99, 2.56, 3.72), subjectX: 0.68,
            tilt: 0.051, nod: 0.007, blink: .hold(2.17, 2.31, 2.47, 2.69), patches: [
                Patch(center: [0.177, 0.385], radius: [0.205, 0.171], move: [0.015, -0.006],
                      pivot: [0.141, 0.499], angle: 0.40,
                      timing: IdleCurve([[0, 0], [0.81, 1], [1.51, -0.21], [2.25, 0.78], [3.28, 0]])),
                Patch(center: [0.764, 0.762], radius: [0.235, 0.107], move: [0.003, -0.014],
                      onCat: true, timing: .hold(0.80, 1.58, 1.92, 2.78)),
                Patch(center: [0.910, 0.695], radius: [0.104, 0.068], move: [-0.012, -0.010],
                      onCat: true, timing: .pulse(2.26, 2.58, 3.24)),
            ]),
    ]
}
