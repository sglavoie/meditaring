import Foundation

extension BowlMeditation {
    // MARK: - The player

    private var minutes: Double { Double(frame) / sampleRate / 60 }

    /// After a quarter of an hour everything spaces out a little more.
    private var spacing: Double { minutes >= 15 ? 1.25 : 1 }

    mutating func strikeDue() {
        if let echo {
            self.echo = nil
            strike(echo.bowl, strength: echo.strength)
            nextStrike = frame + seconds(Self.shortestGap...6)
            return
        }
        if strikesLeft == 0 && phrase != .rest { beginPhrase() }
        if phrase == .rest {
            if !restSettled {
                // Wait until everything has rung out to true silence, then leave the silence a while.
                guard awake == 0 else {
                    nextStrike = frame + Int(sampleRate)
                    return
                }
                restSettled = true
                nextStrike = frame + seconds(4...10)
                return
            }
            beginPhrase()
        }
        guard let (bowl, strength) = choose() else {
            // Nothing may be struck yet: listen a moment longer.
            nextStrike = frame + seconds(1.5...3)
            return
        }
        strike(bowl, strength: strength)
        strikesLeft -= 1
        if phrase == .shimmer && voices[bowl].size == .small && random.chance(0.35) {
            echo = (bowl, strength * (0.45 + 0.15 * random.unit()))
            nextStrike = frame + seconds(1.6...2.6)
            return
        }
        nextStrike = frame + gap(after: bowl)
    }

    /// Seconds until the next strike, after striking `bowl`.
    private mutating func gap(after bowl: Int) -> Int {
        guard strikesLeft == 0 else {
            switch phrase {
            case .shimmer: return seconds(3.5...6.5)
            default: return seconds(5...10)
            }
        }
        // The phrase ends: leave room before the next.
        switch phrase {
        case .grounding:
            // Let the large bowl fall to between 20 and 33 dB down before anything joins it.
            let fraction = 0.33 + 0.22 * random.unit()
            return Int(voices[bowl].ringFrames * fraction * spacing)
        default:
            return seconds(6...12)
        }
    }

    private mutating func seconds(_ range: ClosedRange<Double>) -> Int {
        let s = range.lowerBound + (range.upperBound - range.lowerBound) * random.unit()
        return max(1, Int(max(s * spacing, range.lowerBound) * sampleRate))
    }

    private mutating func beginPhrase() {
        let next: Phrase
        if lastPhrases.0 == nil {
            // The sit opens on a large bowl.
            next = .grounding
        } else {
            next = pickPhrase()
        }
        lastPhrases = (next, lastPhrases.0)
        phrase = next
        restSettled = false
        switch next {
        case .grounding: strikesLeft = 1
        case .conversation: strikesLeft = random.int(in: 3...6)
        case .shimmer: strikesLeft = random.int(in: 2...4)
        case .rest: strikesLeft = 0
        }
        // A shimmer needs something low beneath it; if nothing is, its first strike is a soft one.
        if next == .shimmer && !voices.indices.contains(where: { voices[$0].size != .small && decibels($0) > Self.heardDB }) {
            strikesLeft += 1
        }
    }

    private mutating func pickPhrase() -> Phrase {
        let m = minutes
        // Grounding, conversation, shimmer and rest.
        var (g, c, s, r) = m < 2 ? (0.35, 0.35, 0.12, 0.18) : m < 15 ? (0.2, 0.35, 0.23, 0.22) : (0.25, 0.25, 0.15, 0.35)
        // Never two rests running, nor the same phrase three times.
        if lastPhrases.0 == .rest { r = 0 }
        if lastPhrases.0 == lastPhrases.1 {
            switch lastPhrases.0 {
            case .grounding: g = 0
            case .conversation: c = 0
            case .shimmer: s = 0
            default: break
            }
        }
        var roll = random.unit() * (g + c + s + r)
        roll -= g
        if roll < 0 { return .grounding }
        roll -= c
        if roll < 0 { return .conversation }
        roll -= s
        if roll < 0 { return .shimmer }
        return r > 0 ? .rest : .conversation
    }

