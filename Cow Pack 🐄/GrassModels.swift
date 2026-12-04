//
//  GrassModels.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// One of the grass models that can grow under the cow.
struct GrassVariant {
    let id: String
    let title: String
    let resource: String
    /// How tall a tuft stands, in cow units (the cow itself is about 1.8 tall).
    let height: CGFloat

    static let all: [GrassVariant] = [
        GrassVariant(id: "cartoon", title: "Cartoon Grass", resource: "cartoon-grass", height: 0.78),
        GrassVariant(id: "minecraft", title: "Minecraft Grass", resource: "minecraft-grass", height: 0.92),
        GrassVariant(id: "realistic", title: "Realistic Grass", resource: "realistic-grass", height: 0.72)
    ]

    static func named(_ id: String) -> GrassVariant? {
        all.first { $0.id == id }
    }

    /// The grass that suits a cow model, so switching the cow brings its own grass along.
    static func matching(cowID: String) -> GrassVariant {
        switch cowID {
        case "minecraft": return named("minecraft") ?? all[0]
        case "realistic": return named("realistic") ?? all[0]
        case "cow", "cow-alt": return named("cartoon") ?? all[0]
        default: return named("cartoon") ?? all[0]
        }
    }
}

/// Grows the grass: a tuft under the muzzle while the cow grazes, and the odd patch of wild grass
/// out on the desktop. None of it is ever hit-tested, so clicks go straight through it.
final class GrassPatch {

    private let root = SCNNode()
    private var cache: [String: SCNNode] = [:]
    private var grazingNode: SCNNode?
    private var wildNodes: [SCNNode] = []
    private var wildTimers: [Float] = []
    private var clock: Float = 0

    private var grassID = "auto"
    private var cowID = CowVariant.classic.id
    private var grazingEnabled = true
    private var wildEnabled = true
    private var current: GrassVariant

    init(scene: SCNScene) {
        current = GrassVariant.matching(cowID: cowID)
        root.name = "grass"
        scene.rootNode.addChildNode(root)
        buildWild()
    }

    // MARK: - Settings

    func configure(cowID: String, grassID: String, grazing: Bool, wild: Bool) {
        let changed = self.grassID != grassID || self.cowID != cowID
        self.cowID = cowID
        self.grassID = grassID
        self.grazingEnabled = grazing
        self.wildEnabled = wild

        let resolved = resolve()
        if changed || resolved.id != current.id {
            current = resolved
            rebuild()
        }
        root.isHidden = grassID == "none"
    }

    private func resolve() -> GrassVariant {
        if grassID == "auto" { return GrassVariant.matching(cowID: cowID) }
        return GrassVariant.named(grassID) ?? GrassVariant.matching(cowID: cowID)
    }

    // MARK: - Building

    private func rebuild() {
        grazingNode?.removeFromParentNode()
        grazingNode = nil
        wildNodes.forEach { $0.removeFromParentNode() }
        wildNodes.removeAll()
        buildWild()
    }

    private func buildWild() {
        guard wildEnabled else { return }
        for _ in 0..<3 {
            guard let tuft = makeTuft() else { continue }
            tuft.opacity = 0
            root.addChildNode(tuft)
            wildNodes.append(tuft)
            wildTimers.append(Float.random(in: 0...40))
        }
    }

    private func makeTuft() -> SCNNode? {
        if let cached = cache[current.id] {
            return cached.clone()
        }
        guard let node = GrassPatch.load(current) else { return nil }
        cache[current.id] = node
        return node.clone()
    }

    private static func load(_ variant: GrassVariant) -> SCNNode? {
        guard let url = Bundle.main.url(forResource: variant.resource,
                                        withExtension: "usdz",
                                        subdirectory: "models/grass"),
              let scene = try? SCNScene(url: url, options: nil)
        else { return nil }

        let node = SCNNode()
        scene.rootNode.childNodes.forEach { node.addChildNode($0) }

        var unwanted: [SCNNode] = []
        node.enumerateHierarchy { child, _ in
            if child.camera != nil || child.light != nil { unwanted.append(child) }
        }
        unwanted.forEach { $0.removeFromParentNode() }

        guard let box = CowModel.bounds(of: node) else { return nil }
        // Grass models come both as clumps and as flat picture planes, so scale by the largest
        // dimension rather than by height, which is zero on a plane.
        let extent = max(box.high.x - box.low.x, max(box.high.y - box.low.y, box.high.z - box.low.z))
        let scale = extent > 0.001 ? (variant.height * 1.25) / extent : 1
        node.scale = SCNVector3(scale, scale, scale)
        node.position = SCNVector3(-(box.low.x + box.high.x) / 2 * scale,
                                   -box.low.y * scale,
                                   -(box.low.z + box.high.z) / 2 * scale)

        let pivot = SCNNode()
        pivot.addChildNode(node)
        return pivot
    }

    // MARK: - Per frame

    func update(cow: SCNVector3,
                heading: Float,
                scale: CGFloat,
                grazing: Bool,
                area: (minX: Float, maxX: Float, minZ: Float, maxZ: Float),
                dockArea: (minX: Float, maxX: Float, minZ: Float, maxZ: Float)) {
        let delta: Float = 1.0 / 60.0
        clock += delta

        // The tuft the cow is eating: right in front of its muzzle, only while it grazes.
        if grazingEnabled, grazing {
            let tuft = ensureGrazingTuft()
            if let tuft {
                let reach = Float(scale) * 1.15
                tuft.position = SCNVector3(CGFloat(Float(cow.x) + sin(heading) * reach),
                                           0.01,
                                           CGFloat(Float(cow.z) + cos(heading) * reach))
                let size = Float(scale)
                tuft.scale = SCNVector3(CGFloat(size), CGFloat(size), CGFloat(size))
                tuft.opacity = min(1, tuft.opacity + CGFloat(delta * 6))
            }
        } else if let tuft = grazingNode {
            tuft.opacity = max(0, tuft.opacity - CGFloat(delta * 6))
            if tuft.opacity <= 0.01 { tuft.isHidden = true }
        }

        // Wild grass: fades in now and then, never in the cow's way and never clickable.
        guard wildEnabled else {
            wildNodes.forEach { $0.opacity = 0 }
            return
        }

        for (index, tuft) in wildNodes.enumerated() {
            wildTimers[index] -= delta
            if wildTimers[index] <= 0 {
                // Grass grows along the bottom of the screen, on the Dock strip.
                let life: Float = Float.random(in: 22...45)
                wildTimers[index] = life
                let minX = dockArea.minX
                let maxX = max(dockArea.minX + 0.1, dockArea.maxX)
                let minZ = dockArea.minZ
                let maxZ = max(dockArea.minZ + 0.1, dockArea.maxZ)
                tuft.position = SCNVector3(CGFloat(Float.random(in: minX...maxX)),
                                           0.01,
                                           CGFloat(Float.random(in: minZ...maxZ)))
                let size = Float(scale) * Float.random(in: 0.95...1.25)
                tuft.scale = SCNVector3(CGFloat(size), CGFloat(size), CGFloat(size))
                tuft.isHidden = false
            }
            let target: CGFloat = wildTimers[index] > 0 ? 0.85 : 0
            tuft.opacity = min(target, tuft.opacity + CGFloat(delta * 0.8))
        }
    }

    private func ensureGrazingTuft() -> SCNNode? {
        if let grazingNode { return grazingNode }
        guard let tuft = makeTuft() else { return nil }
        tuft.opacity = 0
        tuft.isHidden = false
        root.addChildNode(tuft)
        grazingNode = tuft
        return tuft
    }
}
