import Foundation

/// Turns sound into what human ears (and the Apple Watch) count: deep hums from fans, fridges
/// and air conditioners are turned down a lot, mid sounds like voices pass almost unchanged.
///
/// This is the standard "A-weighting" curve (IEC 61672). It is built from three small filters
/// in a row, each made from the textbook analog formula and converted for the mic's sample rate.
/// Overall gain is set so a 1 kHz tone passes at exactly 0 dB, as the standard requires.
///
/// Not thread-safe: use one instance from the audio thread only.
final class AWeightingFilter {
    private struct Biquad {
        var b0, b1, b2, a1, a2: Double
        var z1 = 0.0, z2 = 0.0

        /// Bilinear transform of (nb2 s² + nb1 s + nb0) / (s² + da1 s + da0).
        init(nb2: Double, nb1: Double, nb0: Double, da1: Double, da0: Double, k: Double) {
            let k2 = k * k
            let a0 = k2 + da1 * k + da0
            b0 = (nb2 * k2 + nb1 * k + nb0) / a0
            b1 = (-2 * nb2 * k2 + 2 * nb0) / a0
            b2 = (nb2 * k2 - nb1 * k + nb0) / a0
            a1 = (-2 * k2 + 2 * da0) / a0
            a2 = (k2 - da1 * k + da0) / a0
        }

        mutating func process(_ x: Double) -> Double {
            // Transposed direct form II: stable and cheap.
            let y = b0 * x + z1
            z1 = b1 * x - a1 * y + z2
            z2 = b2 * x - a2 * y
            return y
        }

        /// Gain of this section at angular frequency w (radians per sample).
        func magnitude(at w: Double) -> Double {
            func mag(_ c0: Double, _ c1: Double, _ c2: Double) -> Double {
                let re = c0 + c1 * cos(w) + c2 * cos(2 * w)
                let im = -c1 * sin(w) - c2 * sin(2 * w)
                return (re * re + im * im).squareRoot()
            }
            return mag(b0, b1, b2) / mag(1, a1, a2)
        }
    }

    private var sections: [Biquad]
    private let gain: Double

    init(sampleRate fs: Double) {
        let w1 = 2 * Double.pi * 20.598997
        let w2 = 2 * Double.pi * 107.65265
        let w3 = 2 * Double.pi * 737.86223
        let k = 2 * fs
        // Pre-warp the top cut-off so it lands at 12 kHz after conversion (it sits close to
        // the highest frequency the mic can capture, where the conversion squeezes things).
        let w4 = k * tan(2 * Double.pi * 12194.217 / k)

        sections = [
            // Two low cut-offs at ~20 Hz: removes rumble.
            Biquad(nb2: 1, nb1: 0, nb0: 0, da1: 2 * w1, da0: w1 * w1, k: k),
            // Gentle slope between ~100 and ~740 Hz: turns hums down.
            Biquad(nb2: 1, nb1: 0, nb0: 0, da1: w2 + w3, da0: w2 * w3, k: k),
            // Two high cut-offs at ~12 kHz.
            Biquad(nb2: 0, nb1: 0, nb0: 1, da1: 2 * w4, da0: w4 * w4, k: k),
        ]

        let w1k = 2 * Double.pi * 1000 / fs
        let response = sections.reduce(1.0) { $0 * $1.magnitude(at: w1k) }
        gain = 1 / response
    }

    func process(_ x: Float) -> Float {
        var y = Double(x)
        for i in sections.indices { y = sections[i].process(y) }
        return Float(y * gain)
    }
}
