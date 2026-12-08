//
//  HayBale.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// A bale of hay on the desktop: it falls where it was dropped, waits a minute to be eaten, and
/// shrinks away a bite at a time as she works through it.
final class HayBale {

    /// What has been dropped for her: a bale of hay, or a handful of grain she likes better.
    enum Kind {
        case hay, grain
    }

    /// The bale itself, kept out of sight until one is dropped.
    let node = SCNNode()
    /// True while a bale is on the desktop.
    private(set) var isOut = false
    /// True once it has finished falling and is lying there.
    private(set) var isRested = false

    /// True while it is being carried about with the mouse.
    private(set) var isHeld = false

    private var height: Float = 0
    private var fallSpeed: Float = 0
    private var falling = false
    private var restRemaining: Float = 0
    /// How much of the bale she has eaten.
    private(set) var eaten: Float = 0

    /// The bale is a stack of straw chunks rather than one block, so eating takes bites out of it:
    /// the mouthfuls come off the top first and leave the rest standing, chewed away, instead of the
    /// whole thing shrinking.
    private var chunks: [SCNNode] = []
    private var chunkHomes: [SCNVector3] = []
    /// The red straps holding the bale together, which fall away as she eats it.
    private var straps: [SCNNode] = []

    /// Which of the two it is, and so how it is made and how big it is.
    let kind: Kind

    private var width: CGFloat { kind == .hay ? 0.62 : 0.38 }
    private var heightOfBale: CGFloat { kind == .hay ? 0.34 : 0.13 }
    private var depth: CGFloat { kind == .hay ? 0.42 : 0.34 }
    private var columns: Int { 3 }
    private var rows: Int { kind == .hay ? 2 : 2 }
    private var layers: Int { 2 }

    init(kind: Kind = .hay) {
        self.kind = kind
        node.name = "hayBale"
        node.isHidden = true
        build()
    }

    /// Puts a bale at a spot on the desktop, falling towards it from above.
    func drop(at point: (x: Float, z: Float), from height: Float = 2.4) {
        node.removeAllActions()
        node.isHidden = false
        node.opacity = 1
        eaten = 0
        node.scale = SCNVector3(1, 1, 1)
        isHeld = false
        restoreChunks()
        node.position = SCNVector3(CGFloat(point.x), CGFloat(height), CGFloat(point.z))
        node.eulerAngles = SCNVector3(0, CGFloat(Float.random(in: 0...(2 * .pi))), 0)

        self.height = height
        fallSpeed = 0
        falling = true
        isOut = true
        isRested = false
        restRemaining = 60
    }

    /// Falls to the desktop, then sits there until it is eaten or it dries up and fades away.
    func update(delta: Float) {
        guard isOut, !isHeld else { return }

        if falling {
            fallSpeed += 9.8 * delta
            height = max(0, height - fallSpeed * delta)
            node.position.y = CGFloat(height)
            if height <= 0 {
                falling = false
                isRested = true
                // A small squash as it lands.
                node.runAction(.sequence([
                    .scale(to: 1.10, duration: 0.05),
                    .scale(to: 0.96, duration: 0.07),
                    .scale(to: 1, duration: 0.08)
                ]))
            }
            return
        }

        // Nobody came for it: it fades away on its own.
        restRemaining -= delta
        if restRemaining < 4 { node.opacity = CGFloat(max(0, restRemaining / 4)) }
        if restRemaining <= 0 { hide() }
    }

    /// How much of it she has eaten: whole mouthfuls come away, a bite at a time.
    func shrink(to eaten: Float) {
        guard isOut, !isHeld else { return }
        self.eaten = min(1, max(0, eaten))
        setChunksLeft(Int((Float(chunks.count) * (1 - self.eaten)).rounded()))

        // The straps hang on until the bale is more than half gone, then fall away.
        let holding = min(1, max(0, (0.85 - self.eaten) / 0.30))
        for strap in straps {
            strap.opacity = CGFloat(holding)
        }
        if self.eaten >= 0.999 { hide() }
    }

    /// Takes the mouthfuls off the top of the stack, so what is left looks eaten into.
    private func setChunksLeft(_ count: Int) {
        let keep = min(chunks.count, max(0, count))
        for (index, chunk) in chunks.enumerated() {
            let stays = index >= chunks.count - keep
            if stays {
                if chunk.isHidden || chunk.action(forKey: "bite") != nil {
                    chunk.removeAction(forKey: "bite")
                    chunk.isHidden = false
                    chunk.scale = SCNVector3(1, 1, 1)
                    chunk.position = chunkHomes[index]
                }
            } else if !chunk.isHidden, chunk.action(forKey: "bite") == nil {
                // Off comes the mouthful: a small crumple, then gone.
                chunk.runAction(.sequence([
                    .group([.scale(to: 0.25, duration: 0.16),
                            .moveBy(x: 0, y: -0.04, z: 0, duration: 0.16)]),
                    .hide()
                ]), forKey: "bite")
            }
        }
    }

