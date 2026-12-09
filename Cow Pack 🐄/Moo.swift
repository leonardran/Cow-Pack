//
//  Moo.swift
//  Cow Pack 🐄
//

import AppKit
import Foundation

/// The two kinds of moo she can have: a proper cow's moo, or a sillier one for the fun of it.
enum MooStyle: String, CaseIterable {
    case realistic, funny
}

/// The cow's moo, made on the Mac so the app needs no sound file of its own: her own voice, a
/// deeper one, a calf's, and a very loud bass-boosted one that only plays when she is asked for it.
/// Every voice is written in memory and played with NSSound, which a menu-bar pet can rely on even
/// when an audio engine cannot start. Each moo is one of a few slightly different pitches, so it
/// never sounds the same twice in a row.
final class MooEngine {

    /// Which kind of moo she has: a real one, or a funny one.
    var style: MooStyle = .realistic

    /// Gentle enough to live with: quiet, and never startling. The bass-boosted voice is not: it is
    /// as loud as the Mac can play.
    private let mixVolume: Float = 0.55
    private let loudVolume: Float = 1.0

    /// Her voice switched off: nothing is played at all.
    var isMuted = false
    /// Whether she has more than one moo: a deep one and a calf's as well as her own.
    var extraVoices = true
    /// The very loud, bass-boosted moo.
    var loudMoo = false
    /// True for her calf: her moo is the higher, smaller one, and never the deep, the bass-boosted
    /// or the loud one, whatever the settings say.
    var isCalf = false

    /// The sounds of one style, each voice at its own handful of pitches.
    private struct Voices {
        var own: [NSSound] = []
        var deep: [NSSound] = []
        var calf: [NSSound] = []
        var bass: [NSSound] = []
    }

    private var voices: [MooStyle: Voices] = [:]

    init() {
        for style in MooStyle.allCases {
            voices[style] = MooEngine.makeVoices(style: style)
        }
    }

    /// Plays one moo, and says whether it was heard. Nothing here can fall over: a Mac with no
    /// sound output simply stays silent and is tried again the next time she moos.
    @discardableResult
    func moo() -> Bool {
        guard !isMuted else { return false }
        return speak(forced: false)
    }

    /// Plays one moo whether her voice has been kept down or not, for a command or a menu that asks
    /// for one on purpose.
    @discardableResult
    func mooNow() -> Bool {
        guard isMuted else { return speak(forced: false) }
        isMuted = false
        let heard = speak(forced: true)
        isMuted = heard
        return heard
    }

    private func speak(forced: Bool) -> Bool {
        let set = voices[style] ?? Voices()

        if isCalf {
            // The calf's own voice: higher than her mother's, and a little quieter.
            let voice = set.calf.isEmpty ? set.own : set.calf
            guard let sound = voice.randomElement() else { return false }
            sound.stop()
            sound.volume = mixVolume * 0.72
            sound.currentTime = 0
            return sound.play()
        }

        let voice: [NSSound]
        if loudMoo {
            voice = set.bass
        } else if extraVoices {
            switch Int.random(in: 0..<10) {
            case 0...2: voice = set.deep.isEmpty ? set.own : set.deep
            case 3...4: voice = set.calf.isEmpty ? set.own : set.calf
            default: voice = set.own
            }
        } else {
            voice = set.own
        }

        guard let sound = voice.randomElement(), !voice.isEmpty else { return false }
        sound.stop()
        sound.volume = loudMoo ? loudVolume : mixVolume
        sound.currentTime = 0
        return sound.play()
    }

    // MARK: - Making a voice

    private static func makeVoices(style: MooStyle) -> Voices {
        let design = MooSynthesis.design(style: style)
        return Voices(own: sounds(of: design.own, pitches: [0.94, 1.0, 1.07]),
                      deep: sounds(of: design.deep, pitches: [1.0]),
                      calf: sounds(of: design.calf, pitches: [1.0]),
                      bass: sounds(of: design.bass, pitches: [1.0]))
    }

    private static func sounds(of voice: MooSynthesis.Voice, pitches: [Double]) -> [NSSound] {
        pitches.compactMap { pitch in
            guard let samples = MooSynthesis.samples(voice: voice, pitch: pitch),
                  let data = MooSynthesis.wave(samples: samples),
                  let sound = NSSound(data: data)
            else { return nil }
            return sound
        }
    }
}

/// Turning a voice into sound: a buzzing glottis driven through the resonances of a cow's throat
/// and nose. That is what makes it a moo rather than a bell — a voice is a buzz shaped by
/// formants, and a bell is a handful of high, still partials.
enum MooSynthesis {

