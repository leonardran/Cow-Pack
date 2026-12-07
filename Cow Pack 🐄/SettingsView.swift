//
//  SettingsView.swift
//  Cow Pack 🐄
//

import SwiftUI

/// The settings page: how big the cow is and what she does on the desktop.
struct SettingsView: View {

    @ObservedObject var settings: SettingsModel

    var body: some View {
        Form {
            Section("Cow") {
                TextField("Name", text: $settings.name)
                Picker("Size", selection: $settings.sizeID) {
                    ForEach(CowSize.all, id: \.id) { size in
                        Text(size.title).tag(size.id)
                    }
                }
                Picker("Model", selection: $settings.modelID) {
                    ForEach(CowVariant.all, id: \.id) { variant in
                        Text(variant.title).tag(variant.id)
                    }
                }
                Picker("Language", selection: $settings.language) {
                    ForEach(CowSettings.Language.allCases, id: \.rawValue) { language in
                        Text(language.title).tag(language.rawValue)
                    }
                }
                Toggle("Shadow under her", isOn: $settings.shadowEnabled)
                Toggle("Let her talk", isOn: $settings.talkingEnabled)
            }

            Section("Model") {
                Picker("Turn it", selection: $settings.modelTurn) {
                    Text("0°").tag(0)
                    Text("90°").tag(90)
                    Text("180°").tag(180)
                    Text("270°").tag(270)
                }
                Picker("Extra size", selection: $settings.modelScale) {
                    Text("Half").tag(0.5)
                    Text("Smaller").tag(0.75)
                    Text("As exported").tag(1.0)
                    Text("Bigger").tag(1.5)
                    Text("Twice").tag(2.0)
                    Text("Triple").tag(3.0)
                }
            }

            Section("Sound") {
                Toggle("Moo now and then", isOn: $settings.mooEnabled)
                Toggle("More than one moo", isOn: $settings.extraVoices)
                Toggle("Loud bass-boosted moo", isOn: $settings.loudMoo)
                Text("Her moo is made on the Mac, so there is no sound file.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text("The cow wanders across the desktop on stepping legs, and rests on the desktop when she is not walking. Clicks pass through everything except the cow.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("Cow Pack © Léonard Rancourt")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 400)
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
        language = store.language
        talkingEnabled = store.talkingEnabled
        modelID = store.modelID
        extraVoices = store.extraVoices
        loudMoo = store.loudMoo
    }
}
