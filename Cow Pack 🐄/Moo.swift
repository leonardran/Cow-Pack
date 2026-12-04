//
//  Moo.swift
//  Cow Pack 🐄
//

import AVFoundation
import Foundation

/// The cow's moo. The sound is a real cow recorded at Mudchute City Farm (Secretlondon, CC BY-SA
/// 3.0), bundled in Resources/Sounds; if that file is ever missing the moo is synthesized instead,
/// so the app never falls silent. A varispeed unit nudges every moo to a slightly different pitch,
/// so it never sounds like the same sample twice.
final class MooEngine {

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let varispeed = AVAudioUnitVarispeed()

    private var buffer: AVAudioPCMBuffer?
    private var format: AVAudioFormat?
    private var running = false
    private var failed = false

    /// Gentle enough to live with: quiet in the mix, and never startling.
    private let mixVolume: Float = 0.55
    private static let targetPeak: Float = 0.62

    var isMuted = false {
        didSet {
            if isMuted { player.stop() }
        }
    }

    init() {
        if let recorded = MooEngine.loadRecordedMoo() {
            buffer = recorded
            format = recorded.format
        } else if let synthesized = MooEngine.makeBuffer(format: AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)) {
            buffer = synthesized
            format = synthesized.format
        }
    }

    /// Plays one moo, at a slightly random pitch.
    func moo() {
        guard !isMuted, !failed, let buffer else { return }
        guard startIfNeeded() else { return }

        varispeed.rate = Float.random(in: 0.92...1.08)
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

    // MARK: - The recorded moo

    private static func loadRecordedMoo() -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: "cow-moo", withExtension: "mp3", subdirectory: "Sounds")
        else { return nil }
        return loadRecordedMoo(from: url)
    }

    /// Reads a moo file, trims the silence around it and sets it to a comfortable level.
    static func loadRecordedMoo(from url: URL) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let format = file.processingFormat
        let channelCount = Int(format.channelCount)
        guard channelCount > 0 else { return nil }

        // Compressed files cannot be read in one go straight to their reported length, so it is
        // decoded in chunks instead.
        var channels = [[Float]](repeating: [], count: channelCount)
        let chunkFrames: AVAudioFrameCount = 8_192
        guard let chunk = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkFrames) else { return nil }

        while true {
            do {
                try file.read(into: chunk, frameCount: chunkFrames)
            } catch {
                break
            }
            let frames = Int(chunk.frameLength)
            if frames == 0 { break }
            guard let data = chunk.floatChannelData else { break }
            for channel in 0..<channelCount {
                channels[channel].append(contentsOf: UnsafeBufferPointer(start: data[channel], count: frames))
            }
        }

        let count = channels[0].count
        guard count > 1_000 else { return nil }

        var peak: Float = 0
        for channel in 0..<channelCount {
            for value in channels[channel] { peak = max(peak, abs(value)) }
        }
        guard peak > 0.0001 else { return nil }

        // Trim the quiet head and tail so the moo comes out promptly.
        let threshold = peak * 0.04
        func loud(_ index: Int) -> Bool {
            for channel in 0..<channelCount where abs(channels[channel][index]) > threshold { return true }
            return false
        }

        var first = 0
        while first < count - 1 && !loud(first) { first += 1 }
        var last = count - 1
        while last > first && !loud(last) { last -= 1 }

        let padding = Int(format.sampleRate * 0.05)
        let start = max(0, first - padding)
        let end = min(count - 1, last + padding)
        let length = end - start + 1
        guard length > 1_000,
              let trimmed = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(length)),
              let trimmedChannels = trimmed.floatChannelData
        else { return nil }

        trimmed.frameLength = AVAudioFrameCount(length)
        let scale = targetPeak / peak
        for channel in 0..<channelCount {
            for index in 0..<length {
                trimmedChannels[channel][index] = channels[channel][start + index] * scale
            }
        }
        return trimmed
    }

    // MARK: - The fallback moo

    /// One synthesized moo, used only if the recorded sound cannot be read: a falling, slightly
    /// wobbly pitch over an "oo" vowel, with a breathy edge and a soft attack and release.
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

            let lift = 0.06 * sin(min(1, progress / 0.25) * .pi)
            let fall = 0.36 * smoothstep(max(0, (progress - 0.2) / 0.8))
            let vibrato = 0.012 * sin(2 * .pi * 5.2 * time)
            let frequency = 158.0 * (1 + lift - fall + vibrato)

            phase += 2 * .pi * frequency / sampleRate

            var sample = 0.0
            for harmonic in 1...14 {
                let partial = frequency * Double(harmonic)
                let first = exp(-pow((partial - 320) / 190, 2))
                let second = exp(-pow((partial - 800) / 300, 2))
                let air = 0.05 / Double(harmonic)
                sample += sin(phase * Double(harmonic)) * (0.55 * first + 0.40 * second + air)
            }

            noise = noise * 0.93 + Double.random(in: -1...1) * 0.07
            sample += noise * 0.08 * (1 - progress * 0.6)
            sample *= 1 - 0.12 * sin(2 * .pi * 24 * time)
            sample *= min(1, time / 0.10) * min(1, (duration - time) / 0.32)

            samples[index] = Float(sample)
            peak = max(peak, abs(sample))
        }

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
