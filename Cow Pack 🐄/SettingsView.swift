//
//  SettingsView.swift
//  Cow Pack 🐄
//

import SwiftUI

/// The settings page: which cow, how big, and what grass grows around it.
struct SettingsView: View {

    @ObservedObject var settings: SettingsModel

    var body: some View {
        Form {
            Section("Cow") {
                Picker("Model", selection: $settings.variantID) {
                    ForEach(CowVariant.all, id: \.id) { variant in
                        Text(variant.title).tag(variant.id)
                    }
                }
                Picker("Size", selection: $settings.sizeID) {
                    ForEach(CowSize.all, id: \.id) { size in
                        Text(size.title).tag(size.id)
                    }
                }
            }

            Section("Grass") {
                Picker("Grass", selection: $settings.grassID) {
                    Text("Match the cow").tag("auto")
                    Text("None").tag("none")
                    ForEach(GrassVariant.all, id: \.id) { grass in
                        Text(grass.title).tag(grass.id)
                    }
                }
                Toggle("A tuft under the muzzle while it grazes", isOn: $settings.grazingGrass)
                Toggle("Wild grass on the desktop now and then", isOn: $settings.wildGrass)
            }

            Section("Downloaded model") {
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
                Text("Moo: “Mudchute cow 1” by Secretlondon, CC BY-SA 3.0, via Wikimedia Commons.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text("The built-in Classic and Minecraft cows step with every leg. The downloaded models are single meshes — their legs cannot be moved without coming away from the body — so they walk as a whole, with the walk rhythm, the lean into turns and the idle poses. Everything but the cow itself is click-through, so grass never gets in the way.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 400)
    }
}

/// SwiftUI's view of the saved settings.
final class SettingsModel: ObservableObject {
    @Published var variantID: String { didSet { store.variantID = variantID } }
    @Published var sizeID: String { didSet { store.sizeID = sizeID } }
    @Published var grassID: String { didSet { store.grassID = grassID } }
    @Published var grazingGrass: Bool { didSet { store.grazingGrass = grazingGrass } }
    @Published var wildGrass: Bool { didSet { store.wildGrass = wildGrass } }
    @Published var mooEnabled: Bool { didSet { store.mooEnabled = mooEnabled } }
    @Published var modelTurn: Int { didSet { store.modelTurn = modelTurn } }
    @Published var modelScale: Double { didSet { store.modelScale = modelScale } }

    private let store: CowSettings

    init(store: CowSettings) {
        self.store = store
        variantID = store.variantID
        sizeID = store.sizeID
        grassID = store.grassID
        grazingGrass = store.grazingGrass
        wildGrass = store.wildGrass
        mooEnabled = store.mooEnabled
        modelTurn = store.modelTurn
        modelScale = store.modelScale
    }

    /// Picks up changes made from the menu bar.
    func refresh() {
        variantID = store.variantID
        sizeID = store.sizeID
        grassID = store.grassID
        grazingGrass = store.grazingGrass
        wildGrass = store.wildGrass
        mooEnabled = store.mooEnabled
        modelTurn = store.modelTurn
        modelScale = store.modelScale
    }
}
