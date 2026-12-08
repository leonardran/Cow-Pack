//
//  CowCommand.swift
//  Cow Pack 🐄
//

import Foundation

/// The commands you can give her, typed into her window with a slash.
enum CowCommand {

    case moo, dance, sleep, sit, stand, hay, grain, ball, water, come, hide, show, quiet, loud, settings, quit, help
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
        case "grain", "graan", "korrel", "treat", "snoep": return .grain
        case "ball", "bal": return .ball
        case "water", "drink", "drinken", "emmer": return .water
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
        /// The same, in Dutch.
        let dutchSummary: String

        init(command: String, summary: String, dutch: String) {
            self.command = command
            self.summary = summary
            self.dutchSummary = dutch
        }
    }

    /// What an entry does, in the language asked for.
    static func summary(of entry: Entry, dutch: Bool) -> String {
        dutch ? entry.dutchSummary : entry.summary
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
        Entry(command: "/moo", summary: "she moos", dutch: "ze loeit"),
        Entry(command: "/dance", summary: "she dances", dutch: "ze danst"),
        Entry(command: "/sit", summary: "she sits down", dutch: "ze gaat zitten"),
        Entry(command: "/sleep", summary: "she lies down to sleep", dutch: "ze gaat liggen slapen"),
        Entry(command: "/stand", summary: "she gets up again", dutch: "ze staat weer op"),
        Entry(command: "/hay", summary: "drop a bale for her", dutch: "leg een baal hooi voor haar neer"),
        Entry(command: "/grain", summary: "drop a handful of grain she likes better than hay",
              dutch: "leg een handvol graan neer waar ze dol op is"),
        Entry(command: "/ball", summary: "drop a ball for her to nose back",
              dutch: "leg een bal voor haar neer"),
        Entry(command: "/water", summary: "put a bucket of water down for her",
              dutch: "zet een emmer water voor haar neer"),
        Entry(command: "/come", summary: "she trots over to the mouse", dutch: "ze draaft naar de muis"),
        Entry(command: "/quiet", summary: "her mooing off", dutch: "haar geloei uit"),
        Entry(command: "/loud", summary: "her mooing on again", dutch: "haar geloei weer aan"),
        Entry(command: "/hide", summary: "take her off the desktop", dutch: "haal haar van je bureaublad"),
        Entry(command: "/show", summary: "bring her back", dutch: "haal haar terug"),
        Entry(command: "/settings", summary: "open her settings", dutch: "open haar instellingen"),
        Entry(command: "/time", summary: "what time it is", dutch: "hoe laat het is"),
        Entry(command: "/date", summary: "what day it is", dutch: "welke dag het is"),
        Entry(command: "/calc 12 * (3 + 4)", summary: "work out a sum", dutch: "reken een som uit"),
        Entry(command: "/note buy milk", summary: "write something down", dutch: "schrijf iets op"),
        Entry(command: "/notes", summary: "read your notes", dutch: "lees je notities"),
        Entry(command: "/forget 2", summary: "cross off note 2", dutch: "streep notitie 2 door"),
        Entry(command: "/remind 10 min stretch", summary: "a reminder in her bubble",
              dutch: "een herinnering in haar belletje"),
        Entry(command: "/reminders", summary: "what she is still waiting on",
              dutch: "waar ze nog op wacht"),
        Entry(command: "/quit", summary: "quit Cow Pack", dutch: "stop Cow Pack")
    ]

    /// The whole list, for /help.
    static func helpText(dutch: Bool) -> String {
        entries.map { "\($0.command) — \(summary(of: $0, dutch: dutch))" }.joined(separator: "\n")
    }
}
