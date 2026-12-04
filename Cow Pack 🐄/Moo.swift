//
//  Moo.swift
//  Cow Pack 🐄
//

import AVFoundation
import Foundation

/// The cow's moo, synthesized at launch from a few harmonics shaped like an "oo" vowel, so the app
/// carries no audio files at all. Each moo is nudged to a slightly different pitch by a varispeed
/// unit, so it never sounds like the same sample twice.
final class MooEngine {

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let varispeed = AVAudioUnitVarispeed()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)

    private var buffer: AVAudioPCMBuffer?
    private var running = false
    private var failed = false

    /// Gentle enough to live with: quiet in the mix, and never startling.
    private let mixVolume: Float = 0.55

    var isMuted = false {
        didSet {
            if isMuted { player.stop() }
        }
    }

    init() {
        buffer = MooEngine.makeBuffer(format: format)
    }

    /// Plays one moo, at a slightly random pitch.
    func moo() {
        guard !isMuted, !failed, let buffer else { return }
        guard startIfNeeded() else { return }

        varispeed.rate = Float.random(in: 0.90...1.10)
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    private func startIfNeeded() -> Bool {
        if running { return true }
        guard let format else { failed = true; return false }

        engine.attach(player)
        engine.attach(varispeed)
        engine.connect(player, to: varispeed, format: format)
        engine.connect(varispeed, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = mixVolume

        do {
            try engine.start()
            player.play()
            running = true
            return true
        } catch {
            // No audio output available: stay silent rather than falling over.
            failed = true
            return false
        }
    }

    // MARK: - Synthesis

    /// One moo: a falling, slightly wobbly pitch over an "oo" vowel, with a breathy edge and a
    /// soft attack and release so it never clicks.
    static func makeBuffer(format: AVAudioFormat?) -> AVAudioPCMBuffer? {
        guard let format else { return nil }

        let sampleRate = format.sampleRate
        let duration = 1.45
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        var phase = 0.0
        var noise = 0.0
        var peak = 0.0
        var samples = [Float](repeating: 0, count: Int(frameCount))

        for index in 0..<Int(frameCount) {
            let time = Double(index) / sampleRate
            let progress = min(1, time / duration)

            // Pitch: a small lift at the start, then the long fall that makes it a moo.
            let lift = 0.06 * sin(min(1, progress / 0.25) * .pi)
            let fall = 0.36 * smoothstep(max(0, (progress - 0.2) / 0.8))
            let vibrato = 0.012 * sin(2 * .pi * 5.2 * time)
            let frequency = 158.0 * (1 + lift - fall + vibrato)

            phase += 2 * .pi * frequency / sampleRate

            // "oo": two formants near 320 Hz and 800 Hz, plus a little upper colour.
            var sample = 0.0
            for harmonic in 1...14 {
                let partial = frequency * Double(harmonic)
                let first = exp(-pow((partial - 320) / 190, 2))
                let second = exp(-pow((partial - 800) / 300, 2))
                let air = 0.05 / Double(harmonic)
                let weight = 0.55 * first + 0.40 * second + air
                sample += sin(phase * Double(harmonic)) * weight
            }

            // A breathy, slightly rough edge, so it is a cartoon cow and not a sine wave.
            noise = noise * 0.93 + Double.random(in: -1...1) * 0.07
            sample += noise * 0.08 * (1 - progress * 0.6)
            sample *= 1 - 0.12 * sin(2 * .pi * 24 * time)

            // Soft attack, gentle release.
            let attack = min(1, time / 0.10)
            let release = min(1, (duration - time) / 0.32)
            sample *= attack * release

            samples[index] = Float(sample)
            peak = max(peak, abs(sample))
        }

        // Normalise to a comfortable level rather than a loud one.
        let scale = peak > 0.0001 ? 0.62 / peak : 0
        for index in samples.indices {
            channel[index] = samples[index] * Float(scale)
        }

        return buffer
    }

    private static func smoothstep(_ value: Double) -> Double {
        let clamped = min(1, max(0, value))
        return clamped * clamped * (3 - 2 * clamped)
    }
}
