//
//  TalkView.swift
//  Cow Pack 🐄
//

import SwiftUI

/// The little window you talk to her in: the conversation, and a field to say something back.
struct TalkView: View {

    @ObservedObject var talk: TalkModel
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 0) {
            // The barn: a wooden sign on top, then the conversation on cream.
            HStack(spacing: 8) {
                Text("🐄")
                    .font(.system(size: 20))
                Text(talk.word(.chatHeader))
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Farm.wood)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(talk.lines) { line in
                            bubble(for: line)
                                .id(line.id)
                        }
                    }
                    .padding(14)
                }
                .background(Farm.cream)
                .onChange(of: talk.lines.count) {
                    if let last = talk.lines.last?.id {
                        withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                    }
                }
            }

            if talk.showsCommands {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: "ellipsis.bubble")
                            .foregroundStyle(Farm.barn)
                        Text(talk.thinkingLine)
                            .font(.system(.callout, design: .rounded).weight(.semibold))
                            .foregroundStyle(Farm.barn)
                    }
                    .padding(.bottom, 2)

                    ForEach(talk.matchingCommands) { entry in
                        let isFirst = entry.id == talk.matchingCommands.first?.id
                        Button {
                            talk.draft = entry.command
                        } label: {
                            HStack(spacing: 8) {
                                Text(entry.command)
                                    .font(.system(.callout, design: .monospaced).weight(.semibold))
                                    .foregroundStyle(isFirst ? Color.white : Farm.barn)
                                    .frame(width: 84, alignment: .leading)
                                Text(CowCommand.summary(of: entry, dutch: talk.isDutch))
                                    .font(.system(.callout, design: .rounded))
                                    .foregroundStyle(isFirst ? Color.white.opacity(0.9) : Farm.wood)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isFirst ? Farm.barn : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Farm.hay.opacity(0.25))
            }

            // The feed trough: where you type to her.
            HStack(spacing: 8) {
                TextField(talk.word(.chatPlaceholder), text: $talk.draft)
                    .textFieldStyle(.roundedBorder)
                    .focused($typing)
                    .onSubmit { talk.send() }
                Button {
                    talk.send()
                } label: {
                    Text(talk.word(.send))
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .background(talk.canSend ? Farm.barn : Farm.wood.opacity(0.4),
                                    in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(!talk.canSend)
            }
            .padding(12)
            .background(Farm.cream)
        }
        .frame(width: 400, height: 460)
        .background(Farm.cream)
        .onAppear { typing = true }
    }

    /// Her words come in a cream speech bubble with a barn-red edge; yours in hay.
    @ViewBuilder
    private func bubble(for line: CowTalk.Line) -> some View {
        let fill = line.fromHer ? Color.white : Farm.hay.opacity(0.45)
        HStack {
            if !line.fromHer { Spacer(minLength: 40) }
            Text(line.text)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(Farm.wood)
                .textSelection(.enabled)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(fill, in: RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(line.fromHer ? Farm.barn.opacity(0.35) : Farm.wood.opacity(0.2), lineWidth: 1)
                )
            if line.fromHer { Spacer(minLength: 40) }
        }
    }
}

/// SwiftUI's view of the conversation, and the way her words reach the desktop bubble.
final class TalkModel: ObservableObject {

    @Published var draft = ""
    @Published private(set) var lines: [CowTalk.Line] = []
    /// Bumped when something outside the conversation changes how the window should read, such as
    /// her language, so the window is redrawn.
    @Published private(set) var revision = 0

    /// Where her words are put: a bubble over her head on the desktop.
    var onSay: ((String) -> Void)?
    /// Does what was asked of her, and says what happened.
    var onCommand: ((CowCommand) -> String)?
    /// Says what a command did, whatever her talking setting is: you asked her to do it.
    var onCommandSaid: ((String) -> Void)?
    /// Sets a reminder asked for in a sentence, and says so.
    var onReminder: ((Double, String) -> String)?
    /// Saying her name in her window is a call: she comes over without being asked to.
    var onCalled: (() -> Void)?

    private let brain: CowTalk
    private let name: () -> String
    private let dutchSpoken: () -> Bool

    init(brain: CowTalk, name: @escaping () -> String, dutch: @escaping () -> Bool = { false }) {
        self.brain = brain
        self.name = name
        self.dutchSpoken = dutch
        lines = [CowTalk.Line(fromHer: true,
                              text: dutch()
                                  ? "Moe. Zeg iets en ik antwoord."
                                  : "Moo. Say something and I'll answer.")]
    }

    /// Redraws the window for a change made outside it.
    func refresh() {
        revision += 1
    }

    /// True when her window should be written in Dutch.
    var isDutch: Bool { dutchSpoken() }

    /// The window's own words, in the language chosen for her.
    func word(_ key: CowStrings.Key) -> String {
        CowStrings.text(key, dutch: dutchSpoken())
    }

    /// True while a slash is being typed, when every command is listed for you.
    var showsCommands: Bool {
        draft.trimmingCharacters(in: .whitespaces).hasPrefix("/")
    }

    /// The commands that match what is typed so far; the first is what Return will do.
    var matchingCommands: [CowCommand.Entry] {
        CowCommand.matches(for: draft)
    }

    /// What she is doing while the slash command is being typed, so you can see it is understood.
    var thinkingLine: String {
        let typed = draft.trimmingCharacters(in: .whitespaces)
        guard let first = matchingCommands.first else {
            return word(.thinkingNone)
        }
        let name = first.command.components(separatedBy: " ").first ?? ""
        let summary = CowCommand.summary(of: first, dutch: dutchSpoken())
        if typed == name {
            return String(format: word(.thinkingExact), summary)
        }
        return String(format: word(.thinkingPartial), name)
    }

    var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// True when what you typed is calling her: her name, anywhere in the sentence.
    static func isCalling(_ message: String, name: String) -> Bool {
        CowHelper.isCalling(message, name: name)
    }

    func send() {
        send(draft)
    }

    func send(_ message: String) {
        let message = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }

        draft = ""
        lines.append(CowTalk.Line(fromHer: false, text: message))

        // Saying her name is a call, wherever it comes in the sentence.
        if Self.isCalling(message, name: name()) {
            onCalled?()
        }

        // A reminder sentence is set on the spot, and a command is done rather than answered.
        if let reminder = CowHelper.parseReminder(message), CowCommand.parse(message) == nil {
            let said = onReminder?(reminder.minutes, reminder.text)
                ?? CowChatter.line(for: .reminderRefused, dutch: dutchSpoken())
            lines.append(CowTalk.Line(fromHer: true, text: said))
            onSay?(said)
            return
        }

        if let command = CowCommand.parse(message) {
            let said = onCommand?(command)
                ?? CowChatter.line(for: .commandRefused, dutch: dutchSpoken())
            lines.append(CowTalk.Line(fromHer: true, text: said))
            onCommandSaid?(said)
            return
        }

        let said = brain.reply(to: message, name: name())
        lines.append(CowTalk.Line(fromHer: true, text: said))
        onSay?(said)
    }
}
