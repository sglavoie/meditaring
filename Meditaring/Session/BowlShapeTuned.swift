import Foundation

extension BowlShape {
    /// A bowl like `template` but sounding at `fundamental`: a lower bowl rings a little longer and
    /// beats a little slower, and no two come out quite alike, as no two hand-hammered bowls do.
    static func tuned(_ template: BowlShape, to fundamental: Double, random: inout SplitMix64) -> BowlShape {
        let scale = template.fundamental / fundamental
        let ring = min(1.35, max(0.75, pow(scale, 0.6)))
        let beat = (1 / scale).squareRoot()
        var ratios: [Double] = []
        for (i, r) in template.ratios.enumerated() {
            ratios.append(i == 0 ? r : r * (1 + (random.unit() * 2 - 1) * 0.008))
        }
        var ringSeconds: [Double] = []
        for seconds in template.ringSeconds {
            ringSeconds.append(seconds * ring * (0.92 + 0.16 * random.unit()))
        }
        var beats: [Double] = []
        for hertz in template.beats {
            beats.append(hertz * beat * (0.85 + 0.35 * random.unit()))
        }
        return BowlShape(fundamental: fundamental, ratios: ratios, ringSeconds: ringSeconds,
                         weights: template.weights, beats: beats)
    }
}
