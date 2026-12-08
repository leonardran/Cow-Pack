//
//  Bell.swift
//  Cow Pack 🐄
//

import AppKit
import Foundation

/// The little bell on her collar. It rings once for every hoof that comes down, softly at a walk
/// and brighter and louder at a trot, which is how you hear where she is without looking.
///
/// Like her moo it is made in memory and played with `NSSound`, so there is no file to lose.
final class BellEngine {

    /// Whether the bell is heard at all, which follows the same switch as her moo.
    var isMuted = false {
        didSet {
            guard isMuted != oldValue, isMuted else { return }
            for sound in walkRings + trotRings { sound.stop() }
        }
    }

    private let walkRings: [NSSound]
    private let trotRings: [NSSound]
    /// How loud a ring is: a walk is a quiet tinkle, a trot is heard across the room.
    private let walkVolume: Float = 0.16
    private let trotVolume: Float = 0.34

    init() {
        walkRings = Self.rings(volume: 0.55, length: 0.16)
        trotRings = Self.rings(volume: 1.0, length: 0.22)
    }

    /// Rings for one hoof coming down.
    @discardableResult
    func ring(trotting: Bool) -> Bool {
        guard !isMuted else { return false }
        let sounds = trotting ? trotRings : walkRings
        guard let sound = sounds.randomElement() else { return false }
        sound.stop()
        sound.volume = trotting ? trotVolume : walkVolume
        sound.currentTime = 0
        return sound.play()
    }

    /// Rings when she has just finished a step. `phase` wraps from 1 back to 0 once a step, so the
    /// wrap is the moment to ring, and `previous` is what it was a frame ago.
    @discardableResult
    func footfall(phase: Float, previous: Float, trotting: Bool) -> Bool {
        guard phase < previous else { return false }
        return ring(trotting: trotting)
    }

    // MARK: - Making the ring

    private static func rings(volume: Float, length: Double) -> [NSSound] {
        [1.0, 1.045, 0.955].compactMap { detune in
            guard let samples = samples(volume: volume, length: length, detune: detune),
                  let data = MooSynthesis.wave(samples: samples)
            else { return nil }
            return NSSound(data: data)
        }
    }

    /// A bell is not a voice: it is a few high partials that all start together and die away, the
    /// higher ones first. That handful of still, bright tones is what makes it a bell.
    private static func samples(volume: Float, length: Double, detune: Double) -> [Float]? {
        let rate = 44_100.0
        let count = Int(rate * length)
        guard count > 0 else { return nil }

        // The partials of a small brass bell, and how long each one lasts.
        let partials: [(frequency: Double, level: Double, decay: Double)] = [
            (2_090, 1.00, 7.5),
            (3_140, 0.62, 9.5),
            (4_180, 0.40, 12.0),
            (5_260, 0.26, 15.0),
            (6_330, 0.16, 19.0),
            (7_470, 0.09, 24.0)
        ]

        var samples = [Float](repeating: 0, count: count)
        for index in 0..<count {
            let time = Double(index) / rate
            // A very short attack keeps the strike from clicking, and the rest is decay.
            let strike = min(1, time / 0.0015)
            var value = 0.0
            for partial in partials {
                let envelope = exp(-partial.decay * time)
                value += partial.level * envelope
                    * sin(2 * .pi * partial.frequency * detune * time)
            }
            samples[index] = Float(value * strike)
        }

        // A comfortable level, so it is heard but never startling.
        var peak: Float = 0
        for sample in samples { peak = max(peak, abs(sample)) }
        let scale = peak > 0.0001 ? volume / peak : 0
        for index in samples.indices { samples[index] *= scale }
        return samples
    }
}
