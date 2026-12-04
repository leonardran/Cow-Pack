//
//  CowVariant.swift
//  Cow Pack 🐄
//

import CoreGraphics
import Foundation

/// How the built-in cow is put together.
enum CowStyle {
    case classic, minecraft
}

/// One look for the cow: built in from primitives, or one of the USDZ models in Resources/models.
struct CowVariant {
    let id: String
    let title: String
    /// The USDZ file in Resources/models, without its extension; nil for a built-in cow.
    let resource: String?
    /// Models are not always exported facing the same way; this turns them to face +Z.
    let yawOffset: CGFloat
    let style: CowStyle

    init(id: String, title: String, resource: String? = nil, yawOffset: CGFloat = 0, style: CowStyle = .classic) {
        self.id = id
        self.title = title
        self.resource = resource
        self.yawOffset = yawOffset
        self.style = style
    }

    static let classic = CowVariant(id: "classic", title: "Classic")

    static let all: [CowVariant] = [
        classic,
        CowVariant(id: "minecraft", title: "Minecraft Cow (built in)", style: .minecraft),
        CowVariant(id: "minecraft-model", title: "Minecraft Cow (model)", resource: "minecraft-cow"),
        CowVariant(id: "cow", title: "Cow", resource: "cow"),
        CowVariant(id: "cow-alt", title: "Cow 2", resource: "cow-alt"),
        CowVariant(id: "realistic", title: "Realistic Cow", resource: "realistic-cow")
    ]

    static func named(_ id: String) -> CowVariant? {
        all.first { $0.id == id }
    }
}

/// How big the cow is on the desktop.
struct CowSize {
    let id: String
    let title: String
    let scale: CGFloat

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
}
