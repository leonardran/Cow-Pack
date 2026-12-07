//
//  Moo.swift
//  Cow Pack 🐄
//

import AppKit
import Foundation

/// The cow's moo, made on the Mac so the app needs no sound file of its own: her own moo, a deeper one,
/// a calf's, and a very loud bass-boosted one that only plays when it is asked for. Every voice is written
/// in memory and played with NSSound, which a menu-bar pet can rely on even when an audio engine cannot
/// start. Each moo is one of a few slightly different pitches, so it never sounds the same twice in a row.
final class MooEngine {

    /// Gentle enough to live with: quiet, and never startling. The bass-boosted voice is not: it is as
    /// loud as the Mac can play.
    private let mixVolume: Float = 0.55
    private let loudVolume: Float = 1.0

    /// Her voice switched off: nothing is played at all.
    var isMuted = false
    /// Whether she has more than one moo: a deep one and a calf's as well as her own.
    var extraVoices = true
    /// The very loud, bass-boosted moo.
    var loudMoo = false
    /// True for her calf: her moo is the higher, smaller one, and never the deep, the
    /// bass-boosted or the loud one, whatever the settings say.
    var isCalf = false

    /// Every voice, one entry per pitch it is kept at.
    private var own: [NSSound] = []
    private var deep: [NSSound] = []
    private var calf: [NSSound] = []
    private var bass: [NSSound] = []

    init() {
        own = MooEngine.voices(named: "moo", pitches: [0.95, 1.0, 1.06],
                                base: 1_760, duration: 0.42, drive: 1,
                                partials: [(1.00, 0.70, 7.5), (2.41, 0.45, 9.5), (3.93, 0.28, 12.0),
                                           (5.47, 0.16, 15.0), (7.10, 0.10, 18.0)])
        deep = MooEngine.voices(named: "deep", pitches: [1.0],
                                 base: 880, duration: 0.60, drive: 1,
                                 partials: [(1.00, 0.75, 5.5), (2.00, 0.40, 7.5),
                                            (3.10, 0.22, 10.0), (4.60, 0.10, 13.0)])
        calf = MooEngine.voices(named: "calf", pitches: [1.0],
                                 base: 2_380, duration: 0.34, drive: 1,
                                 partials: [(1.00, 0.60, 9.0), (2.70, 0.35, 11.0), (4.20, 0.20, 14.0)],
                                 vibrato: (rate: 17, depth: 0.020))
        bass = MooEngine.voices(named: "loud", pitches: [1.0],
                                 base: 430, duration: 0.78, drive: 2.6,
                                 partials: [(0.50, 0.55, 4.5), (1.00, 0.85, 5.5), (1.98, 0.55, 7.0),
                                            (3.02, 0.28, 9.5), (5.10, 0.14, 13.0)],
                                 vibrato: (rate: 4.5, depth: 0.006))
    }

    /// Plays one moo, and says whether it was heard. Nothing here can fall over: a Mac with no sound
    /// output simply stays silent and is tried again the next time she moos.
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
        if isCalf {
            // The calf's own voice: higher than her mother's, and a little quieter.
            let voice = calf.isEmpty ? own : calf
            guard let sound = voice.randomElement() else { return false }
            sound.stop()
            sound.volume = mixVolume * 0.7
            sound.currentTime = 0
            return sound.play()
        }

        let voice: [NSSound]
        if loudMoo {
            voice = bass
        } else if extraVoices {
            switch Int.random(in: 0..<10) {
            case 0...2: voice = deep.isEmpty ? own : deep
            case 3...4: voice = calf.isEmpty ? own : calf
            default: voice = own
            }
        } else {
            voice = own
        }

        guard let sound = voice.randomElement(), !voice.isEmpty else { return false }
        sound.stop()
        sound.volume = loudMoo ? loudVolume : mixVolume
        sound.currentTime = 0
        return sound.play()
    }

    // MARK: - Making a voice

    /// Each voice, held in memory as a small sound of its own. There is no file to write, so there is
    /// nothing that can quietly fail and leave her silent.
    private static func voices(named name: String,
                               pitches: [Double],
                               base: Double,
                               duration: Double,
                               drive: Double,
                               partials: [(ratio: Double, gain: Double, decay: Double)],
                               vibrato: (rate: Double, depth: Double) = (0, 0)) -> [NSSound] {
        var sounds: [NSSound] = []

        for pitch in pitches {
            guard let samples = samples(base: base * pitch, duration: duration, drive: drive,
                                         partials: partials, vibrato: vibrato),
                  let data = wave(samples: samples),
                  let sound = NSSound(data: data)
            else { continue }
            sounds.append(sound)
        }
        return sounds
    }

    /// One moo, from a handful of partials that each die away, with a drive that thickens it and a
    /// vibrato that wobbles it. It is brought up to a comfortable level, so it is heard but is never
    /// startling.
    private static func samples(base: Double,
                                duration: Double,
                                drive: Double,
                                partials: [(ratio: Double, gain: Double, decay: Double)],
                                vibrato: (rate: Double, depth: Double)) -> [Float]? {
        let sampleRate = 44_100.0
        let count = Int(sampleRate * duration)
        guard count > 100 else { return nil }

        var samples = [Float](repeating: 0, count: count)
        var peak = 0.0
        for index in 0..<count {
            let time = Double(index) / sampleRate
            let wobble = 1 + vibrato.depth * sin(2 * .pi * vibrato.rate * time)
            let attack = min(1, time / 0.006)
            let release = min(1, (duration - time) / 0.05)
            var sample = 0.0
            for partial in partials {
                let frequency = base * partial.ratio * wobble
                sample += sin(2 * .pi * frequency * time) * partial.gain * exp(-time * partial.decay)
            }
            sample = tanh(sample * drive) * attack * release
            samples[index] = Float(sample)
            peak = max(peak, abs(sample))
        }

        let scale = peak > 0.0001 ? 0.62 / peak : 0
        for index in samples.indices {
            samples[index] *= Float(scale)
        }
        return samples
    }

    /// The samples as a plain 16-bit mono sound file, which any Mac can play.
    private static func wave(samples: [Float], sampleRate: UInt32 = 44_100) -> Data? {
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
}
