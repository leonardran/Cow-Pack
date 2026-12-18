//
//  CowSettings.swift
//  Cow Pack 🐄
//

import Foundation

/// Everything the cow can be told to be, in one place, saved between launches.
final class CowSettings {

    /// Called whenever something changes, so the desktop cow can follow along immediately.
    var onChange: (() -> Void)?

    /// Which language she answers in.
    enum Language: String, CaseIterable {
        case automatic, english, dutch

        var title: String {
            switch self {
            case .automatic: return "As I write"
            case .english: return "English"
            case .dutch: return "Nederlands"
            }
        }

        /// True or false once a language has been chosen; nil when she should follow the person.
        var isDutch: Bool? {
            switch self {
            case .automatic: return nil
            case .english: return false
            case .dutch: return true
            }
        }
    }

    private enum Key {
        static let size = "cowSize"
        static let name = "cowName"
        static let mooEnabled = "mooEnabled"
        static let modelTurn = "modelTurn"
        static let modelScale = "modelScale"
        static let shadow = "shadowEnabled"
        static let language = "cowLanguage"
        static let talking = "talkingEnabled"
        static let model = "cowModel"
        static let extraVoices = "extraVoices"
        static let loudMoo = "loudMoo"
        static let mooStyle = "mooStyle"
        static let calf = "calfEnabled"
        static let voice = "voiceEnabled"
        static let keepOffCorner = "keepOffCorner"
        static let keepOffWhere = "keepOffWhere"
        static let rememberSpot = "rememberSpot"
        static let followPointer = "followPointer"
        static let namePlate = "namePlate"
        static let namePlateColour = "namePlateColour"
    }

    private let defaults: UserDefaults

    /// How big she is, as a number from calf to tall: the slider on the settings page sets it.
    var sizeScale: CGFloat {
        didSet {
            let clamped = min(CowSize.largest, max(CowSize.smallest, sizeScale))
            guard clamped == sizeScale else { sizeScale = clamped; return }
            guard sizeScale != oldValue else { return }
            save(Double(sizeScale), Key.size)
            onChange?()
        }
    }

    /// What she is called; an empty name leaves her without a name plate.
    var name: String {
        didSet { guard name != oldValue else { return }; save(name, Key.name); onChange?() }
    }

    /// How far to turn the cow model, in degrees, for exports that face the wrong way.
    var modelTurn: Int {
        didSet { guard modelTurn != oldValue else { return }; save(modelTurn, Key.modelTurn); onChange?() }
    }

    /// An extra size for the cow model, on top of the cow's own size.
    var modelScale: Double {
        didSet { guard modelScale != oldValue else { return }; save(modelScale, Key.modelScale); onChange?() }
    }

    /// Whether she may moo at all.
    var mooEnabled: Bool {
        didSet { guard mooEnabled != oldValue else { return }; save(mooEnabled, Key.mooEnabled); onChange?() }
    }

    /// Which model she is drawn with.
    var modelID: String {
        didSet { guard modelID != oldValue else { return }; save(modelID, Key.model); onChange?() }
    }

    /// Whether she has more than one moo: a deep one and a calf's as well as her own.
    var extraVoices: Bool {
        didSet { guard extraVoices != oldValue else { return }; save(extraVoices, Key.extraVoices); onChange?() }
    }

    /// The very loud, bass-boosted moo. It is startling, so it is off until it is asked for.
    var loudMoo: Bool {
        didSet { guard loudMoo != oldValue else { return }; save(loudMoo, Key.loudMoo); onChange?() }
    }

    /// Which kind of moo she has: a real one, or a funny one.
    var mooStyle: String {
        didSet { guard mooStyle != oldValue else { return }; save(mooStyle, Key.mooStyle); onChange?() }
    }

    /// Whether she keeps off one corner of the desktop, so it is never covered.
    var keepOffCorner: Bool {
        didSet { guard keepOffCorner != oldValue else { return }; save(keepOffCorner, Key.keepOffCorner); onChange?() }
    }

    /// Which corner that is, as one of `CowWanderer.Corner`: the bottom right until it is asked for.
    var keepOffWhere: String {
        didSet { guard keepOffWhere != oldValue else { return }; save(keepOffWhere, Key.keepOffWhere); onChange?() }
    }

    /// Whether she starts where she was left, rather than in the middle of the screen.
    var rememberSpot: Bool {
        didSet { guard rememberSpot != oldValue else { return }; save(rememberSpot, Key.rememberSpot); onChange?() }
    }

