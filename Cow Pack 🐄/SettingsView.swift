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

            Section("Sound") {
                Toggle("Moo now and then", isOn: $settings.mooEnabled)
                Text("Moo: “Mudchute cow 1” by Secretlondon, CC BY-SA 3.0, via Wikimedia Commons.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text("Classic and Minecraft are built in, with every leg animated. “Cow” is cut into legs on load, so it steps too; the other two downloads are single meshes whose legs cannot be separated without tearing them, so they move as a whole. Everything but the cow itself is click-through, so grass never gets in the way.")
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

    private let store: CowSettings

    init(store: CowSettings) {
        self.store = store
        variantID = store.variantID
        sizeID = store.sizeID
        grassID = store.grassID
        grazingGrass = store.grazingGrass
        wildGrass = store.wildGrass
        mooEnabled = store.mooEnabled
    }

    /// Picks up changes made from the menu bar.
    func refresh() {
        variantID = store.variantID
        sizeID = store.sizeID
        grassID = store.grassID
        grazingGrass = store.grazingGrass
        wildGrass = store.wildGrass
        mooEnabled = store.mooEnabled
    }
}
