//
//  Calf.swift
//  Cow Pack 🐄
//

import Foundation
import SceneKit

/// Her calf: a smaller cow in her mother's look, who trots after her about the desktop, keeps
/// a little way behind her and stands beside her when she has caught up. Her moo is the higher
/// one, made on the Mac like her mother's.
final class Calf {

    /// How big the calf is against her mother.
    static let sizeOfMother: CGFloat = 0.52
    /// How far behind her mother she stands, in scene units, for her mother's size.
    static let followDistanceOfMother: Float = 1.9

    /// The calf herself, drawn with her mother's model at a smaller size.
    let model: CowModel
    /// Where she is and what she is doing: she walks, idles, sits and sleeps with a cow's own
    /// legs, and her mother is what she follows.
    private(set) var wanderer: CowWanderer
    /// Her moo, the higher one.
    private let moo = MooEngine()
    /// Counts down to her next moo.
    private var mooCountdown: Float = Float.random(in: 8...20)
    /// Her voice, switched off with her mother's.
    var isMuted = false {
        didSet { moo.isMuted = isMuted }
    }

    init(variant: CowVariant, scale: CGFloat, motherScale: CGFloat,
         turn: Int = 0, nudge: Double = 1, adopting previous: Calf? = nil) {
        // A model that cannot be read leaves her the cartoon calf rather than gone.
        var model = CowModel(variant: variant)
        if !model.loaded { model = CowModel(variant: .cow) }
        model.setScale(scale)
        model.setModelNudge(turnDegrees: Double(turn), scale: CGFloat(nudge))
        self.model = model

        if let previous {
            wanderer = CowWanderer(cow: model, adopting: previous.wanderer)
        } else {
            wanderer = CowWanderer(cow: model)
        }
        wanderer.figureScale = scale
        wanderer.followDistance = Calf.followDistanceOfMother * Float(motherScale)
        moo.isCalf = true
    }

    /// Follows her mother about the desktop, and moos now and then.
    func update(delta: Float, mother: CowWanderer) {
        wanderer.area = mother.area
        // A corner her mother keeps off is stepped around by the calf too.
        wanderer.keepOut = mother.keepOut
        wanderer.follow = (Float(mother.position.x), Float(mother.position.z))
        wanderer.update(delta: delta)

        mooCountdown -= delta
        guard mooCountdown <= 0 else { return }
        mooCountdown = Float.random(in: 10...30)

        guard !wanderer.isSleepingWithMac else { return }
        moo.moo()
    }

    /// The kind of moo the settings ask for.
    func setMooStyle(_ style: MooStyle) {
        moo.style = style
    }

    /// Keeps the distance she stands behind her mother in step with how big her mother is.
    func setMotherScale(_ scale: CGFloat) {
        wanderer.followDistance = Calf.followDistanceOfMother * Float(scale)
    }

    /// Her moo on purpose, from the menu or a command, whether her voice is down or not.
    @discardableResult
    func mooNow() -> Bool {
        moo.mooNow()
    }
}
