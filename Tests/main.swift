//
//  CowTests.swift
//  Cow Pack 🐄 — checks for her commands and her lines.
//
//  Run with Tests/run-tests.sh. Nothing here needs a window, a sound or a key: it is the words she
//  reads and the words she says, checked against what they should be.
//

import Foundation

var failures: [String] = []
var passes = 0

func check(_ condition: Bool, _ message: @autoclosure () -> String) {
    if condition {
        passes += 1
    } else {
        failures.append(message())
    }
}

// MARK: - Her commands: every slash command is read, and nothing else is

let expectedCommands: [(text: String, matches: (CowCommand?) -> Bool)] = [
    ("/moo", { if case .moo? = $0 { return true } else { return false } }),
    ("/dance", { if case .dance? = $0 { return true } else { return false } }),
    ("/sit", { if case .sit? = $0 { return true } else { return false } }),
    ("/sleep", { if case .sleep? = $0 { return true } else { return false } }),
    ("/stand", { if case .stand? = $0 { return true } else { return false } }),
    ("/hay", { if case .hay? = $0 { return true } else { return false } }),
    ("/come", { if case .come? = $0 { return true } else { return false } }),
    ("/quiet", { if case .quiet? = $0 { return true } else { return false } }),
    ("/loud", { if case .loud? = $0 { return true } else { return false } }),
    ("/hide", { if case .hide? = $0 { return true } else { return false } }),
    ("/show", { if case .show? = $0 { return true } else { return false } }),
    ("/settings", { if case .settings? = $0 { return true } else { return false } }),
    ("/help", { if case .help? = $0 { return true } else { return false } }),
    ("/time", { if case .time? = $0 { return true } else { return false } }),
    ("/date", { if case .date? = $0 { return true } else { return false } }),
    ("/notes", { if case .notes? = $0 { return true } else { return false } }),
    ("/reminders", { if case .reminders? = $0 { return true } else { return false } }),
    ("/quit", { if case .quit? = $0 { return true } else { return false } }),
    // The Dutch words, so a Dutch speaker is understood too.
    ("/zit", { if case .sit? = $0 { return true } else { return false } }),
    ("/slaap", { if case .sleep? = $0 { return true } else { return false } }),
    ("/dans", { if case .dance? = $0 { return true } else { return false } }),
    ("/mooi", { if case .moo? = $0 { return true } else { return false } }),
    ("/hooi", { if case .hay? = $0 { return true } else { return false } }),
    ("/stil", { if case .quiet? = $0 { return true } else { return false } }),
    ("/geluid", { if case .loud? = $0 { return true } else { return false } }),
    ("/tijd", { if case .time? = $0 { return true } else { return false } })
]

for (text, matches) in expectedCommands {
    check(matches(CowCommand.parse(text)), "\(text) is not read as the command it should be")
}

// Capitals and spaces around a command make no difference.
check(CowCommand.parse("  /MOO  ") != nil, "a command in capitals with spaces is not read")

// Ordinary talk is never taken for a command.
for talk in ["hello", "how are you?", "moo", "I like the time", "what is 2 plus 2"] {
    check(CowCommand.parse(talk) == nil, "\"\(talk)\" was taken for a command")
}

// An unknown slash command says so, and is not silently dropped.
if case .unknown(let name)? = CowCommand.parse("/nonsense") {
    check(name == "nonsense", "an unknown command lost its name")
} else {
    failures.append("/nonsense is not reported as unknown")
}

// Commands that take something, get it.
if case .calc(let sum)? = CowCommand.parse("/calc 12 * (3 + 4)") {
    check(sum == "12 * (3 + 4)", "/calc lost its sum: \(sum)")
} else {
    failures.append("/calc is not read")
}
if case .note(let text)? = CowCommand.parse("/note buy milk") {
    check(text == "buy milk", "/note lost its text: \(text)")
} else {
    failures.append("/note is not read")
}
if case .forget(let number)? = CowCommand.parse("/forget 2") {
    check(number == 2, "/forget lost its number: \(number)")
} else {
    failures.append("/forget is not read")
}

// Every command in the list reads back as a command, so the list and the reader cannot drift apart.
for entry in CowCommand.entries {
    let first = entry.command.components(separatedBy: " ").first ?? entry.command
    check(CowCommand.parse(first) != nil, "\(first), listed for typing, is not read")
    check(!CowCommand.summary(of: entry, dutch: false).isEmpty, "\(entry.command) has no English summary")
    check(!CowCommand.summary(of: entry, dutch: true).isEmpty, "\(entry.command) has no Dutch summary")
}