    /// One voice: where the buzz sits, how long it lasts, and the throat it is sung through.
    struct Voice {
        /// The pitch of the buzz, in hertz, before the moo's own rise and fall.
        let base: Double
        let duration: Double
        /// How hard the glottis is driven, which thickens the buzz.
        let drive: Double
        /// The resonances of her throat and nose: what the buzz is shaped into a voice by.
        let formants: [(frequency: Double, bandwidth: Double, gain: Double)]
        /// A little breath over the buzz, so it never sounds like a machine.
        let breath: Double
        let vibrato: (rate: Double, depth: Double)
        /// A tremble of the whole moo, which a real cow's has.
        let tremble: Double
        /// Where the pitch is through the moo: 0 at its start, 1 at its end.
        let contour: (Double) -> Double
    }

    /// The four voices of one style.
    struct Design {
        let own: Voice
        let deep: Voice
        let calf: Voice
        let bass: Voice
    }

    // MARK: - The designs

    static func design(style: MooStyle) -> Design {
        switch style {
        case .realistic: return realistic
        case .funny: return funny
        }
    }

    /// A proper moo: a low buzz that opens, settles a little, and falls away at the end, shaped by
    /// the throat of a cow. Her own voice, a deeper one, a calf's, and a bass-boosted one.
    private static let realistic = Design(
        own: Voice(base: 136, duration: 1.05, drive: 1.8,
                   formants: [(480, 120, 2.6), (1080, 180, 1.5), (2200, 300, 0.30), (300, 90, 0.9)],
                   breath: 0.06, vibrato: (4.6, 0.006), tremble: 0.018, contour: realContour),
        deep: Voice(base: 102, duration: 1.25, drive: 2.0,
                    formants: [(420, 110, 2.6), (930, 160, 1.5), (2000, 280, 0.28), (260, 85, 0.9)],
                    breath: 0.06, vibrato: (4.0, 0.005), tremble: 0.015, contour: realContour),
        calf: Voice(base: 214, duration: 0.68, drive: 1.6,
                    formants: [(600, 140, 2.4), (1360, 200, 1.4), (2600, 320, 0.30), (370, 95, 0.8)],
                    breath: 0.06, vibrato: (6.8, 0.010), tremble: 0.025, contour: realContour),
        bass: Voice(base: 88, duration: 1.25, drive: 2.6,
                    formants: [(360, 100, 2.8), (810, 140, 1.6), (1800, 260, 0.30), (230, 80, 1.0)],
                    breath: 0.07, vibrato: (3.5, 0.005), tremble: 0.015, contour: realContour))

    /// The funny one: a nasal scoop down into a flat "uh", then a big silly "ooo" climbing at the
    /// end, with a wobble all the way through. Still a moo — just not a serious one.
    private static let funny = Design(
        own: Voice(base: 164, duration: 0.85, drive: 2.0,
                   formants: [(830, 130, 2.4), (1650, 200, 1.4), (2700, 300, 0.30), (370, 90, 0.8)],
                   breath: 0.08, vibrato: (8.5, 0.030), tremble: 0.07, contour: funnyContour),
        deep: Voice(base: 126, duration: 0.88, drive: 2.1,
                    formants: [(760, 110, 2.2), (1550, 170, 1.3), (2800, 250, 0.55), (350, 80, 0.7)],
                    breath: 0.08, vibrato: (7.0, 0.040), tremble: 0.09, contour: funnyContour),
        calf: Voice(base: 268, duration: 0.55, drive: 1.8,
                    formants: [(1000, 130, 2.1), (1900, 190, 1.3), (3200, 280, 0.55), (500, 95, 0.7)],
                    breath: 0.07, vibrato: (9.5, 0.050), tremble: 0.11, contour: funnyContour),
        bass: Voice(base: 105, duration: 0.95, drive: 2.8,
                    formants: [(650, 100, 2.4), (1400, 150, 1.4), (2600, 230, 0.55), (300, 75, 0.8)],
                    breath: 0.09, vibrato: (6.0, 0.035), tremble: 0.08, contour: funnyContour))

    /// A real moo: it opens, holds a moment, and falls away as she runs out of breath.
    private static let realContour: (Double) -> Double = { progress in
        let opening = min(1, progress / 0.18)
        let settling = 1 - 0.10 * smoothstep(0.18, 0.55, progress)
        let falling = 1 - 0.42 * smoothstep(0.55, 1.0, progress)
        return (0.88 + 0.12 * opening) * settling * falling
    }

