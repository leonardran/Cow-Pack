//
//  CowVoice.swift
//  Cow Pack 🐄
//

import AVFoundation
import Foundation

/// Her voice when she has something to say: what goes up in her bubble is read out in the Mac's
/// own voice, in the language she is answering in. Nothing leaves the Mac to make it, and it can
/// be turned off in her settings.
final class CowVoice {

    private let synthesizer = AVSpeechSynthesizer()

    /// Whether she may be heard at all.
    var isEnabled = true
    /// Whether she answers in Dutch, which decides the voice that reads her lines.
    var isDutch = false {
        didSet { if isDutch != oldValue { voice = Self.pickVoice(dutch: isDutch) } }
    }

    private var voice: AVSpeechSynthesisVoice? = CowVoice.pickVoice(dutch: false)

    /// The longest line that is read out in full: a list of commands is for reading, not for
    /// listening to.
    private static let longestSpokenLine = 240

    init() {
        voice = Self.pickVoice(dutch: isDutch)
    }

    /// Reads one of her lines out, in the voice that fits her language.
    func say(_ text: String) {
        guard isEnabled else { return }
        let line = Self.spoken(text)
        guard !line.isEmpty else { return }

        let utterance = AVSpeechUtterance(string: line)
        utterance.voice = voice
        // A cow is not in a hurry, and her lines are short: a little under the usual pace, and
        // pitched up a touch so it does not sound like a newsreader.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        utterance.pitchMultiplier = 1.12
        utterance.volume = 0.95
        synthesizer.speak(utterance)
    }

    /// Stops whatever she is in the middle of saying, for when she is asked to be quiet.
    func hush() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    /// What is worth reading out loud: her words, without the markdown of a list or a command
    /// table, and nothing at all when the line is only a wall of text.
    private static func spoken(_ text: String) -> String {
        var line = text
            .replacingOccurrences(of: "\n", with: ". ")
            .replacingOccurrences(of: " — ", with: ", ")
            .replacingOccurrences(of: "…", with: ".")
        if line.count > longestSpokenLine {
            let cut = line.prefix(longestSpokenLine)
            if let stop = cut.lastIndex(where: { $0 == "." || $0 == "!" || $0 == "?" }) {
                line = String(cut[...stop])
            } else {
                line = String(cut) + "."
            }
        }
        return line.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A voice for her language, falling back to whatever the Mac has if it has no Dutch one.
    private static func pickVoice(dutch: Bool) -> AVSpeechSynthesisVoice? {
        if dutch, let dutchVoice = AVSpeechSynthesisVoice(language: "nl-NL") {
            return dutchVoice
        }
        if let english = AVSpeechSynthesisVoice(language: "en-GB") {
            return english
        }
        return AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier ?? "en")
    }
}
