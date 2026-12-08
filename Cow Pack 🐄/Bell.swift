//
//  Bell.swift
//  Cow Pack 🐄
//

import AppKit
import Foundation

/// The brass bell on her collar. It rings with her steps: a small, soft ring as she walks, and a
/// louder, quicker one when she trots. Like her moo, it is made on the Mac and held in memory, so the
/// app needs no sound file for it.
final class BellEngine {

    /// Her bell switched off: nothing rings.
    var isMuted = false

    /// The walk's ring: soft and high, a little lower than a trot's.
    private var walkRings: [NSSound] = []
    /// The trot's ring: louder and brighter, the bell swinging harder.
    private var trotRings: [NSSound] = []

    /// The step she last rang on, so one ring is heard per footfall and not one per frame.
    private var lastRingAt: Float = -1

    init() {
        walkRings = BellEngine.rings(base: 2_640, decay: 9.0, gain: 0.32, count: 3)
        trotRings = BellEngine.rings(base: 2_960, decay: 6.5, gain: 0.55, count: 3)
    }

    /// Rings once for a footfall, quietly at a walk and louder at a trot. Returns whether it rang.
    @discardableResult
    func ring(trotting: Bool) -> Bool {
        guard !isMuted else { return false }
        let pool = trotting ? trotRings : walkRings
        guard let sound = pool.randomElement() else { return false }
        sound.stop()
        sound.currentTime = 0
        return sound.play()
    }

    /// Rings for a footfall, once per step: the wanderer calls this each time a hoof comes down.
    /// The clock is her own, so a step is only rung once however many frames it lasts.
    func footfall(at clock: Float, trotting: Bool, interval: Float) {
        guard clock - lastRingAt >= interval else { return }
        lastRingAt = clock
        ring(trotting: trotting)
    }

    // MARK: - Making the rings

    /// A few rings at slightly different pitches, so no two in a row sound the same.
    private static func rings(base: Double, decay: Double, gain: Double, count: Int) -> [NSSound] {
        (0..<count).compactMap { index in
            let pitch = 1.0 + Double(index) * 0.035
            guard let samples = ringSamples(frequency: base * pitch, decay: decay, gain: gain),
                  let data = MooSynthesis.wave(samples: samples)
            else { return nil }
            return NSSound(data: data)
        }
    }

    /// One soft bell ring: a handful of inharmonic partials, each dying away, so it reads as metal
    /// and not as a tone. Brought to a gentle level.
    private static func ringSamples(frequency: Double, decay: Double, gain: Double) -> [Float]? {
        let sampleRate = 44_100.0
        let duration = 0.9
        let count = Int(sampleRate * duration)
        guard count > 100 else { return nil }

        // Ratios that belong to a real bell's bronze, not to a whole-number harmonic series.
        let partials: [(ratio: Double, weight: Double)] = [
            (1.00, 1.0), (2.76, 0.55), (5.40, 0.30), (8.93, 0.12)
        ]

        var samples = [Float](repeating: 0, count: count)
        var peak = 0.0
        for index in 0..<count {
            let time = Double(index) / sampleRate
            let attack = min(1, time / 0.002)
            var sample = 0.0
            for partial in partials {
                let fade = exp(-time * decay * (1 + partial.ratio * 0.3))
                sample += sin(2 * .pi * frequency * partial.ratio * time) * partial.weight * fade
            }
            sample *= attack * gain
            samples[index] = Float(sample)
            peak = max(peak, abs(sample))
        }

        let scale = peak > 0.0001 ? 0.5 / peak : 0
        for index in samples.indices { samples[index] *= Float(scale) }
        return samples
    }
}