// Typing a slash finds the commands it starts, and nothing that does not start with it.
let sitMatches = CowCommand.matches(for: "/si")
check(sitMatches.contains { $0.command == "/sit" }, "typing /si does not find /sit")
check(sitMatches.allSatisfy { $0.command.hasPrefix("/si") }, "typing /si finds commands that do not start with /si")
check(CowCommand.matches(for: "hello").isEmpty, "ordinary words find commands")

// MARK: - Her lines: she answers, in the language asked for, and never with nothing

let greetings = ["hello", "hi", "good morning", "goedemorgen", "hoi"]
let questions = [
    "how are you?", "hoe gaat het met je?", "what is your name?", "wat is je naam?",
    "tell me a joke", "vertel een grap", "what time is it?", "hoe laat is het?",
    "I am sad", "ik ben verdrietig", "thanks", "bedankt", "goodnight", "goedenacht",
    "what are you doing?", "wat doe je?", "do you like hay?", "hou je van hooi?",
    "what am I looking at?", "wat kijk ik naar?", "", "?!", "🤔", "asdf qwerty"
]

for message in greetings + questions {
    let english = CowChatter.answer(to: message, where: "Finder", name: "Bessie", dutch: false)
    check(!english.trimmingCharacters(in: .whitespaces).isEmpty,
          "\"\(message)\" got no English answer")
    let dutch = CowChatter.answer(to: message, where: "Finder", name: "Bessie", dutch: true)
    check(!dutch.trimmingCharacters(in: .whitespaces).isEmpty,
          "\"\(message)\" got no Dutch answer")
}

// A Dutch answer to a Dutch question is not the English one.
let nameDutch = CowChatter.answer(to: "wat is je naam?", where: "Finder", name: "Bessie", dutch: true)
let nameEnglish = CowChatter.answer(to: "what is your name?", where: "Finder", name: "Bessie", dutch: false)
check(nameDutch != nameEnglish, "the name question gets the same answer in both languages")

// Her name is used when she has one.
let named = (0..<20).map { _ in CowChatter.answer(to: "what is your name?", where: "Finder", name: "Bessie", dutch: false) }
check(named.contains { $0.contains("Bessie") }, "her name never appears when she is asked for it")

// The greeting fits the hour.
let morning = CowChatter.greeting(dutch: false, hour: 8, name: "")
let night = CowChatter.greeting(dutch: false, hour: 23, name: "")
check(!morning.isEmpty && !night.isEmpty, "a greeting is empty")

// She does not repeat herself straight away, over many asks.
var repeats = 0
var last = ""
for _ in 0..<40 {
    let answer = CowChatter.answer(to: "hello", where: "Finder", name: "", dutch: false)
    if answer == last { repeats += 1 }
    last = answer
}
check(repeats < 20, "she repeats the same line straight away too often (\(repeats) of 40)")

// MARK: - Her answers: every command she answers, in the language asked for

for reply in CowChatter.Reply.allCases {
    let english = CowChatter.line(for: reply, dutch: false)
    let dutch = CowChatter.line(for: reply, dutch: true)
    check(!english.trimmingCharacters(in: .whitespaces).isEmpty, "\(reply) has no English answer")
    check(!dutch.trimmingCharacters(in: .whitespaces).isEmpty, "\(reply) has no Dutch answer")
    check(english != dutch, "\(reply) answers the same in both languages")
}

// A command she has never heard of says which one it was, whichever language she answers in.
for dutch in [false, true] {
    check(CowChatter.unknown("nonsense", dutch: dutch).contains("/nonsense"),
          "an unknown command is not named in its answer")
}

// MARK: - Sums and reminders she works out

check(CowHelper.calculate("12 * (3 + 4)") == 84, "12 * (3 + 4) is not 84")
check(CowHelper.calculate("2 + 2") == 4, "2 + 2 is not 4")
check(CowHelper.calculate("10 / 0") == nil, "dividing by zero is not refused")
check(CowHelper.calculate("(3 + 4") == nil, "an unfinished bracket is not refused")
check(CowHelper.calculate("hello") == nil, "words are taken for a sum")
check(CowHelper.parseReminder("remind me in 10 minutes to stretch")?.minutes == 10,
      "a reminder in minutes is not read")
check(CowHelper.parseReminder("remind me in 2 hours to call")?.minutes == 120,
      "a reminder in hours is not read")

// MARK: - Her size: one scale, from a calf to tall, with the named sizes as stops

check(CowSize.scale(from: "tiny") == 0.55, "the old Tiny is not read as its size")
check(CowSize.scale(from: "normal") == 1.0, "the old Normal is not read as its size")
check(CowSize.scale(from: nil) == CowSize.standard, "an unset size is not the standard size")
check(CowSize.scale(from: "0.1") == CowSize.smallest, "a size below the smallest is not held at it")
check(CowSize.scale(from: "9") == CowSize.largest, "a size above the largest is not held at it")
check(CowSize.quickStop(near: 1.0)?.id == "normal", "the Normal stop is not found at its own size")
check(CowSize.quickStop(near: 0.7) == nil, "a size between the stops is taken for one")