    /// Whether she walks after the mouse, keeping a little way behind it.
    var followPointer: Bool {
        didSet { guard followPointer != oldValue else { return }; save(followPointer, Key.followPointer); onChange?() }
    }

    /// Where her name plate hangs: above her head, at her collar, or nowhere at all.
    var namePlate: String {
        didSet { guard namePlate != oldValue else { return }; save(namePlate, Key.namePlate); onChange?() }
    }

    /// The colour of her name plate.
    var namePlateColour: String {
        didSet { guard namePlateColour != oldValue else { return }; save(namePlateColour, Key.namePlateColour); onChange?() }
    }

    /// Whether she may talk at all: her window, her bubbles and her questions.
    var talkingEnabled: Bool {
        didSet { guard talkingEnabled != oldValue else { return }; save(talkingEnabled, Key.talking); onChange?() }
    }

    /// Which language she answers in, whatever she is spoken to in.
    var language: String {
        didSet { guard language != oldValue else { return }; save(language, Key.language); onChange?() }
    }

    /// Whether she casts a soft shadow on the desktop.
    var shadowEnabled: Bool {
        didSet { guard shadowEnabled != oldValue else { return }; save(shadowEnabled, Key.shadow); onChange?() }
    }

    /// Whether her calf trots after her about the desktop.
    var calfEnabled: Bool {
        didSet { guard calfEnabled != oldValue else { return }; save(calfEnabled, Key.calf); onChange?() }
    }

    /// Whether her lines are read out loud in the Mac's own voice, not only written in her bubble.
    var voiceEnabled: Bool {
        didSet { guard voiceEnabled != oldValue else { return }; save(voiceEnabled, Key.voice); onChange?() }
    }

    /// Whether she speaks Dutch, by choice or, when left automatic, by the Mac's own language.
    var speaksDutch: Bool {
        spokenLanguage.isDutch
            ?? (Locale.current.language.languageCode?.identifier.hasPrefix("nl") ?? false)
    }

    /// The look she wears, as chosen on the settings page.
    var variant: CowVariant {
        CowVariant.named(modelID) ?? .cow
    }

    /// The language she speaks, as chosen on the settings page.
    var spokenLanguage: Language {
        Language(rawValue: language) ?? .automatic
    }

    /// The kind of moo she has, as chosen on the settings page.
    var chosenMooStyle: MooStyle {
        MooStyle(rawValue: mooStyle) ?? .realistic
    }


    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sizeScale = CowSize.scale(from: defaults.object(forKey: Key.size).map { "\($0)" })
        name = defaults.string(forKey: Key.name) ?? ""
        mooEnabled = defaults.object(forKey: Key.mooEnabled) as? Bool ?? true
        modelTurn = defaults.object(forKey: Key.modelTurn) as? Int ?? 0
        modelScale = defaults.object(forKey: Key.modelScale) as? Double ?? 1
        shadowEnabled = defaults.object(forKey: Key.shadow) as? Bool ?? false
        calfEnabled = defaults.object(forKey: Key.calf) as? Bool ?? false
        voiceEnabled = defaults.object(forKey: Key.voice) as? Bool ?? true
        keepOffCorner = defaults.object(forKey: Key.keepOffCorner) as? Bool ?? false
        keepOffWhere = defaults.string(forKey: Key.keepOffWhere) ?? CowWanderer.Corner.bottomRight.rawValue
        rememberSpot = defaults.object(forKey: Key.rememberSpot) as? Bool ?? true
        followPointer = defaults.object(forKey: Key.followPointer) as? Bool ?? false
        namePlate = defaults.string(forKey: Key.namePlate) ?? "collar"
        namePlateColour = defaults.string(forKey: Key.namePlateColour) ?? "cream"
        language = defaults.string(forKey: Key.language) ?? Language.automatic.rawValue
        talkingEnabled = defaults.object(forKey: Key.talking) as? Bool ?? true
        extraVoices = defaults.object(forKey: Key.extraVoices) as? Bool ?? true
        loudMoo = defaults.object(forKey: Key.loudMoo) as? Bool ?? false
        mooStyle = defaults.string(forKey: Key.mooStyle) ?? MooStyle.realistic.rawValue
        modelID = defaults.string(forKey: Key.model) ?? CowVariant.cow.id
    }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }
}
