//
//  CowVariant.swift
//  Cow Pack 🐄
//

import CoreGraphics
import Foundation

/// Where a model's joints sit, as fractions of its own height and length. Models are not built to
/// the same proportions, so her head and legs are found differently on each.
struct CowRigTuning {
    /// Where her head begins along her length, and how high above her chest.
    var neckLow: CGFloat = 0.72
    var neckHigh: CGFloat = 0.80
    var chestLow: CGFloat = 0.44
    var chestHigh: CGFloat = 0.54
    /// The point her head turns on.
    var neckHeight: CGFloat = 0.52
    var neckDepth: CGFloat = 0.78
    /// Where her legs join her body, and where their knees are.
    var hipHeight: CGFloat = 0.52
    var kneeHeight: CGFloat = 0.26
}

/// The cow's look: a USDZ model in Resources/models.
struct CowVariant {
    let id: String
    let title: String
    /// The USDZ file in Resources/models, without its extension.
    let resource: String
    /// Models are not always exported facing the same way; this turns them to face +Z.
    let yawOffset: CGFloat
    /// Where this model's joints sit.
    let rig: CowRigTuning

    init(id: String, title: String, resource: String,
         yawOffset: CGFloat = 0, rig: CowRigTuning = CowRigTuning()) {
        self.id = id
        self.title = title
        self.resource = resource
        self.yawOffset = yawOffset
        self.rig = rig
    }

    /// The cow the app started with.
    static let cow = CowVariant(id: "cow", title: "Cartoon cow", resource: "cow")

    /// A photographed, realistic cow. She carries her head high on a longer neck and stands
    /// taller on her legs, so her joints sit a little differently.
    static let realistic = CowVariant(id: "realistic",
                                      title: "Realistic cow",
                                      resource: "realistic-cow",
                                      rig: CowRigTuning(neckLow: 0.78,
                                                        neckHigh: 0.86,
                                                        chestLow: 0.55,
                                                        chestHigh: 0.66,
                                                        neckHeight: 0.66,
                                                        neckDepth: 0.82,
                                                        hipHeight: 0.55,
                                                        kneeHeight: 0.28))

    static let all: [CowVariant] = [cow, realistic]

    static func named(_ id: String) -> CowVariant? {
        all.first { $0.id == id }
    }
}

/// How big she is on the desktop. Her size is one number, from a calf on the desktop to a cow half
/// the screen high; the five named sizes are quick stops along that scale.
struct CowSize {
    let id: String
    let title: String
    let scale: CGFloat

    /// The smallest and largest she can be, as the scale of her figure.
    static let smallest: CGFloat = 0.45
    static let largest: CGFloat = 1.85
    /// Her size when nothing has been chosen: the one she has always been.
    static let standard: CGFloat = 1.0

    /// The quick stops, from smallest to largest.
    static let all: [CowSize] = [
        CowSize(id: "tiny", title: "Tiny", scale: 0.55),
        CowSize(id: "small", title: "Small", scale: 0.75),
        CowSize(id: "normal", title: "Normal", scale: 1.0),
        CowSize(id: "large", title: "Large", scale: 1.3),
        CowSize(id: "huge", title: "Huge", scale: 1.65)
    ]

    static func named(_ id: String) -> CowSize? {
        all.first { $0.id == id }
    }

    /// The scale a saved value means: a number is used as it is, and an old quick-stop name is
    /// read as the size it stood for, so settings saved before the slider still work.
    static func scale(from stored: String?) -> CGFloat {
        guard let stored else { return standard }
        if let number = Double(stored) {
            return CGFloat(min(largest, max(smallest, number)))
        }
        return named(stored)?.scale ?? standard
    }

    /// The name of the quick stop this scale matches, if one is within a little of it.
    static func quickStop(near scale: CGFloat) -> CowSize? {
        all.min { abs($0.scale - scale) < abs($1.scale - scale) }
            .flatMap { abs($0.scale - scale) < 0.04 ? $0 : nil }
    }

    /// A percentage of the screen height she is, for the slider's label.
    static func label(for scale: CGFloat) -> String {
        "\(Int((scale * 100).rounded()))%"
    }
}
