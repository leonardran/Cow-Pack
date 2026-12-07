//
//  SettingsView.swift
//  Cow Pack 🐄
//

import SwiftUI

/// The farm palette the settings and the chat window share: barn red, hay, cream and wood.
enum Farm {
    static let barn = Color(red: 0.55, green: 0.19, blue: 0.16)
    static let hay = Color(red: 0.93, green: 0.79, blue: 0.42)
    static let cream = Color(red: 0.98, green: 0.96, blue: 0.89)
    static let wood = Color(red: 0.42, green: 0.31, blue: 0.20)
    static let grass = Color(red: 0.36, green: 0.52, blue: 0.27)
}

/// A rounded, cream card with a warm heading, the way a farm sign is laid out.
struct FarmCard<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Farm.barn)
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Farm.cream, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Farm.wood.opacity(0.25), lineWidth: 1))
    }
}

/// A label on the left and the control on the right, with a soft hay-coloured tint.
struct FarmRow<Control: View>: View {
    let label: String
    @ViewBuilder var control: Control

    var body: some View {
        HStack {
            Text(label)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(Farm.wood)
            Spacer(minLength: 12)
            control
                .tint(Farm.grass)
        }
    }
}

/// The settings page: how big she is, what she wears, how she talks and sounds, in a farm look.
struct SettingsView: View {

    @ObservedObject var settings: SettingsModel

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header

                FarmCard(title: "About her") {
                    FarmRow(label: "Name") {
                        TextField("Give her a name", text: $settings.name)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 200)
                    }
                    FarmRow(label: "Size") {
                        Picker("", selection: $settings.sizeID) {
                            ForEach(CowSize.all, id: \.id) { size in
                                Text(size.title).tag(size.id)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                    FarmRow(label: "Look") {
                        Picker("", selection: $settings.modelID) {
                            ForEach(CowVariant.all, id: \.id) { variant in
                                Text(variant.title).tag(variant.id)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                    FarmRow(label: "Language") {
                        Picker("", selection: $settings.language) {
                            ForEach(CowSettings.Language.allCases, id: \.rawValue) { language in
                                Text(language.title).tag(language.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                }

                FarmCard(title: "Around the farm") {
                    Toggle("A shadow under her", isOn: $settings.shadowEnabled)
                        .tint(Farm.grass)
                    Toggle("A calf follows her about", isOn: $settings.calfEnabled)
                        .tint(Farm.grass)
                    Toggle("She may talk to you", isOn: $settings.talkingEnabled)
                        .tint(Farm.grass)
                }

                FarmCard(title: "How she looks") {
                    FarmRow(label: "Turn her") {
                        Picker("", selection: $settings.modelTurn) {
                            Text("Facing front").tag(0)
                            Text("A quarter turn").tag(90)
                            Text("Turned round").tag(180)
                            Text("Three quarters").tag(270)
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                    FarmRow(label: "Her size") {
                        Picker("", selection: $settings.modelScale) {
                            Text("Half").tag(0.5)
                            Text("Smaller").tag(0.75)
                            Text("As exported").tag(1.0)
                            Text("Bigger").tag(1.5)
                            Text("Twice").tag(2.0)
                            Text("Triple").tag(3.0)
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                }

                FarmCard(title: "Her moo") {
                    Toggle("Moo now and then", isOn: $settings.mooEnabled)
                        .tint(Farm.grass)
                    Toggle("Sometimes a different moo", isOn: $settings.extraVoices)
                        .tint(Farm.grass)
                    Toggle("A loud, deep moo", isOn: $settings.loudMoo)
                        .tint(Farm.grass)
                    Text("Her moo is made on the Mac, so there is no sound file to go missing.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                FarmCard(title: "A little about her") {
                    Text("She wanders across the desktop on her own legs, and rests where she likes. Clicks pass straight through everything except her.")
                        .font(.system(.callout, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text("Cow Pack © Léonard Rancourt")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(Farm.wood)
                }
            }
            .padding(16)
        }
        .background(Farm.hay.opacity(0.18))
        .frame(width: 460, height: 520)
    }

    /// A wooden sign across the top, with her name on it.
    private var header: some View {
        HStack(spacing: 10) {
            Text("🐄")
                .font(.system(size: 30))
            VStack(alignment: .leading, spacing: 2) {
                Text(settings.name.trimmingCharacters(in: .whitespaces).isEmpty
                     ? "Your cow" : settings.name)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                Text("Settings on the farm")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(Farm.hay)
            }
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Farm.wood, in: RoundedRectangle(cornerRadius: 14))
    }
}

/// SwiftUI's view of the saved settings.
final class SettingsModel: ObservableObject {
    @Published var name: String { didSet { store.name = name } }
    @Published var sizeID: String { didSet { store.sizeID = sizeID } }
    @Published var mooEnabled: Bool { didSet { store.mooEnabled = mooEnabled } }
    @Published var modelTurn: Int { didSet { store.modelTurn = modelTurn } }
    @Published var modelScale: Double { didSet { store.modelScale = modelScale } }
    @Published var shadowEnabled: Bool { didSet { store.shadowEnabled = shadowEnabled } }
    @Published var calfEnabled: Bool { didSet { store.calfEnabled = calfEnabled } }
    @Published var language: String { didSet { store.language = language } }
    @Published var talkingEnabled: Bool { didSet { store.talkingEnabled = talkingEnabled } }
    @Published var modelID: String { didSet { store.modelID = modelID } }
    @Published var extraVoices: Bool { didSet { store.extraVoices = extraVoices } }
    @Published var loudMoo: Bool { didSet { store.loudMoo = loudMoo } }

    private let store: CowSettings

    init(store: CowSettings) {
        self.store = store
        name = store.name
        sizeID = store.sizeID
        mooEnabled = store.mooEnabled
        modelTurn = store.modelTurn
        modelScale = store.modelScale
        shadowEnabled = store.shadowEnabled
        calfEnabled = store.calfEnabled
        language = store.language
        talkingEnabled = store.talkingEnabled
        modelID = store.modelID
        extraVoices = store.extraVoices
        loudMoo = store.loudMoo
    }

    /// Picks up changes made from the menu bar.
    func refresh() {
        name = store.name
        sizeID = store.sizeID
        mooEnabled = store.mooEnabled
        modelTurn = store.modelTurn
        modelScale = store.modelScale
        shadowEnabled = store.shadowEnabled
        calfEnabled = store.calfEnabled
        language = store.language
        talkingEnabled = store.talkingEnabled
        modelID = store.modelID
        extraVoices = store.extraVoices
        loudMoo = store.loudMoo
    }
}
