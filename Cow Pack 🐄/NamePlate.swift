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

    /// How tall the name on the plate is, in scene units: about as tall as her hoof.
    private static let textHeight: CGFloat = 0.11
    /// How thick the plate is around the name, so the letters have a little room.
    private static let margin: CGFloat = 0.055

    init() {
        node.isHidden = true
        node.name = "namePlate"
        // It turns with the screen instead of with her, so the name is never read edge-on.
        let billboard = SCNBillboardConstraint()
        billboard.freeAxes = .Y
        node.constraints = [billboard]

        let back = SCNPlane(width: 1, height: Self.textHeight + Self.margin * 2)
        back.cornerRadius = Self.margin * 1.1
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
    func place(_ where: Place, at point: SCNVector3, scale: CGFloat, heading: Float) {
        guard `where` != .off, !node.isHidden else { return }
        // Above her ears, which are the top of her head; at her collar, the tag hangs in front
        // of her chest rather than inside it.
        let up = `where` == .above ? 1.95 : 1.05
        let forward = `where` == .above ? 0 : 0.95
        node.position = SCNVector3(point.x + CGFloat(sin(heading)) * forward * scale,
                                   point.y + up * scale,
                                   point.z + CGFloat(cos(heading)) * forward * scale)
        // Never bigger than the cow herself, whatever the model's own scale is.
        let size = min(1.5, max(0.4, scale))
        node.scale = SCNVector3(size, size, size)
    }

    private func write(_ text: String, colour: Colour) {
        // Text is measured in font points, and a scene unit is a hundred of them, so the font is
        // written at one point and the whole name scaled down to the size of the plate: a text node
        // is as tall as its font size in scene units, which at seventeen is a sign, not a name.
        let geometry = SCNText(string: text, extrusionDepth: 0.12)
        geometry.font = NSFont.systemFont(ofSize: 1, weight: .semibold)
        geometry.flatness = 0.2
        geometry.firstMaterial?.lightingModel = .constant
        geometry.firstMaterial?.diffuse.contents = colour.ink
        geometry.firstMaterial?.writesToDepthBuffer = false

        lettering.geometry = geometry

        // A plate drawn to fit the name, which is why it is measured from the text itself.
        let (low, high) = lettering.boundingBox
        let width = CGFloat(high.x - low.x)
        let height = CGFloat(high.y - low.y)
        let fit = Self.textHeight / Swift.max(height, 0.001)
        lettering.scale = SCNVector3(fit, fit, fit)
        lettering.pivot = SCNMatrix4MakeTranslation(low.x + (high.x - low.x) / 2,
                                                   low.y + (high.y - low.y) / 2,
                                                   low.z)
        lettering.position = SCNVector3(0, 0, 0.012)

        if let plane = plate.geometry as? SCNPlane {
            plane.width = width * fit + Self.margin * 2.4
            plane.height = Self.textHeight + Self.margin * 2
        }
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = colour.face
        material.writesToDepthBuffer = false
        plate.geometry?.firstMaterial = material
    }
}