    /// The bowl to strike next and how hard, keeping every rule; nil when none may be struck yet.
    /// Allocates nothing: it runs on the render thread.
    private mutating func choose() -> (Int, Double)? {
        let first = lastPhrases.1 == nil && lastBowl < 0
        let heardLow = voices.indices.contains { voices[$0].size != .small && decibels($0) > Self.heardDB }
        var total = 0.0
        for i in voices.indices { total += weight(i, first: first, heardLow: heardLow) }
        guard total > 0 else { return nil }
        var roll = random.unit() * total
        var bowl = -1
        for i in voices.indices {
            let weight = weight(i, first: first, heardLow: heardLow)
            guard weight > 0 else { continue }
            bowl = i
            roll -= weight
            if roll < 0 { break }
        }
        var strength = strength(for: bowl)
        // Kept under the ceiling: softer when much is ringing, and not at all if that's too soft.
        let ringing = voices.indices.reduce(0.0) { $0 + pow(level($1), 2) }
        if ringing + strength * strength > Self.ceiling {
            strength = max(0, Self.ceiling - ringing).squareRoot()
            if strength < 0.25 { return nil }
        }
        return (bowl, strength)
    }

    /// How likely bowl i is to be struck next in this phrase, 0 when it mustn't be.
    private func weight(_ i: Int, first: Bool, heardLow: Bool) -> Double {
        let size = voices[i].size
        let weight: Double
        switch phrase {
        case .grounding:
            guard size == .large else { return 0 }
            // The root most often, and always first.
            weight = first ? (i == 0 ? 1 : 0) : (i == 0 ? 0.65 : 0.35)
        case .conversation:
            switch size {
            case .large: weight = 0.25
            case .medium: weight = movement(to: i)
            case .small: return 0
            }
        case .shimmer:
            if heardLow {
                guard size == .small else { return 0 }
                weight = 1
            } else {
                guard size != .small else { return 0 }
                weight = size == .large ? 0.4 : 0.6
            }
        case .rest:
            return 0
        }
        guard weight > 0, i != lastBowl, allowed(i) else { return 0 }
        return weight
    }

    /// In a conversation, moving by one bowl up or down is likeliest, by two less so. The medium
    /// bowls are the third to fifth, lowest first.
    private func movement(to i: Int) -> Double {
        guard lastBowl >= 0, voices[lastBowl].size == .medium else { return 1 }
        return abs(i - lastBowl) == 1 ? 3 : 1.5
    }

    /// Whether bowl i may be struck now: faded well down itself, no bowl a step away still loud,
    /// and not too many already heard.
    private func allowed(_ i: Int) -> Bool {
        guard decibels(i) < Self.restrikeDB else { return false }
        var heard = 0
        for j in voices.indices where j != i {
            let db = decibels(j)
            if db > Self.clashDB && clashes[i * voices.count + j] { return false }
            if db > Self.heardDB { heard += 1 }
        }
        return heard < Self.mostHeard
    }

    private mutating func strength(for bowl: Int) -> Double {
        switch voices[bowl].size {
        case .large: 0.75 + 0.25 * random.unit()
        case .medium: phrase == .shimmer ? 0.5 + 0.2 * random.unit() : 0.5 + 0.35 * random.unit()
        case .small: 0.3 + 0.25 * random.unit()
        }
    }

    private mutating func strike(_ i: Int, strength: Double) {
        let current = level(i)
        voices[i].level = (current * current + strength * strength).squareRoot()
        voices[i].levelAt = frame
        awake |= 1 << i
        voices[i].hushEnds = 0
        voices[i].bowl.strike(strength: strength, angle: random.unit() * 2 * .pi,
                              hardness: 0.0003 + 0.0003 * random.unit())
        lastBowl = i
        strikeCount += 1
        touchLeft = touchFrames
        touchLevel = 0.06 * strength
        touchSide = voices[i].side
    }
}
