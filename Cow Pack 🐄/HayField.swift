//
//  HayField.swift
//  Cow Pack 🐄
//

import SceneKit

/// All the bales of hay that have been dropped for her. They come and go on their own — one falls,
/// lies there, is eaten or dries up — and there can be several on the desktop at once.
final class HayField {

    /// How many bales may lie about at once; the oldest is taken away beyond that.
    private let limit = 6

    private let root: SCNNode
    private(set) var bales: [HayBale] = []

    init(in scene: SCNScene) {
        root = scene.rootNode
    }

    /// Drops another bale at a spot on the desktop, falling towards it from above.
    @discardableResult
    func drop(at point: (x: Float, z: Float), kind: HayBale.Kind = .hay) -> HayBale {
        let bale = HayBale(kind: kind)
        root.addChildNode(bale.node)
        bales.append(bale)

        if bales.count > limit, let oldest = bales.first {
            oldest.hide()
            oldest.node.removeFromParentNode()
            bales.removeFirst()
        }

        bale.drop(at: point)
        return bale
    }

    /// The bales lying on the desktop that she can eat.
    var resting: [HayBale] {
        bales.filter { $0.isOut && $0.isRested && !$0.isHeld }
    }

    /// Which bale a hit node belongs to, so one can be picked up with the mouse.
    func bale(with node: SCNNode) -> HayBale? {
        bales.first { bale in
            var candidate: SCNNode? = node
            while let current = candidate {
                if current === bale.node { return true }
                candidate = current.parent
            }
            return false
        }
    }

    func update(delta: Float) {
        for bale in bales {
            bale.update(delta: delta)
        }
    }
}
