//
//  CowCommand.swift
//  Cow Pack 🐄
//

import Foundation

/// The commands you can give her, typed into her window with a slash.
enum CowCommand {

    case moo, dance, sleep, sit, stand, hay, come, hide, show, quiet, loud, settings, quit, help
    case time, date, calc(String), note(String), notes, forget(Int), remind(String), reminders
    case unknown(String)

    /// Reads a slash command out of what was typed, or nothing at all when it is ordinary talk.
    static func parse(_ text: String) -> CowCommand? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("/") else { return nil }

        let parts = trimmed.dropFirst().split(separator: " ", maxSplits: 1).map(String.init)
        let name = (parts.first ?? "").lowercased()
        let rest = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
        // A bare slash asks for the list.
        if name.isEmpty { return .help }
        switch name {
        case "moo", "mooi": return .moo
        case "dance", "dans": return .dance
        case "sleep", "slaap": return .sleep
        case "sit", "zit": return .sit
        case "stand", "sta", "wake", "wakker": return .stand
        case "hay", "hooi", "food", "eten": return .hay
        case "come", "kom": return .come
        case "hide", "verstop": return .hide
        case "show", "toon": return .show
        case "quiet", "mute", "stil": return .quiet
        case "loud", "geluid": return .loud
        case "settings", "instellingen": return .settings
        case "quit", "stop", "bye": return .quit
        case "help", "commands": return .help
        case "time", "tijd", "klok": return .time
        case "date", "datum", "day": return .date
        case "calc", "calculate", "bereken", "reken", "sum", "som": return .calc(rest)
        case "note", "notitie", "write", "schrijf": return .note(rest)
        case "notes", "notities", "list": return .notes
        case "forget", "vergeet", "done": return .forget(Int(rest.split(separator: " ").first ?? "") ?? 0)
        case "remind", "herinner", "reminder": return .remind(rest)
        case "reminders", "herinneringen": return .reminders
        case "unknown": return .unknown(rest.isEmpty ? name : rest)
        default: return .unknown(name)
        }
    }

    /// One thing she can be told to do.
    struct Entry: Identifiable {
        var id: String { command }
        let command: String
        let summary: String
    }

    /// The entries that match what has been typed so far, in the order they are listed. The first
    /// one is what she will act on if you press Return.
    static func matches(for typed: String) -> [Entry] {
        let text = typed.trimmingCharacters(in: .whitespaces).lowercased()
        guard text.hasPrefix("/") else { return [] }
        let word = text.dropFirst().split(separator: " ", maxSplits: 1).first.map(String.init) ?? ""
        return entries.filter { entry in
            let name = entry.command.split(separator: " ").first.map { String($0.dropFirst()) } ?? ""
            return word.isEmpty || name.hasPrefix(word)
        }
    }

    /// Everything she can be told to do, which is also what typing a slash shows you.
    static let entries: [Entry] = [
        Entry(command: "/moo", summary: "she moos"),
        Entry(command: "/dance", summary: "she dances"),
        Entry(command: "/sit", summary: "she sits down"),
        Entry(command: "/sleep", summary: "she lies down to sleep"),
        Entry(command: "/stand", summary: "she gets up again"),
        Entry(command: "/hay", summary: "drop a bale for her"),
        Entry(command: "/come", summary: "she trots over to the mouse"),
        Entry(command: "/quiet", summary: "her mooing off"),
        Entry(command: "/loud", summary: "her mooing on again"),
        Entry(command: "/hide", summary: "take her off the desktop"),
        Entry(command: "/show", summary: "bring her back"),
        Entry(command: "/settings", summary: "open her settings"),
        Entry(command: "/time", summary: "what time it is"),
        Entry(command: "/date", summary: "what day it is"),
        Entry(command: "/calc 12 * (3 + 4)", summary: "work out a sum"),
        Entry(command: "/note buy milk", summary: "write something down"),
        Entry(command: "/notes", summary: "read your notes"),
        Entry(command: "/forget 2", summary: "cross off note 2"),
        Entry(command: "/remind 10 min stretch", summary: "a reminder in her bubble"),
        Entry(command: "/reminders", summary: "what she is still waiting on"),
        Entry(command: "/quit", summary: "quit Cow Pack")
    ]

    /// The whole list, for /help.
    static var helpText: String {
        entries.map { "\($0.command) — \($0.summary)" }.joined(separator: "\n")
    }
}
