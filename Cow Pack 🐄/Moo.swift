//
//  Moo.swift
//  Cow Pack 🐄
//

import AVFoundation
import Foundation

/// The cow's moo, synthesized so the app needs no sound file: her own moo, a deeper one and a calf's,
/// and a very loud bass-boosted one that is startling and only plays when it is asked for. A varispeed
/// unit nudges every moo to a slightly different pitch, so it never sounds like the same sample twice.
final class MooEngine {

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let varispeed = AVAudioUnitVarispeed()

    private var running = false
    private static let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)

    /// Gentle enough to live with: quiet in the mix, and never startling. The bass-boosted voice is
    /// not: it is as loud as the Mac can play.
    private let mixVolume: Float = 0.55
    private let loudVolume: Float = 1.0

    var isMuted = false {
        didSet {
            if isMuted { player.stop() }
        }
    }

    /// Whether she has more than one moo: a deep one and a calf's as well as her own.
    var extraVoices = true
    /// The very loud, bass-boosted moo.
    var loudMoo = false

    private let own: AVAudioPCMBuffer?
    private let deep: AVAudioPCMBuffer?
    private let calf: AVAudioPCMBuffer?
    private let bass: AVAudioPCMBuffer?

    init() {
        let standard = MooEngine.format
        own = MooEngine.makeVoice(format: standard,
                                    base: 1_760, duration: 0.42, drive: 1,
                                    partials: [(1.00, 0.70, 7.5), (2.41, 0.45, 9.5), (3.93, 0.28, 12.0),
                                               (5.47, 0.16, 15.0), (7.10, 0.10, 18.0)])
        deep = MooEngine.makeVoice(format: standard,
                                     base: 880, duration: 0.60, drive: 1,
                                     partials: [(1.00, 0.75, 5.5), (2.00, 0.40, 7.5),
                                                (3.10, 0.22, 10.0), (4.60, 0.10, 13.0)])
        calf = MooEngine.makeVoice(format: standard,
                                     base: 2_380, duration: 0.34, drive: 1,
                                     partials: [(1.00, 0.60, 9.0), (2.70, 0.35, 11.0), (4.20, 0.20, 14.0)],
                                     vibrato: (rate: 17, depth: 0.020))
        bass = MooEngine.makeVoice(format: standard,
                                     base: 430, duration: 0.78, drive: 2.6,
                                     partials: [(0.50, 0.55, 4.5), (1.00, 0.85, 5.5), (1.98, 0.55, 7.0),
                                                (3.02, 0.28, 9.5), (5.10, 0.14, 13.0)],
                                     vibrato: (rate: 4.5, depth: 0.006))
    }

    /// Plays one moo at a slightly random pitch, and says whether it was heard. A Mac with no audio
    /// output, or her voice switched off, stays silent instead of falling over, and is tried again the
    /// next time she is asked to moo.
    @discardableResult
    func moo() -> Bool {
        guard !isMuted else { return false }

        let voice: AVAudioPCMBuffer?
        let pitch: ClosedRange<Float>
        if loudMoo {
            (voice, pitch) = (bass, 0.82...0.92)
        } else if extraVoices {
            switch Int.random(in: 0..<10) {
            case 0...2: (voice, pitch) = (deep, 0.86...0.98)
            case 3...4: (voice, pitch) = (calf, 0.96...1.10)
            default: (voice, pitch) = (own, 0.92...1.08)
            }
        } else {
            (voice, pitch) = (own, 0.92...1.08)
        }

        guard let voice, startIfNeeded() else { return false }
        engine.mainMixerNode.outputVolume = loudMoo ? loudVolume : mixVolume
        varispeed.rate = Float.random(in: pitch)
        player.scheduleBuffer(voice, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }
        return true
    }

    private func startIfNeeded() -> Bool {
        if running { return true }
        guard let format = MooEngine.format else { return false }

        if engine.attachedNodes.isEmpty {
            engine.attach(player)
            engine.attach(varispeed)
            engine.connect(player, to: varispeed, format: format)
            engine.connect(varispeed, to: engine.mainMixerNode, format: format)
        }

        do {
            try engine.start()
            player.play()
            running = true
            return true
        } catch {
            // No audio output right now: stay silent, and try again on the next moo.
            return false
        }
    }

    /// One moo, from a handful of partials that each die away, with a drive that thickens it and a
    /// vibrato that wobbles it.
    static func makeVoice(format: AVAudioFormat?,
                            base: Double,
                            duration: Double,
                            drive: Double,
                            partials: [(ratio: Double, gain: Double, decay: Double)],
                            vibrato: (rate: Double, depth: Double) = (0, 0)) -> AVAudioPCMBuffer? {
        guard let format else { return nil }

        let sampleRate = format.sampleRate
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        var peak = 0.0
        var samples = [Float](repeating: 0, count: Int(frameCount))

        for index in 0..<Int(frameCount) {
            let time = Double(index) / sampleRate
            let wobble = 1 + vibrato.depth * sin(2 * .pi * vibrato.rate * time)
            let attack = min(1, time / 0.006)
            var sample = 0.0
            for partial in partials {
                let frequency = base * partial.ratio * wobble
                sample += sin(2 * .pi * frequency * time) * partial.gain * exp(-time * partial.decay)
            }
            sample = tanh(sample * drive) * attack
            samples[index] = Float(sample)
            peak = max(peak, abs(sample))
        }

        // Brought up to a comfortable level, so the moo is heard but is never startling.
        let scale = peak > 0.0001 ? 0.62 / peak : 0
        for index in samples.indices {
            channel[index] = samples[index] * Float(scale)
        }
        return buffer
    }
}