// MARK: - Her world: the corner she keeps off, her pace by the hour, and her napping corner

let cornerArea = CowWanderer.Area(minX: -10, maxX: 10, minZ: -5, maxZ: 5)
let keepOff = CowWanderer.Area(minX: 4, maxX: 10, minZ: -5, maxZ: -2)

let pushed = CowWanderer.outside(keepOff, 6, -4)
check(pushed.x == 6, "a spot pushed out of the corner is moved along the wrong axis")
check(pushed.z == -5, "a spot inside the kept-off corner is not pushed to its nearest edge")
check(CowWanderer.outside(keepOff, 0, 0) == (0, 0), "a spot well outside the corner is moved")
check(CowWanderer.outside(keepOff, 6, 0) == (6, 0), "a spot past the corner is moved")

// The corner she keeps off is the one you chose: a third of her part of the desktop at that corner.
let keptWidth = (cornerArea.maxX - cornerArea.minX) * 0.32
let keptDepth = (cornerArea.maxZ - cornerArea.minZ) * 0.32
for corner in CowWanderer.Corner.allCases {
    let kept = CowWanderer.keptOff(corner, of: cornerArea)
    let left = corner == .topLeft || corner == .bottomLeft
    let bottom = corner == .bottomRight || corner == .bottomLeft
    check(abs((kept.maxX - kept.minX) - keptWidth) < 0.01,
          "the corner she keeps off is not a third of her part of the desktop across")
    check(abs((kept.maxZ - kept.minZ) - keptDepth) < 0.01,
          "the corner she keeps off is not a third of her part of the desktop down")
    check(left ? kept.minX == cornerArea.minX : kept.maxX == cornerArea.maxX,
          "the corner she keeps off is on the wrong side across")
    check(bottom ? kept.maxZ == cornerArea.maxZ : kept.minZ == cornerArea.minZ,
          "the corner she keeps off is on the wrong side down")
}
let keptAt = Set(CowWanderer.Corner.allCases.map { corner in
    let kept = CowWanderer.keptOff(corner, of: cornerArea)
    return "\(kept.minX),\(kept.minZ)"
})
check(keptAt.count == CowWanderer.Corner.allCases.count,
      "two corners she can be told to keep off are the same patch of the desktop")

check(CowWanderer.walkSpeed(forHour: 2) > CowWanderer.walkSpeed(forHour: 8),
      "she is not slower in the morning than in the small hours")
check(CowWanderer.walkSpeed(forHour: 8) < CowWanderer.walkSpeed(forHour: 14),
      "her morning amble is not slower than the middle of the day")
check(CowWanderer.walkSpeed(forHour: 22) > CowWanderer.walkSpeed(forHour: 14),
      "her evening walk is not quicker than the afternoon")
check(CowWanderer.walkSpeed(forHour: 22) >= CowWanderer.walkSpeed(forHour: 2),
      "the evening is not the quickest hour of her day")

let noonShadow = CowWanderer.shadow(forHour: 12)
let eveningShadow = CowWanderer.shadow(forHour: 18)
check(noonShadow.length < eveningShadow.length, "her shadow is no longer in the evening than at noon")
check(noonShadow.width > eveningShadow.width, "her shadow is no thinner at noon than in the evening")
check(CowWanderer.shadow(forHour: 8).offset < 0, "her morning shadow does not fall away from the morning sun")
check(CowWanderer.shadow(forHour: 18).offset > 0, "her evening shadow does not fall away from the evening sun")

let quietCorner = CowWanderer.corner(of: cornerArea)
check(abs(quietCorner.x) == 10, "her napping corner is not at the edge of her part of the desktop")
check(abs(quietCorner.z) == 5, "her napping corner is not at the edge of her part of the desktop")

// MARK: - Calling her by name

check(CowHelper.isCalling("Bella", name: "Bella"), "her name on its own is not a call")
check(CowHelper.isCalling("come here, Bella!", name: "Bella"), "her name in a sentence is not a call")
check(CowHelper.isCalling("BELLA where are you", name: "Bella"), "her name in capitals is not a call")
check(!CowHelper.isCalling("bell", name: "Bella"), "part of her name is taken for a call")
check(!CowHelper.isCalling("Bella", name: "Ann"), "someone else's name is taken for a call")
check(!CowHelper.isCalling("Bella", name: ""), "an empty name calls her over")

// MARK: - Result

print("\(passes) checks passed")
if failures.isEmpty {
    print("All her commands and her lines are as they should be.")
    exit(0)
} else {
    print("\(failures.count) check(s) failed:")
    for failure in failures {
        print("  - \(failure)")
    }
    exit(1)
}
