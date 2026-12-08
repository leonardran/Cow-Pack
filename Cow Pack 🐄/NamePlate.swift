//
//  NamePlate.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// The little plate with her name on it: above her head, or hanging at her collar. It always
/// turns to face the screen, so the name is read straight rather than edge-on.
final class NamePlate {

    /// Where the plate goes.
    enum Place: String {
        case off, collar, above
    }

    /// The colours the plate comes in, which are the ones the settings offer.
    enum Colour: String, CaseIterable {
        case cream, white, black, gold

        /// The plate itself.
        var face: NSColor {
            switch self {
            case .cream: return NSColor(srgbRed: 0.97, green: 0.93, blue: 0.82, alpha: 0.96)
            case .white: return NSColor(srgbRed: 0.98, green: 0.98, blue: 0.98, alpha: 0.96)
            case .black: return NSColor(srgbRed: 0.16, green: 0.16, blue: 0.17, alpha: 0.94)
            case .gold: return NSColor(srgbRed: 0.86, green: 0.68, blue: 0.28, alpha: 0.96)
            }
        }

        /// The settings page's own word for it.
        var key: CowStrings.Key {
            switch self {
            case .cream: return .plateCream
            case .white: return .plateWhite
            case .black: return .plateBlack
            case .gold: return .plateGold
            }
        }

        /// The name on it, which is dark on a light plate and light on a dark one.
        var ink: NSColor {
            switch self {
            case .cream, .white, .gold: return NSColor(srgbRed: 0.22, green: 0.16, blue: 0.10, alpha: 1)
            case .black: return NSColor(srgbRed: 0.96, green: 0.93, blue: 0.84, alpha: 1)
            }
        }
    }

    let node = SCNNode()
    private let plate = SCNNode()
    private let lettering = SCNNode()
    private var written = ""
    private var colour: Colour = .cream

    /// How big the plate is, in scene units.
    private static let height: CGFloat = 0.26

    init() {
        node.isHidden = true
        node.name = "namePlate"
        // It turns with the screen instead of with her, so the name is never read edge-on.
        let billboard = SCNBillboardConstraint()
        billboard.freeAxes = .Y
        node.constraints = [billboard]

        let back = SCNPlane(width: 1, height: Self.height)
        back.cornerRadius = Self.height * 0.35
        plate.geometry = back
        node.addChildNode(plate)

        node.addChildNode(lettering)
    }

    /// Puts her name on the plate, and its colour, which is only rebuilt when either changed.
    func show(_ name: String, colour: Colour) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            node.isHidden = true
            return
        }
        node.isHidden = false
        if name != written || colour != self.colour {
            written = name
            self.colour = colour
            write(name, colour: colour)
        }
    }

    func hide() {
        node.isHidden = true
    }

    /// Puts the plate where the settings ask for it, in the air above her or down at her collar.
    func place(_ where: Place, on root: SCNNode, at point: SCNVector3, scale: CGFloat, heading: Float) {
        guard `where` != .off, !node.isHidden else { return }
        let up = `where` == .above ? Self.height * 5.4 : Self.height * 3.0
        let forward = `where` == .above ? 0 : 0.42
        node.position = SCNVector3(point.x + CGFloat(sin(heading)) * forward * scale,
                                   point.y + up * scale,
                                   point.z + CGFloat(cos(heading)) * forward * scale)
        node.scale = SCNVector3(scale, scale, scale)
    }

    private func write(_ text: String, colour: Colour) {
        let geometry = SCNText(string: text, extrusionDepth: 0.012)
        geometry.font = NSFont.systemFont(ofSize: 17, weight: .semibold)
        geometry.flatness = 0.2
        geometry.firstMaterial?.lightingModel = .constant
        geometry.firstMaterial?.diffuse.contents = colour.ink
        geometry.firstMaterial?.writesToDepthBuffer = false

        lettering.geometry = geometry

        // A plate drawn to fit the name, which is why it is measured from the text itself.
        let (min, max) = lettering.boundingBox
        let width = CGFloat(max.x - min.x)
        let height = CGFloat(max.y - min.y)
        lettering.pivot = SCNMatrix4MakeTranslation(min.x + (max.x - min.x) / 2,
                                                   min.y + (max.y - min.y) / 2 - 0.02,
                                                   min.z)
        lettering.position = SCNVector3(0, 0, 0.02)

        if let plane = plate.geometry as? SCNPlane {
            plane.width = width + Self.height * 0.9
            plane.height = height + Self.height * 0.5
        }
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = colour.face
        material.writesToDepthBuffer = false
        plate.geometry?.firstMaterial = material
    }
}
