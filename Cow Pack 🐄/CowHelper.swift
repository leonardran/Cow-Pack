//
//  CowHelper.swift
//  Cow Pack 🐄
//

import Foundation

/// The things she can do for you, not just be looked at: she tells the time, works out sums,
/// keeps a few short notes and sets reminders that come up in her bubble when they are due.
/// Everything is worked out on the Mac; nothing leaves it.
final class CowHelper {

    struct Reminder {
        let due: Date
        let text: String
    }

    /// Her notes, kept between launches so she remembers what you asked her to.
    private(set) var notes: [String] {
        didSet { UserDefaults.standard.set(notes, forKey: Self.notesKey) }
    }
    private(set) var reminders: [Reminder] = []

    /// Called on the main thread with a reminder's text when it comes due.
    var onReminder: ((String) -> Void)?

    private static let notesKey = "cowNotes"
    private var timer: Timer?

    init(withoutTimer: Bool = false) {
        notes = UserDefaults.standard.stringArray(forKey: Self.notesKey) ?? []
        if !withoutTimer {
            timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
                self?.checkReminders()
            }
        }
    }

    deinit {
        timer?.invalidate()
    }

    // MARK: - Time

    /// The time now, as she says it.
    func timeNow(dutch: Bool) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: dutch ? "nl_NL" : "en_US")
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: Date())
        return dutch ? "Het is \(time)." : "It's \(time)."
    }

    /// The day and date now.
    func dateNow(dutch: Bool) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: dutch ? "nl_NL" : "en_US")
        formatter.dateStyle = .full
        let date = formatter.string(from: Date())
        return dutch ? "Vandaag is het \(date)." : "Today is \(date)."
    }

    // MARK: - Sums

    /// Works out a plain sum such as "12 * (3 + 4)" or "2 + 2". Returns nil when the text is not
    /// a sum she can work out, so ordinary talk falls through to her chatter. It is worked out here,
    /// by hand, because a format string or expression parser can throw on anything unexpected.
    static func calculate(_ text: String) -> Double? {
        var expression = text.lowercased()
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "x", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: ",", with: ".")
        for filler in ["what is", "what's", "wat is", "hoeveel is", "reken uit", "calculate", "bereken",
                       "is", "=", "?"] {
            expression = expression.replacingOccurrences(of: filler, with: " ")
        }
        expression = expression.replacingOccurrences(of: " min ", with: " - ")
        expression = expression.trimmingCharacters(in: .whitespacesAndNewlines)

        // Only digits, operators, brackets and dots may remain, and there has to be a sum in there.
        let allowed = CharacterSet(charactersIn: "0123456789.+-*/() ")
        guard !expression.isEmpty,
              expression.unicodeScalars.allSatisfy({ allowed.contains($0) }),
              expression.contains(where: { $0.isNumber }),
              expression.contains(where: { "+-*/".contains($0) }) || expression.contains("(")
        else { return nil }

        var scanner = SumParser(expression)
        guard let value = scanner.sum(), scanner.isAtEnd(), value.isFinite else { return nil }
        return value
    }

    /// A tiny parser for a sum: numbers, + - * /, brackets and a leading sign, worked out in the
    /// order arithmetic asks for. Nothing here can throw.
    private struct SumParser {
        private let characters: [Character]
        private var position = 0

        init(_ text: String) {
            characters = Array(text)
        }

        /// True when the whole text was used up.
        mutating func isAtEnd() -> Bool {
            skipSpaces()
            return position >= characters.count
        }

        /// A sum, of terms joined by + or -.
        mutating func sum() -> Double? {
            guard var value = term() else { return nil }
            while let operation = next(of: "+-") {
                guard let right = term() else { return nil }
                value = operation == "+" ? value + right : value - right
            }
            return value
        }

        /// A term, of factors joined by * or /.
        private mutating func term() -> Double? {
            guard var value = factor() else { return nil }
            while let operation = next(of: "*/") {
                guard let right = factor() else { return nil }
                if operation == "/" {
                    // Dividing by zero is not something she can answer.
                    guard abs(right) > 1e-12 else { return nil }
                    value /= right
                } else {
                    value *= right
                }
            }
            return value
        }

        /// A number, a bracket, or either of those with a sign in front.
        private mutating func factor() -> Double? {
            guard let sign = next(of: "+-") else { return number() }
            guard let value = factor() else { return nil }
            return sign == "-" ? -value : value
        }

        private mutating func number() -> Double? {
            skipSpaces()
            if let opening = next(of: "("), opening == "(" {
                guard let value = sum(), next(of: ")") == ")" else { return nil }
                return value
            }

            skipSpaces()
            let start = position
            var seenDot = false
            while position < characters.count {
                let character = characters[position]
                if character.isNumber {
                    position += 1
                } else if character == ".", !seenDot {
                    seenDot = true
                    position += 1
                } else {
                    break
                }
            }
            guard position > start else { return nil }
            return Double(String(characters[start..<position]))
        }

        /// The next of the given characters, if that is what comes next.
        private mutating func next(of options: String) -> Character? {
            skipSpaces()
            guard position < characters.count, options.contains(characters[position]) else { return nil }
            position += 1
            return characters[position - 1]
        }

        private mutating func skipSpaces() {
            while position < characters.count, characters[position] == " " { position += 1 }
        }
    }

    static func describe(_ value: Double, dutch: Bool) -> String {
        let text = value == value.rounded() && abs(value) < 1e15
            ? String(Int64(value))
            : String(format: "%.4g", value)
        return dutch ? "Dat is \(text)." : "That's \(text)."
    }

    // MARK: - Notes

    func addNote(_ text: String, dutch: Bool) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return dutch ? "Wat moet ik opschrijven?" : "What should I write down?"
        }
        notes.append(trimmed)
        return dutch ? "Opgeschreven: \(trimmed)" : "Written down: \(trimmed)"
    }

    func listNotes(dutch: Bool) -> String {
        guard !notes.isEmpty else {
            return dutch ? "Ik heb nog niets opgeschreven." : "I haven't written anything down yet."
        }
        let numbered = notes.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        return numbered
    }

    func removeNote(at number: Int, dutch: Bool) -> String {
        guard number >= 1, number <= notes.count else {
            return dutch ? "Die notitie heb ik niet." : "I don't have that note."
        }
        let removed = notes.remove(at: number - 1)
        return dutch ? "Doorgestreept: \(removed)" : "Crossed off: \(removed)"
    }

    // MARK: - Reminders

    /// Sets a reminder for a number of minutes from now, e.g. "remind me in 10 minutes to stretch".
    func remind(inMinutes minutes: Double, text: String, dutch: Bool) -> String {
        let due = Date().addingTimeInterval(minutes * 60)
        reminders.append(Reminder(due: due, text: text))
        let when = Int(minutes.rounded())
        return dutch
            ? "Ik herinner je er over \(when) minuut\(when == 1 ? "" : "en") aan: \(text)"
            : "I'll remind you in \(when) minute\(when == 1 ? "" : "s"): \(text)"
    }

    /// Runs the check now, for tests.
    func checkRemindersForTest() { checkReminders() }

    private func checkReminders() {
        let now = Date()
        let due = reminders.filter { $0.due <= now }
        guard !due.isEmpty else { return }
        reminders.removeAll { $0.due <= now }
        for reminder in due {
            onReminder?(reminder.text)
        }
    }

    /// What she says back when she has been asked for a reminder.
    static func reminderAck(_ minutes: Double, text: String, dutch: Bool) -> String {
        let when = Int(minutes.rounded())
        return dutch
            ? "Ik herinner je er over \(when) minuut\(when == 1 ? "" : "en") aan: \(text)"
            : "I'll remind you in \(when) minute\(when == 1 ? "" : "s"): \(text)"
    }

    /// The reminders still waiting, for her to list.
    func pendingReminders(dutch: Bool) -> String {
        guard !reminders.isEmpty else {
            return dutch ? "Niets dat ik nog in de gaten houd." : "Nothing I'm waiting on."
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: dutch ? "nl_NL" : "en_US")
        formatter.dateFormat = "HH:mm"
        return reminders.map { "\(formatter.string(from: $0.due)) — \($0.text)" }.joined(separator: "\n")
    }

    // MARK: - Reading what you asked

    /// Pulls a reminder out of a sentence such as "remind me in 10 minutes to stretch".
    static func parseReminder(_ text: String) -> (minutes: Double, text: String)? {
        let lowered = text.lowercased()
        guard lowered.contains("remind") || lowered.contains("herinner") else { return nil }

        let pattern = #"(\d+(?:[.,]\d+)?)\s*(minute|minutes|min|minuut|minuten|hour|hours|uur)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: lowered, range: NSRange(lowered.startIndex..., in: lowered)),
              let numberRange = Range(match.range(at: 1), in: lowered),
              let unitRange = Range(match.range(at: 2), in: lowered),
              let number = Double(lowered[numberRange].replacingOccurrences(of: ",", with: "."))
        else { return nil }

        let unit = String(lowered[unitRange])
        let minutes = unit.hasPrefix("h") || unit == "uur" ? number * 60 : number

        // What to remind her of: the words after "to" (or "om"), or the whole rest of the sentence.
        var what = ""
        if let toRange = lowered.range(of: " to ") ?? lowered.range(of: " om ") {
            what = String(lowered[toRange.upperBound...])
        } else if let matchEnd = Range(match.range, in: lowered) {
            what = String(lowered[matchEnd.upperBound...])
        }
        what = what.trimmingCharacters(in: .whitespacesAndNewlines)
        if what.isEmpty { what = "time's up" }
        return (minutes, what)
    }

    /// True when what you typed is calling her: her name, anywhere in the sentence.
    static func isCalling(_ text: String, name: String) -> Bool {
        let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard wanted.count >= 2 else { return false }
        let words = text.lowercased().split { !$0.isLetter && !$0.isNumber }
        return words.contains { $0 == wanted }
    }
}
