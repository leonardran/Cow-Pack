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
/// Every word follows the language chosen for her, so the page reads in that language too.
struct SettingsView: View {

    @ObservedObject var settings: SettingsModel

    /// True when the page should be written in Dutch.
    private var dutch: Bool {
        CowStrings.isDutch(CowSettings.Language(rawValue: settings.language) ?? .automatic)
    }

    private func word(_ key: CowStrings.Key) -> String {
        CowStrings.text(key, dutch: dutch)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header

                FarmCard(title: word(.cardAbout)) {
                    FarmRow(label: word(.nameLabel)) {
                        TextField(word(.namePlaceholder), text: $settings.name)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 200)
                    }
                    FarmRow(label: word(.sizeLabel)) {
                        HStack(spacing: 8) {
                            Slider(value: Binding(get: { settings.sizeDraft ?? settings.sizeScale },
                                                  set: { settings.sizeDraft = $0 }),
                                   in: CowSize.smallest...CowSize.largest,
                                   onEditingChanged: { editing in
                                       guard !editing, let size = settings.sizeDraft else { return }
                                       settings.sizeScale = size
                                       settings.sizeDraft = nil
                                   })
                                .frame(width: 168)
                            // The quick stops, in a menu, so five names never wrap across the row.
                            Menu {
                                ForEach(CowSize.all, id: \.id) { stop in
                                    Button(CowStrings.sizeTitle(stop, dutch: dutch)) {
                                        settings.sizeScale = stop.scale
                                        settings.sizeDraft = nil
                                    }
                                }
                            } label: {
                                Text(CowSize.label(for: settings.sizeDraft ?? settings.sizeScale))
                                    .font(.system(.caption, design: .rounded).monospacedDigit())
                                    .foregroundStyle(Farm.barn)
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                            .help(word(.sizeLabel))
                        }
                    }
                    FarmRow(label: word(.lookLabel)) {
                        Picker("", selection: $settings.modelID) {
                            ForEach(CowVariant.all, id: \.id) { variant in
                                Text(CowStrings.lookTitle(variant, dutch: dutch)).tag(variant.id)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                    FarmRow(label: word(.languageLabel)) {
                        Picker("", selection: $settings.language) {
                            ForEach(CowSettings.Language.allCases, id: \.rawValue) { language in
                                Text(CowStrings.languageTitle(language, dutch: dutch)).tag(language.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                }

                FarmCard(title: word(.cardFarm)) {
                    Toggle(word(.shadowLabel), isOn: $settings.shadowEnabled)
                        .tint(Farm.grass)
                    Toggle(word(.calfLabel), isOn: $settings.calfEnabled)
                        .tint(Farm.grass)
                    Toggle(word(.talkLabel), isOn: $settings.talkingEnabled)
                        .tint(Farm.grass)
                    Toggle(word(.voiceLabel), isOn: $settings.voiceEnabled)
                        .tint(Farm.grass)
                    Toggle(word(.keepOffLabel), isOn: $settings.keepOffCorner)
                        .tint(Farm.grass)
                    FarmRow(label: word(.keepOffWhereLabel)) {
                        Picker("", selection: $settings.keepOffWhere) {
                            ForEach(CowWanderer.Corner.allCases, id: \.self) { corner in
                                Text(word(key(for: corner))).tag(corner.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                        .disabled(!settings.keepOffCorner)
                    }
                    Toggle(word(.rememberSpotLabel), isOn: $settings.rememberSpot)
                        .tint(Farm.grass)
                    Toggle(word(.followPointerLabel), isOn: $settings.followPointer)
                        .tint(Farm.grass)
                    FarmRow(label: word(.namePlateLabel)) {
                        Picker("", selection: $settings.namePlate) {
                            Text(word(.plateAbove)).tag(NamePlate.Place.above.rawValue)
                            Text(word(.plateCollar)).tag(NamePlate.Place.collar.rawValue)
                            Text(word(.plateOff)).tag(NamePlate.Place.off.rawValue)
                        }
                        .labelsHidden()
                    }
                    FarmRow(label: word(.plateColourLabel)) {
                        Picker("", selection: $settings.namePlateColour) {
                            ForEach(NamePlate.Colour.allCases, id: \.self) { colour in
                                Text(word(colour.key)).tag(colour.rawValue)
                            }
                        }
                        .labelsHidden()
                        .disabled(settings.namePlate == NamePlate.Place.off.rawValue)
                    }
                }

                FarmCard(title: word(.cardLooks)) {
                    FarmRow(label: word(.turnLabel)) {
                        Picker("", selection: $settings.modelTurn) {
                            Text(word(.facingFront)).tag(0)
                            Text(word(.quarterTurn)).tag(90)
                            Text(word(.turnedRound)).tag(180)
                            Text(word(.threeQuarters)).tag(270)
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                    FarmRow(label: word(.herSizeLabel)) {
                        Picker("", selection: $settings.modelScale) {
                            Text(word(.half)).tag(0.5)
                            Text(word(.smaller)).tag(0.75)
                            Text(word(.asExported)).tag(1.0)
                            Text(word(.bigger)).tag(1.5)
                            Text(word(.twice)).tag(2.0)
                            Text(word(.triple)).tag(3.0)
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                }

                FarmCard(title: word(.cardMoo)) {
                    FarmRow(label: word(.mooStyleLabel)) {
                        Picker("", selection: $settings.mooStyle) {
                            ForEach(MooStyle.allCases, id: \.rawValue) { style in
                                Text(CowStrings.mooStyleTitle(style, dutch: dutch)).tag(style.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 200)
                    }
                    Toggle(word(.mooNowAndThen), isOn: $settings.mooEnabled)
                        .tint(Farm.grass)
                    Toggle(word(.differentMoo), isOn: $settings.extraVoices)
                        .tint(Farm.grass)
                    Toggle(word(.loudMoo), isOn: $settings.loudMoo)
                        .tint(Farm.grass)
                    Text(word(.mooNote))
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                FarmCard(title: word(.cardNote)) {
                    Text(word(.aboutHer))
                        .font(.system(.callout, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text(word(.copyright))
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(Farm.wood)
                }
            }
            .padding(16)
        }
        .background(Farm.hay.opacity(0.18))
        .frame(width: 460, height: 520)
    }

    /// The settings page's own word for one of the corners she keeps off.
    private func key(for corner: CowWanderer.Corner) -> CowStrings.Key {
        switch corner {
        case .topLeft: return .cornerTopLeft
        case .topRight: return .cornerTopRight
        case .bottomLeft: return .cornerBottomLeft
        case .bottomRight: return .cornerBottomRight
        }
    }

    /// A wooden sign across the top, with her name on it.
    private var header: some View {
        HStack(spacing: 10) {
            Text("🐄")
                .font(.system(size: 30))
            VStack(alignment: .leading, spacing: 2) {
                Text(settings.name.trimmingCharacters(in: .whitespaces).isEmpty
                     ? word(.yourCow) : settings.name)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                Text(word(.settingsSubtitle))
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
    @Published var sizeScale: CGFloat { didSet { store.sizeScale = sizeScale } }
    /// Her size while the slider is being dragged, so the model is rebuilt when it is let go of
    /// rather than once for every point the thumb passes over.
    @Published var sizeDraft: CGFloat?
    @Published var mooEnabled: Bool { didSet { store.mooEnabled = mooEnabled } }
    @Published var modelTurn: Int { didSet { store.modelTurn = modelTurn } }
    @Published var modelScale: Double { didSet { store.modelScale = modelScale } }
    @Published var shadowEnabled: Bool { didSet { store.shadowEnabled = shadowEnabled } }
    @Published var calfEnabled: Bool { didSet { store.calfEnabled = calfEnabled } }
    @Published var voiceEnabled: Bool { didSet { store.voiceEnabled = voiceEnabled } }
    @Published var keepOffCorner: Bool { didSet { store.keepOffCorner = keepOffCorner } }
    @Published var keepOffWhere: String { didSet { store.keepOffWhere = keepOffWhere } }
    @Published var rememberSpot: Bool { didSet { store.rememberSpot = rememberSpot } }
    @Published var followPointer: Bool { didSet { store.followPointer = followPointer } }
    @Published var namePlate: String { didSet { store.namePlate = namePlate } }
    @Published var namePlateColour: String { didSet { store.namePlateColour = namePlateColour } }
    @Published var language: String { didSet { store.language = language } }
    @Published var talkingEnabled: Bool { didSet { store.talkingEnabled = talkingEnabled } }
    @Published var modelID: String { didSet { store.modelID = modelID } }
    @Published var extraVoices: Bool { didSet { store.extraVoices = extraVoices } }
    @Published var loudMoo: Bool { didSet { store.loudMoo = loudMoo } }
    @Published var mooStyle: String { didSet { store.mooStyle = mooStyle } }

    private let store: CowSettings

    init(store: CowSettings) {
        self.store = store
        name = store.name
        sizeScale = store.sizeScale
        mooEnabled = store.mooEnabled
        modelTurn = store.modelTurn
        modelScale = store.modelScale
        shadowEnabled = store.shadowEnabled
        calfEnabled = store.calfEnabled
        voiceEnabled = store.voiceEnabled
        keepOffCorner = store.keepOffCorner
        keepOffWhere = store.keepOffWhere
        rememberSpot = store.rememberSpot
        followPointer = store.followPointer
        namePlate = store.namePlate
        namePlateColour = store.namePlateColour
        language = store.language
        talkingEnabled = store.talkingEnabled
        modelID = store.modelID
        extraVoices = store.extraVoices
        loudMoo = store.loudMoo
        mooStyle = store.mooStyle
    }

    /// Picks up changes made from the menu bar.
    func refresh() {
        name = store.name
        sizeScale = store.sizeScale
        mooEnabled = store.mooEnabled
        modelTurn = store.modelTurn
        modelScale = store.modelScale
        shadowEnabled = store.shadowEnabled
        calfEnabled = store.calfEnabled
        voiceEnabled = store.voiceEnabled
        keepOffCorner = store.keepOffCorner
        keepOffWhere = store.keepOffWhere
        rememberSpot = store.rememberSpot
        followPointer = store.followPointer
        namePlate = store.namePlate
        namePlateColour = store.namePlateColour
        language = store.language
        talkingEnabled = store.talkingEnabled
        modelID = store.modelID
        extraVoices = store.extraVoices
        loudMoo = store.loudMoo
        mooStyle = store.mooStyle
    }
}
