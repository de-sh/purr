// The purr itself: short low rumbles ~25 times a second, swelling and fading with each breath.
// Each cat tunes the same recipe differently. Every trackpad feels a bit different: tune by feel.
import Foundation

/// The cats you can pick from the menu, each with its own purr.
enum Cat: String, CaseIterable {
    case mrBeans, purrito, ministerOfMice, sirLoafsALot, chairmanMeow

    var title: String {
        switch self {
        case .mrBeans: "Mr. Beans"
        case .purrito: "Purrito"
        case .ministerOfMice: "Minister of Mice"
        case .sirLoafsALot: "Sir Loafs-a-Lot"
        case .chairmanMeow: "Chairman Meow"
        }
    }

    var blurb: String {
        switch self {
        case .mrBeans: "the classic, steady and warm"
        case .purrito: "tiny kitten, fast and fluttery"
        case .ministerOfMice: "old and dignified, deep slow rumble"
        case .sirLoafsALot: "half asleep, soft and drifting"
        case .chairmanMeow: "full motorboat, no breaks"
        }
    }

    var voice: Voice {
        switch self {
        case .mrBeans: Voice(
            inhale: .init(seconds: 1.1, rate: 27, loudness: 0.6), exhale: .init(seconds: 1.5, rate: 23, loudness: 1.0),
            gap: 0.15, jitter: 0.08, burstMS: 22, tones: [(.sine, 60, 1.0), (.sine, 120, 0.5), (.sine, 180, 0.2)],
            thump: 0.25, floor: 0.3)
        case .purrito: Voice(
            inhale: .init(seconds: 0.7, rate: 32, loudness: 0.5), exhale: .init(seconds: 0.9, rate: 29, loudness: 0.7),
            gap: 0.08, jitter: 0.12, burstMS: 14, tones: [(.sine, 110, 1.0), (.sine, 220, 0.4)],
            thump: 0.1, floor: 0.4)
        case .ministerOfMice: Voice(
            inhale: .init(seconds: 1.6, rate: 21, loudness: 0.7), exhale: .init(seconds: 2.2, rate: 19, loudness: 1.0),
            gap: 0.3, jitter: 0.04, burstMS: 32, tones: [(.sine, 45, 1.0), (.sawtooth, 90, 0.4), (.sine, 135, 0.2)],
            thump: 0.4, floor: 0.25)
        case .sirLoafsALot: Voice(
            inhale: .init(seconds: 2.0, rate: 22, loudness: 0.35), exhale: .init(seconds: 2.6, rate: 20, loudness: 0.6),
            gap: 0.5, jitter: 0.18, burstMS: 24, tones: [(.sine, 55, 1.0), (.sine, 110, 0.3)],
            thump: 0.15, floor: 0.1)
        case .chairmanMeow: Voice(
            inhale: .init(seconds: 1.0, rate: 26, loudness: 0.9), exhale: .init(seconds: 1.2, rate: 25, loudness: 1.0),
            gap: 0.04, jitter: 0.05, burstMS: 26, tones: [(.square, 65, 1.0), (.sine, 130, 0.5)],
            thump: 0.5, floor: 0.75)
        }
    }
}

/// How one cat purrs.
struct Voice {
    struct Breath { let seconds: Double, rate: Double, loudness: Float }
    enum Wave: String { case sine = "Sine", square = "Square", sawtooth = "Sawtooth" }

    let inhale: Breath, exhale: Breath
    let gap: Double                                     // pause at each breath turn, in seconds
    let jitter: Double                                  // timing wobble: real purrs are not metronomes
    let burstMS: Double                                 // length of one purr "twitch"
    let tones: [(wave: Wave, hz: Double, amp: Double)]  // the rumble under each twitch
    let thump: Double                                   // Gaussian base pulse under the tones, 0-1
    let floor: Double                                   // loudness at the start and end of a breath, 0-1

    /// One purr twitch, as a MultitouchSupport actuation dictionary.
    var twitch: CFDictionary {
        let sum = tones.reduce(0) { $0 + $1.amp }
        return [
            "BaseWaveform": ["Type": "Gaussian", "Amplitude": thump, "DurationMS": burstMS],
            "Tones": tones.map { ["Type": $0.wave.rawValue, "Amplitude": $0.amp / sum, "DurationMS": burstMS, "DelayMS": 0.0, "FrequencykHz": $0.hz / 1000] },
        ] as CFDictionary
    }

    /// Loudness at fraction `t` (0…1) of a breath: swells in, fades out.
    func envelope(_ t: Double) -> Float { Float(floor + (1 - floor) * sin(.pi * t)) }

    /// Loudness `seconds` into the purr (0 during the pauses). Draws the menu's waveforms.
    func level(at seconds: Double) -> Float {
        var t = seconds.truncatingRemainder(dividingBy: inhale.seconds + exhale.seconds + 2 * gap)
        for b in [inhale, exhale] {
            if t < b.seconds { return b.loudness * envelope(t / b.seconds) }
            t -= b.seconds + gap
            if t < 0 { return 0 }
        }
        return 0
    }
}

/// Purrs on its own thread until cancelled.
final class Purr: Thread {
    private let motor: Motor
    private let voice: Voice
    private let strength: Float

    init(motor: Motor, cat: Cat, strength: Float) {
        self.motor = motor
        self.voice = cat.voice
        self.strength = strength
        super.init()
        qualityOfService = .userInteractive
    }

    override func main() {
        let twitch = voice.twitch
        var next = Date()
        // Sleeps until an absolute deadline, so time spent in the driver doesn't add drift.
        func wait(_ s: Double) { next += s; let d = next.timeIntervalSinceNow; if d > 0 { usleep(useconds_t(d * 1e6)) } }
        while !isCancelled {
            for b in [voice.inhale, voice.exhale] where !isCancelled {
                let start = next
                while next < start + b.seconds, !isCancelled {
                    motor.play(twitch, level: strength * b.loudness * voice.envelope(next.timeIntervalSince(start) / b.seconds))
                    wait(1 / b.rate * .random(in: 1 - voice.jitter...1 + voice.jitter))
                }
                wait(voice.gap)
            }
        }
    }
}
