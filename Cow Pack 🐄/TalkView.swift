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
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(talk.lines) { line in
                            Text(line.text)
                                .textSelection(.enabled)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(line.fromHer ? AnyShapeStyle(.quaternary)
                                                         : AnyShapeStyle(Color.accentColor.opacity(0.22)),
                                            in: RoundedRectangle(cornerRadius: 12))
                                .frame(maxWidth: .infinity, alignment: line.fromHer ? .leading : .trailing)
                                .id(line.id)
                        }
                    }
                    .padding(14)
                }
                .onChange(of: talk.lines.count) {
                    if let last = talk.lines.last?.id {
                        withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                    }
                }
            }

            Divider()

            if talk.showsCommands {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(CowCommand.entries) { entry in
                        Button {
                            talk.draft = entry.command
                        } label: {
                            HStack(spacing: 8) {
                                Text(entry.command)
                                    .font(.system(.callout, design: .monospaced))
                                    .frame(width: 74, alignment: .leading)
                                Text(entry.summary)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                Divider()
            }

            HStack(spacing: 8) {
                TextField("Say something to her, or type /help…", text: $talk.draft)
                    .textFieldStyle(.roundedBorder)
                    .focused($typing)
                    .onSubmit { talk.send() }
                Button("Send") { talk.send() }
                    .disabled(!talk.canSend)
            }
            .padding(12)
        }
        .frame(width: 400, height: 440)
        .onAppear { typing = true }
    }
}

/// SwiftUI's view of the conversation, and the way her words reach the desktop bubble.
final class TalkModel: ObservableObject {

    @Published var draft = ""
    @Published private(set) var lines: [CowTalk.Line] = []

    /// Where her words are put: a bubble over her head on the desktop.
    var onSay: ((String) -> Void)?
    /// Does what was asked of her, and says what happened.
    var onCommand: ((CowCommand) -> String)?
    /// Says what a command did, whatever her talking setting is: you asked her to do it.
    var onCommandSaid: ((String) -> Void)?
    /// Sets a reminder asked for in a sentence, and says so.
    var onReminder: ((Double, String) -> String)?

    private let brain: CowTalk
    private let name: () -> String

    init(brain: CowTalk, name: @escaping () -> String) {
        self.brain = brain
        self.name = name
        lines = [CowTalk.Line(fromHer: true, text: "Moo. Say something and I'll answer.")]
    }

    /// True while a slash is being typed, when every command is listed for you.
    var showsCommands: Bool {
        draft.trimmingCharacters(in: .whitespaces).hasPrefix("/")
    }

    var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func send() {
        send(draft)
    }

    func send(_ message: String) {
        let message = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }

        draft = ""
        lines.append(CowTalk.Line(fromHer: false, text: message))

        // A reminder sentence is set on the spot, and a command is done rather than answered.
        if let reminder = CowHelper.parseReminder(message), CowCommand.parse(message) == nil {
            let said = onReminder?(reminder.minutes, reminder.text) ?? "I can't set that just now."
            lines.append(CowTalk.Line(fromHer: true, text: said))
            onSay?(said)
            return
        }

        if let command = CowCommand.parse(message) {
            let said = onCommand?(command) ?? "I don't know that one. Try /help."
            lines.append(CowTalk.Line(fromHer: true, text: said))
            onCommandSaid?(said)
            return
        }

        let said = brain.reply(to: message, name: name())
        lines.append(CowTalk.Line(fromHer: true, text: said))
        onSay?(said)
    }
}
