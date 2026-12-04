//
//  CowSettings.swift
//  Cow Pack 🐄
//

import Foundation

/// Everything the cow can be told to be, in one place, saved between launches.
final class CowSettings {

    /// Called whenever something changes, so the desktop cow can follow along immediately.
    var onChange: (() -> Void)?

    private enum Key {
        static let variant = "cowVariant"
        static let size = "cowSize"
        static let grass = "grassChoice"
        static let grazingGrass = "grazingGrass"
        static let wildGrass = "wildGrass"
        static let mooEnabled = "mooEnabled"
        static let modelTurn = "modelTurn"
        static let modelScale = "modelScale"
    }

    private let defaults: UserDefaults

    var variantID: String {
        didSet { guard variantID != oldValue else { return }; save(variantID, Key.variant); onChange?() }
    }

    var sizeID: String {
        didSet { guard sizeID != oldValue else { return }; save(sizeID, Key.size); onChange?() }
    }

    /// "auto" follows the cow model, "none" grows nothing, otherwise a GrassVariant id.
    var grassID: String {
        didSet { guard grassID != oldValue else { return }; save(grassID, Key.grass); onChange?() }
    }

    var grazingGrass: Bool {
        didSet { guard grazingGrass != oldValue else { return }; save(grazingGrass, Key.grazingGrass); onChange?() }
    }

    var wildGrass: Bool {
        didSet { guard wildGrass != oldValue else { return }; save(wildGrass, Key.wildGrass); onChange?() }
    }

    /// How far to turn a downloaded model, in degrees, for exports that face the wrong way.
    var modelTurn: Int {
        didSet { guard modelTurn != oldValue else { return }; save(modelTurn, Key.modelTurn); onChange?() }
    }

    /// An extra size for a downloaded model, on top of the cow's own size.
    var modelScale: Double {
        didSet { guard modelScale != oldValue else { return }; save(modelScale, Key.modelScale); onChange?() }
    }

    /// Whether the cow may moo at all.
    var mooEnabled: Bool {
        didSet { guard mooEnabled != oldValue else { return }; save(mooEnabled, Key.mooEnabled); onChange?() }
    }

    var sizeScale: CGFloat {
        CowSize.named(sizeID)?.scale ?? 1
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        variantID = defaults.string(forKey: Key.variant) ?? CowVariant.classic.id
        sizeID = defaults.string(forKey: Key.size) ?? "normal"
        grassID = defaults.string(forKey: Key.grass) ?? "auto"
        grazingGrass = defaults.object(forKey: Key.grazingGrass) as? Bool ?? true
        wildGrass = defaults.object(forKey: Key.wildGrass) as? Bool ?? true
        mooEnabled = defaults.object(forKey: Key.mooEnabled) as? Bool ?? true
        modelTurn = defaults.object(forKey: Key.modelTurn) as? Int ?? 0
        modelScale = defaults.object(forKey: Key.modelScale) as? Double ?? 1
    }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }
}