    /// Picks the bale up off the desktop, so it can be carried somewhere else.
    func pickUp() {
        guard isOut else { return }
        isHeld = true
        falling = false
        node.removeAllActions()
    }

    /// Moves the bale while it is being carried, held a little off the desktop.
    func carry(to point: (x: Float, z: Float)) {
        guard isHeld else { return }
        node.position = SCNVector3(CGFloat(point.x), 0.38, CGFloat(point.z))
    }

    /// Lets go of it, so it falls back onto the desktop where it was put down.
    func letGo(at point: (x: Float, z: Float)) {
        guard isHeld else { return }
        isHeld = false
        node.position = SCNVector3(CGFloat(point.x), 0.38, CGFloat(point.z))
        height = 0.38
        fallSpeed = 0
        falling = true
        isRested = false
        restRemaining = 60
    }

    /// Takes the bale off the desktop.
    func hide() {
        isOut = false
        isRested = false
        falling = false
        isHeld = false
        node.removeAllActions()
        node.isHidden = true
    }

    // MARK: - The look

    private func build() {
        let chunkWidth = width / CGFloat(columns)
        let chunkHeight = heightOfBale / CGFloat(rows)
        let chunkDepth = depth / CGFloat(layers)
        let box = SCNBox(width: chunkWidth, height: chunkHeight, length: chunkDepth, chamferRadius: 0.008)
        box.firstMaterial = kind == .hay ? Self.hayMaterial() : Self.grainMaterial()

        chunks.removeAll()
        chunkHomes.removeAll()
        straps.removeAll()

        // Built from the top down, so the mouthfuls come off the top of the bale first.
        for row in stride(from: rows - 1, through: 0, by: -1) {
            for layer in 0..<layers {
                for column in 0..<columns {
                    let chunk = SCNNode(geometry: box)
                    let home = SCNVector3(CGFloat(column) * chunkWidth + chunkWidth / 2 - width / 2,
                                          CGFloat(row) * chunkHeight + chunkHeight / 2,
                                          CGFloat(layer) * chunkDepth + chunkDepth / 2 - depth / 2)
                    chunk.position = home
                    node.addChildNode(chunk)
                    chunks.append(chunk)
                    chunkHomes.append(home)
                }
            }
        }

        // Two red straps round a bale of hay, on the seams between the mouthfuls.
        guard kind == .hay else { return }
        for side in [-1.0, 1.0] {
            let strap = makeStrap(at: CGFloat(side) * width / 6)
            node.addChildNode(strap)
            straps.append(strap)
        }
    }

    /// A strap that goes over the top of the bale, down both ends and under it again.
    private func makeStrap(at x: CGFloat) -> SCNNode {
        let group = SCNNode()
        let thickness: CGFloat = 0.016
        let width: CGFloat = 0.052
        let material = Self.strapMaterial()

        for y in [thickness / 2, heightOfBale - thickness / 2] {
            let slat = SCNBox(width: width, height: thickness, length: depth + thickness,
                              chamferRadius: 0.004)
            slat.firstMaterial = material
            let piece = SCNNode(geometry: slat)
            piece.position = SCNVector3(x, y, 0)
            group.addChildNode(piece)
        }

        for z in [-depth / 2 + thickness / 2, depth / 2 - thickness / 2] {
            let slat = SCNBox(width: width, height: heightOfBale, length: thickness,
                              chamferRadius: 0.004)
            slat.firstMaterial = material
            let piece = SCNNode(geometry: slat)
            piece.position = SCNVector3(x, heightOfBale / 2, z)
            group.addChildNode(piece)
        }

        return group
    }

    /// The straps are red canvas, a little rough.
    private static func strapMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(srgbRed: 0.68, green: 0.11, blue: 0.12, alpha: 1)
        material.roughness.contents = 0.88
        material.metalness.contents = 0.0
        material.locksAmbientWithDiffuse = true
        return material
    }

    /// Puts every mouthful back, for a bale that is dropped again.
    private func restoreChunks() {
        for strap in straps {
            strap.opacity = 1
        }
        for (index, chunk) in chunks.enumerated() {
            chunk.removeAction(forKey: "bite")
            chunk.isHidden = false
            chunk.scale = SCNVector3(1, 1, 1)
            chunk.position = chunkHomes[index]
        }
    }

    /// A handful of grain: small, golden and a little shiny, unlike the pale straw of hay.
    private static func grainMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(srgbRed: 0.78, green: 0.60, blue: 0.20, alpha: 1)
        material.roughness.contents = 0.62
        material.metalness.contents = 0.0
        material.locksAmbientWithDiffuse = true
        return material
    }

    private static func hayMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = CowTextures.hay()
        material.roughness.contents = 0.95
        material.metalness.contents = 0.0
        material.locksAmbientWithDiffuse = true
        return material
    }

}