    /// The funny one: a scoop down, a flat "uh", then a big climbing "ooo".
    private static let funnyContour: (Double) -> Double = { progress in
        if progress < 0.25 { return 1.35 - 0.55 * (progress / 0.25) }
        if progress < 0.50 { return 0.80 }
        return 0.80 + 0.85 * ((progress - 0.50) / 0.50)
    }

    // MARK: - The sound

    /// One moo, from a sawtooth glottis pushed through a resonator for each formant.
    static func samples(voice: Voice, pitch: Double) -> [Float]? {
        let sampleRate = 44_100.0
        let count = Int(sampleRate * voice.duration)
        guard count > 100 else { return nil }

        // Each formant is a two-pole resonator, ringing at its own pitch and dying away at its own
        // bandwidth. Together they are what the shape of her throat does to the buzz. The gain is
        // set so the resonance itself sits at 1, and each formant's own gain decides how loud that
        // ring is in the voice.
        let coefficients = voice.formants.map { formant -> (gain: Double, b: Double, c: Double) in
            let r = exp(-Double.pi * formant.bandwidth / sampleRate)
            let theta = 2 * Double.pi * formant.frequency / sampleRate
            let b = 2 * r * cos(theta)
            let c = -r * r
            // How much the sound would be reduced at the resonance itself, so it can be put back.
            let real = 1 - b * cos(theta) - c * cos(2 * theta)
            let imaginary = b * sin(theta) + c * sin(2 * theta)
            return ((real * real + imaginary * imaginary).squareRoot(), b, c)
        }
        var rings = [(y1: Double, y2: Double)](repeating: (0, 0), count: voice.formants.count)

        var samples = [Float](repeating: 0, count: count)
        var peak = 0.0
        var phase = 0.0
        var breath = 0.0

        for index in 0..<count {
            let time = Double(index) / sampleRate
            let progress = time / voice.duration

            // The pitch: where she is in the moo, and the wobble of a living voice.
            let wobble = 1 + voice.vibrato.depth * sin(2 * .pi * voice.vibrato.rate * time)
            let frequency = voice.base * pitch * voice.contour(progress) * wobble
            phase += frequency / sampleRate
            if phase >= 1 { phase -= 1 }

            // Her glottis: a sawtooth with a softened edge, which is the buzz of every voice, and a
            // little breath over it.
            let saw = 2 * phase - 1
            breath = breath * 0.65 + Double.random(in: -1...1) * 0.35
            let source = tanh(saw * voice.drive) + breath * voice.breath

            var shaped = 0.0
            for (formantIndex, formant) in voice.formants.enumerated() {
                let coefficient = coefficients[formantIndex]
                let y = coefficient.gain * source
                    + coefficient.b * rings[formantIndex].y1
                    + coefficient.c * rings[formantIndex].y2
                rings[formantIndex].y2 = rings[formantIndex].y1
                rings[formantIndex].y1 = y
                shaped += y * formant.gain
            }

            // Open, hold, and die away, with the tremble a cow's moo has.
            let attack = min(1, time / 0.07)
            let release = min(1, (voice.duration - time) / 0.28)
            let tremble = 1 - voice.tremble * (0.5 + 0.5 * sin(2 * .pi * 6.5 * time))
            let sample = shaped * attack * release * tremble
            samples[index] = Float(sample)
            peak = max(peak, abs(sample))
        }

        // A comfortable level, so it is heard but is never startling.
        let scale = peak > 0.0001 ? 0.62 / peak : 0
        for index in samples.indices {
            samples[index] *= Float(scale)
        }
        return samples
    }

    /// The samples as a plain 16-bit mono sound file, which any Mac can play.
    static func wave(samples: [Float], sampleRate: UInt32 = 44_100) -> Data? {
        guard !samples.isEmpty else { return nil }

        var data = Data()
        func append(_ text: String) { data.append(contentsOf: Array(text.utf8)) }
        func append32(_ value: UInt32) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        func append16(_ value: UInt16) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }

        let bytes = UInt32(samples.count * 2)
        append("RIFF")
        append32(36 + bytes)
        append("WAVE")
        append("fmt ")
        append32(16)
        append16(1)                    // plain pulse-code modulation
        append16(1)                    // one channel
        append32(sampleRate)
        append32(sampleRate * 2)       // bytes a second
        append16(2)                    // bytes a sample
        append16(16)                   // bits a sample
        append("data")
        append32(bytes)
        for sample in samples {
            let value = Int16(max(-1, min(1, sample)) * 32_767)
            append16(UInt16(bitPattern: value))
        }
        return data
    }

    /// A smooth ramp from 0 at `edge0` to 1 at `edge1`.
    private static func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        let t = min(1, max(0, (value - edge0) / (edge1 - edge0)))
        return t * t * (3 - 2 * t)
    }
}
