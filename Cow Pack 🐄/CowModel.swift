//
//  CowModel.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// The cow on the desktop: either the built-in one, assembled from SceneKit primitives, or one of
/// the USDZ models in Resources/models, scaled and stood on the ground so the animation code can
/// treat every cow the same way.
///
/// The hierarchy is always root (position, heading) -> rig (bob, lean, poses) -> figure (the look,
/// scaled to size), with head, tail and legs as pivots the wanderer rotates.
final class CowModel {

    enum Size {
        static let bodyWidth: CGFloat = 1.06
        static let bodyHeight: CGFloat = 0.88
        static let bodyLength: CGFloat = 2.00
        static let legLength: CGFloat = 0.66
        static let legThickness: CGFloat = 0.235
        static let hipHeight: CGFloat = 0.66
        static let bodyCenterY: CGFloat = hipHeight + bodyHeight / 2
        /// The built-in cow's height; imported models are scaled to match it.
        static let height: CGFloat = 1.81
        /// Roughly half of the cow's footprint, used to keep it clear of the screen edges.
        static let halfLength: CGFloat = 1.35
    }

    let variant: CowVariant
    private let bundle: Bundle
    /// Placed on the desktop: position and heading only.
    let root = SCNNode()
    /// Carries the figure so it can bob, lean and pose without moving the feet.
    let rig = SCNNode()
    /// Everything visible; scaling this resizes the cow.
    let figure = SCNNode()
    /// Pivot at the neck, so the head can nod.
    let head = SCNNode()
    /// Pivot at the tail base, so the tail can sway.
    let tail = SCNNode()
    /// Hips, in the order front-left, front-right, back-left, back-right. Empty for models that
    /// come as a single mesh, which are animated through the body instead.
    private(set) var legs: [SCNNode]
    /// The little Z's that drift up while the cow sleeps.
    let zMarks: [SCNNode]

    /// True when the look has real limbs to pose. Imported models have none.
    private(set) var hasLimbs: Bool
    /// How much whole-body motion the look needs; a limbless model leans on it for its life.
    let bodyMotion: CGFloat
    /// How far the legs swing. Cut-out legs swing less, so the join at the body never opens up.
    private(set) var legSwing: Float = 1
    /// The imported model node, so it can be turned and scaled from the settings page.
    private var importedNode: SCNNode?
    private var baseScale: CGFloat = 1
    private var turnDegrees: Double = 0
    private var nudge: CGFloat = 1
    /// False when the chosen model could not be loaded, so the caller can fall back.
    private(set) var loaded = true
    /// True for models placed by a skeleton rather than by their geometry bounds.
    private(set) var isSkinned = false

    init(variant: CowVariant = .classic, bundle: Bundle = .main) {
        self.variant = variant
        self.bundle = bundle
        let imported = variant.resource != nil
        legs = imported ? [] : CowModel.makeLegs()
        hasLimbs = !imported
        bodyMotion = 1.0
        zMarks = CowModel.makeSleepMarks()

        root.name = "cowRoot"
        root.addChildNode(rig)
        rig.addChildNode(figure)

        if let resource = variant.resource {
            buildImported(resource)
        } else if variant.style == .minecraft {
            buildMinecraft()
        } else {
            buildClassic()
        }

        zMarks.forEach { root.addChildNode($0) }
    }

    /// Resizes the cow without touching its position, heading or animation.
    func setScale(_ factor: CGFloat) {
        baseScale = factor
        applyFigureScale()
    }

    /// Turns and resizes an imported model on top of the cow's size, for models whose export
    /// needs a nudge to sit right.
    func setModelNudge(turnDegrees: Double, scale: CGFloat) {
        self.turnDegrees = turnDegrees
        nudge = max(0.2, scale)
        if let importedNode {
            let turn = CGFloat(turnDegrees * .pi / 180) + variant.yawOffset
            importedNode.eulerAngles = SCNVector3(importedNode.eulerAngles.x, turn, importedNode.eulerAngles.z)
        }
        applyFigureScale()
    }

    private func applyFigureScale() {
        let total = baseScale * nudge
        figure.scale = SCNVector3(total, total, total)
    }

    // MARK: - The built-in cow

    private func buildClassic() {
        let body = CowModel.box(Size.bodyWidth, Size.bodyHeight, Size.bodyLength,
                                chamfer: 0.15, material: CowModel.hideMaterial)
        body.position = SCNVector3(0, Size.bodyCenterY, 0)
        figure.addChildNode(body)

        legs.forEach { figure.addChildNode($0) }

        head.position = SCNVector3(0, Size.bodyCenterY + 0.10, Size.bodyLength / 2)
        figure.addChildNode(head)
        CowModel.assembleHead(on: head)

        tail.position = SCNVector3(0, Size.bodyCenterY + 0.30, -Size.bodyLength / 2)
        figure.addChildNode(tail)
        CowModel.assembleTail(on: tail)
    }

    /// A blocky cow in the Minecraft spirit, built from square boxes so every leg can step.
    private func buildMinecraft() {
        let body = CowModel.box(1.08, 0.90, 2.05, chamfer: 0.0, material: CowModel.hideMaterial)
        body.position = SCNVector3(0, Size.bodyCenterY, 0)
        figure.addChildNode(body)

        legs.forEach { figure.addChildNode($0) }

        head.position = SCNVector3(0, Size.bodyCenterY + 0.12, Size.bodyLength / 2)
        figure.addChildNode(head)

        let skull = CowModel.box(0.78, 0.78, 0.78, chamfer: 0.0, material: CowModel.whiteMaterial)
        skull.position = SCNVector3(0, 0.04, 0.40)
        head.addChildNode(skull)

        let cap = CowModel.box(0.82, 0.30, 0.80, chamfer: 0.0, material: CowModel.blackMaterial)
        cap.position = SCNVector3(0, 0.40, 0.40)
        head.addChildNode(cap)

        let patch = CowModel.box(0.84, 0.44, 0.36, chamfer: 0.0, material: CowModel.blackMaterial)
        patch.position = SCNVector3(0, 0.16, 0.60)
        head.addChildNode(patch)

        let muzzle = CowModel.box(0.52, 0.34, 0.16, chamfer: 0.0, material: CowModel.pinkMaterial)
        muzzle.position = SCNVector3(0, -0.16, 0.82)
        head.addChildNode(muzzle)

        for side in [CGFloat(-1), CGFloat(1)] {
            let horn = CowModel.box(0.14, 0.20, 0.14, chamfer: 0.0, material: CowModel.hornMaterial)
            horn.position = SCNVector3(side * 0.26, 0.52, 0.42)
            head.addChildNode(horn)

            let eye = CowModel.box(0.14, 0.16, 0.06, chamfer: 0.0, material: CowModel.pupilMaterial)
            eye.position = SCNVector3(side * 0.22, 0.14, 0.80)
            head.addChildNode(eye)
        }

        tail.position = SCNVector3(0, Size.bodyCenterY + 0.36, -Size.bodyLength / 2)
        figure.addChildNode(tail)

        let strand = CowModel.box(0.10, 0.70, 0.10, chamfer: 0.0, material: CowModel.blackMaterial)
        strand.position = SCNVector3(0, -0.35, 0)
        tail.addChildNode(strand)
    }

    // MARK: - Imported USDZ models

    private func buildImported(_ resource: String) {
        guard let url = bundle.url(forResource: resource,
                                   withExtension: "usdz",
                                   subdirectory: "models"),
              let scene = try? SCNScene(url: url, options: nil)
        else {
            loaded = false
            return
        }

        let model = SCNNode()
        scene.rootNode.childNodes.forEach { model.addChildNode($0) }

        // Drop the cameras and lights that shipped with the model; this stage has its own.
        var unwanted: [SCNNode] = []
        model.enumerateHierarchy { node, _ in
            if node.camera != nil || node.light != nil { unwanted.append(node) }
        }
        unwanted.forEach { $0.removeFromParentNode() }

        // A skinned model is placed by its skeleton, so its geometry bounds do not describe what
        // is drawn. Those models are only bound to a sensible size instead of being stood up.
        model.enumerateHierarchy { node, _ in
            if node.skinner != nil { isSkinned = true }
        }

        guard let box = CowModel.bounds(of: model) else {
            loaded = false
            return
        }

        if isSkinned {
            // Its skeleton places the mesh, so the geometry bounds say nothing; the model is
            // used as authored and can be turned or resized from the settings page.
            _ = box
        } else {
            // Stand it on the ground, centre it, and scale it to the built-in cow's height.
            let height = box.high.y - box.low.y
            let scale = height > 0.001 ? Size.height / height : 1
            model.scale = SCNVector3(scale, scale, scale)
            model.position = SCNVector3(-(box.low.x + box.high.x) / 2 * scale,
                                        -box.low.y * scale,
                                        -(box.low.z + box.high.z) / 2 * scale)
        }
        model.eulerAngles = SCNVector3(0, variant.yawOffset, 0)
        importedNode = model

        // A single mesh still has legs in it: cut them out so each one can step on its own.
        // Downloaded models are animated as one piece: cutting their legs out, or driving the
        // bones of a skinned one, left them looking detached from the body. They keep the
        // whole-body animation instead — the walk rhythm, the lean into turns, the idle poses.

        // Empty pivots, so the body poses have somewhere to go.
        head.position = SCNVector3(0, Size.height * 0.72, Size.bodyLength * 0.45)
        tail.position = SCNVector3(0, Size.height * 0.66, -Size.bodyLength * 0.45)
        figure.addChildNode(head)
        figure.addChildNode(tail)
        figure.addChildNode(model)
    }

    /// Finds the bone that drives each leg of a skinned model, looked up through the meshes that
    /// are named after the legs (LegFL, LegFR, LegBL, LegBR), and moves each bone's pivot to the
    /// top of its leg. Without that the bone would swing the leg around the middle of the cow.
    private static func legBones(in model: SCNNode) -> [SCNNode]? {
        var bones: [SCNNode] = []

        for part in ["LegFL", "LegFR", "LegBL", "LegBR"] {
            var meshNode: SCNNode?
            model.enumerateHierarchy { node, _ in
                guard let name = node.name, name.hasPrefix(part), node.skinner != nil else { return }
                meshNode = node
            }

            guard let node = meshNode,
                  let skinner = node.skinner,
                  let index = CowModel.dominantBone(of: skinner),
                  index < skinner.bones.count,
                  let inverseBinds = skinner.boneInverseBindTransforms,
                  index < inverseBinds.count,
                  let bindBox = bounds(of: node)
            else { return nil }

            let bone = skinner.bones[index]

            // The top of the leg in bind space, taken into the bone's own space, becomes the hinge.
            let centreX = (bindBox.low.x + bindBox.high.x) / 2
            let centreZ = (bindBox.low.z + bindBox.high.z) / 2
            let topCentre = SIMD4<Float>(Float(centreX), Float(bindBox.high.y), Float(centreZ), 1)

            let inverseBind = float4x4(inverseBinds[index].scnMatrix4Value)
            let hinge: SIMD4<Float> = inverseBind * topCentre
            let hingeX = CGFloat(hinge.x / hinge.w)
            let hingeY = CGFloat(hinge.y / hinge.w)
            let hingeZ = CGFloat(hinge.z / hinge.w)
            bone.pivot = SCNMatrix4MakeTranslation(hingeX, hingeY, hingeZ)

            bones.append(bone)
        }

        return bones.count == 4 ? bones : nil
    }

    /// The bone with the most influence over a skinned mesh.
    private static func dominantBone(of skinner: SCNSkinner) -> Int? {
        let indexSource = skinner.boneIndices
        let weightSource = skinner.boneWeights
        let count = min(indexSource.vectorCount, weightSource.vectorCount)
        guard count > 0 else { return nil }
        let slots = min(4, min(indexSource.componentsPerVector, weightSource.componentsPerVector))
        guard slots >= 1 else { return nil }

        var totals: [Int: Double] = [:]

        indexSource.data.withUnsafeBytes { indexBytes in
            weightSource.data.withUnsafeBytes { weightBytes in
                for vertex in 0..<count {
                    let indexBase = indexSource.dataOffset + vertex * indexSource.dataStride
                    let weightBase = weightSource.dataOffset + vertex * weightSource.dataStride

                    for slot in 0..<slots {
                        let weight = Double(weightBytes.loadUnaligned(fromByteOffset: weightBase + slot * 4,
                                                                      as: Float.self))
                        guard weight > 0 else { continue }

                        let bone: Int
                        if indexSource.bytesPerComponent == 2 {
                            bone = Int(indexBytes.loadUnaligned(fromByteOffset: indexBase + slot * 2,
                                                                as: UInt16.self))
                        } else {
                            bone = Int(indexBytes.loadUnaligned(fromByteOffset: indexBase + slot * 4,
                                                                as: UInt32.self))
                        }
                        totals[bone, default: 0] += weight
                    }
                }
            }
        }

        return totals.max(by: { $0.value < $1.value })?.key
    }

    /// Cuts the four legs out of a single-mesh model, so they can be animated like the built-in
    /// cow's. Returns nil when the mesh does not clearly have four legs, and the model is then
    /// animated as a whole instead.
    private static func splitLegs(in model: SCNNode) -> [SCNNode]? {
        guard let overall = bounds(of: model) else { return nil }
        let height = overall.high.y - overall.low.y
        let width = overall.high.x - overall.low.x
        let depth = overall.high.z - overall.low.z
        guard height > 0.01, width > 0.01, depth > 0.01 else { return nil }

        let centerX = (overall.low.x + overall.high.x) / 2
        let centerZ = (overall.low.z + overall.high.z) / 2

        // Work on the node that carries most of the model (eyes and trims stay where they are).
        var heaviest: SCNNode?
        var heaviestTriangles = 0
        model.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry else { return }
            let triangles = geometry.elements.reduce(0) { $0 + $1.primitiveCount }
            if triangles > heaviestTriangles {
                heaviestTriangles = triangles
                heaviest = node
            }
        }

        guard let target = heaviest,
              let geometry = target.geometry,
              geometry.elements.count == 1,
              let element = geometry.elements.first,
              element.primitiveType == .triangles,
              let vertexSource = geometry.sources(for: .vertex).first
        else { return nil }

        let positions = vertexPositions(of: vertexSource)
        guard positions.count > 3 else { return nil }

        let indices = triangleIndices(of: element, count: element.primitiveCount * 3)
        guard indices.count >= 3 else { return nil }

        // Classify every triangle by where its centre sits, in the model's own space.
        var modelPositions = [SIMD3<Double>]()
        modelPositions.reserveCapacity(positions.count)
        for position in positions {
            let converted = target.convertPosition(SCNVector3(CGFloat(position.x), CGFloat(position.y), CGFloat(position.z)),
                                                   to: model)
            modelPositions.append(SIMD3(Double(converted.x), Double(converted.y), Double(converted.z)))
        }

        let centreX = Double(centerX)
        let centreZ = Double(centerZ)
        let marginX = Double(width) * 0.12
        let marginZ = Double(depth) * 0.12
        let total = indices.count

        func classify(legTopFraction: Double) -> [[UInt32]] {
            var groups: [[UInt32]] = Array(repeating: [], count: 5)
            let limitY = Double(overall.low.y) + Double(height) * legTopFraction

            var triangle = 0
            while triangle * 3 + 2 < indices.count {
                let a = modelPositions[Int(indices[triangle * 3])]
                let b = modelPositions[Int(indices[triangle * 3 + 1])]
                let c = modelPositions[Int(indices[triangle * 3 + 2])]
                let centre = (a + b + c) / 3

                var group = 0
                if centre.y < limitY, abs(centre.x - centreX) > marginX, abs(centre.z - centreZ) > marginZ {
                    group = (centre.z > centreZ ? 1 : 3) + (centre.x > centreX ? 1 : 0)
                }
                groups[group].append(indices[triangle * 3])
                groups[group].append(indices[triangle * 3 + 1])
                groups[group].append(indices[triangle * 3 + 2])
                triangle += 1
            }
            return groups
        }

        func isBalanced(_ groups: [[UInt32]]) -> Bool {
            let legs = (1...4).map { groups[$0].count }
            guard let smallest = legs.min(), let largest = legs.max(), largest > 0 else { return false }
            guard Double(smallest) / Double(largest) >= 0.55 else { return false }
            guard smallest >= total / 200 else { return false }
            return groups[0].count > total / 10
        }

        // Cut as low as possible, so the body keeps its belly and only the legs move.
        var chosen: [[UInt32]]?
        for fraction in [0.30, 0.34, 0.38, 0.42, 0.46] {
            let groups = classify(legTopFraction: fraction)
            if isBalanced(groups) {
                chosen = groups
                break
            }
        }
        guard let groups = chosen else { return nil }

        let container = SCNNode()
        container.transform = target.transform
        let parent = target.parent ?? model
        var hinges: [SCNNode] = []

        for group in 0..<5 {
            guard !groups[group].isEmpty else { continue }

            let data = groups[group].withUnsafeBufferPointer { Data(buffer: $0) }
            let newElement = SCNGeometryElement(data: data,
                                                primitiveType: .triangles,
                                                primitiveCount: groups[group].count / 3,
                                                bytesPerIndex: 4)
            let splitGeometry = SCNGeometry(sources: geometry.sources, elements: [newElement])
            splitGeometry.materials = geometry.materials

            if group == 0 {
                container.addChildNode(SCNNode(geometry: splitGeometry))
                continue
            }

            var low = SIMD3<Double>(repeating: .greatestFiniteMagnitude)
            var high = SIMD3<Double>(repeating: -.greatestFiniteMagnitude)
            for index in groups[group] {
                let p = positions[Int(index)]
                let point = SIMD3(Double(p.x), Double(p.y), Double(p.z))
                low = SIMD3(min(low.x, point.x), min(low.y, point.y), min(low.z, point.z))
                high = SIMD3(max(high.x, point.x), max(high.y, point.y), max(high.z, point.z))
            }

            // Hinge above the cut, inside the body, so the join stays hidden while it swings.
            let hinge = SCNNode()
            hinge.name = "leg"
            hinge.position = SCNVector3(CGFloat((low.x + high.x) / 2),
                                        CGFloat(high.y + Double(height) * 0.16),
                                        CGFloat((low.z + high.z) / 2))

            let legMesh = SCNNode(geometry: splitGeometry)
            legMesh.position = SCNVector3(-hinge.position.x, -hinge.position.y, -hinge.position.z)
            hinge.addChildNode(legMesh)
            container.addChildNode(hinge)
            hinges.append(hinge)
        }

        target.removeFromParentNode()
        parent.addChildNode(container)
        return hinges.count == 4 ? hinges : nil
    }

    /// The union of every geometry node's box, in `node`'s own space.
    static func bounds(of node: SCNNode) -> (low: SCNVector3, high: SCNVector3)? {
        var low = SCNVector3(CGFloat.greatestFiniteMagnitude,
                             CGFloat.greatestFiniteMagnitude,
                             CGFloat.greatestFiniteMagnitude)
        var high = SCNVector3(-CGFloat.greatestFiniteMagnitude,
                              -CGFloat.greatestFiniteMagnitude,
                              -CGFloat.greatestFiniteMagnitude)
        var found = false

        node.enumerateHierarchy { child, _ in
            guard let geometry = child.geometry else { return }
            let (minimum, maximum) = geometry.boundingBox
            for x in [minimum.x, maximum.x] {
                for y in [minimum.y, maximum.y] {
                    for z in [minimum.z, maximum.z] {
                        let point = child.convertPosition(SCNVector3(x, y, z), to: node)
                        low = SCNVector3(min(low.x, point.x), min(low.y, point.y), min(low.z, point.z))
                        high = SCNVector3(max(high.x, point.x), max(high.y, point.y), max(high.z, point.z))
                        found = true
                    }
                }
            }
        }

        return found ? (low, high) : nil
    }

    private static func vertexPositions(of source: SCNGeometrySource) -> [SIMD3<Float>] {
        let count = source.vectorCount
        let stride = source.dataStride
        let offset = source.dataOffset
        var result = [SIMD3<Float>]()
        result.reserveCapacity(count)
        source.data.withUnsafeBytes { raw in
            for index in 0..<count {
                let base = offset + index * stride
                let x = raw.loadUnaligned(fromByteOffset: base, as: Float.self)
                let y = raw.loadUnaligned(fromByteOffset: base + 4, as: Float.self)
                let z = raw.loadUnaligned(fromByteOffset: base + 8, as: Float.self)
                result.append(SIMD3(x, y, z))
            }
        }
        return result
    }

    private static func triangleIndices(of element: SCNGeometryElement, count: Int) -> [UInt32] {
        element.data.withUnsafeBytes { raw in
            var result = [UInt32]()
            result.reserveCapacity(count)
            if element.bytesPerIndex == 2 {
                for index in 0..<count {
                    result.append(UInt32(raw.loadUnaligned(fromByteOffset: index * 2, as: UInt16.self)))
                }
            } else {
                for index in 0..<count {
                    result.append(raw.loadUnaligned(fromByteOffset: index * 4, as: UInt32.self))
                }
            }
            return result
        }
    }

    // MARK: - Parts of the built-in cow

    private static func makeLegs() -> [SCNNode] {
        let spots: [(x: CGFloat, z: CGFloat)] = [(-0.34, 0.58), (0.34, 0.58), (-0.34, -0.58), (0.34, -0.58)]
        return spots.map { spot in
            let hip = SCNNode()
            hip.name = "leg"
            hip.position = SCNVector3(spot.x, Size.hipHeight, spot.z)

            let leg = box(Size.legThickness, Size.legLength, Size.legThickness + 0.02,
                          chamfer: 0.05, material: blackMaterial)
            leg.position = SCNVector3(0, -Size.legLength / 2, 0)
            hip.addChildNode(leg)

            let hoof = box(Size.legThickness + 0.02, 0.09, Size.legThickness + 0.04,
                           chamfer: 0.035, material: hoofMaterial)
            hoof.position = SCNVector3(0, -Size.legLength + 0.045, 0)
            hip.addChildNode(hoof)
            return hip
        }
    }

    private static func assembleHead(on head: SCNNode) {
        let skull = box(0.66, 0.64, 0.70, chamfer: 0.13, material: whiteMaterial)
        skull.position = SCNVector3(0, 0.02, 0.36)
        head.addChildNode(skull)

        // The black cap that gives the Holstein its face pattern.
        let cap = box(0.72, 0.28, 0.74, chamfer: 0.10, material: blackMaterial)
        cap.position = SCNVector3(0, 0.30, 0.36)
        head.addChildNode(cap)

        let muzzle = box(0.46, 0.30, 0.24, chamfer: 0.08, material: pinkMaterial)
        muzzle.position = SCNVector3(0, -0.14, 0.74)
        head.addChildNode(muzzle)

        for side in [CGFloat(-1), CGFloat(1)] {
            let nostril = box(0.075, 0.10, 0.03, chamfer: 0.012, material: nostrilMaterial)
            nostril.position = SCNVector3(side * 0.10, -0.13, 0.865)
            head.addChildNode(nostril)

            let eye = SCNNode()
            eye.position = SCNVector3(side * 0.235, 0.12, 0.70)
            let sclera = box(0.16, 0.16, 0.06, chamfer: 0.03, material: eyeWhiteMaterial)
            eye.addChildNode(sclera)
            let pupil = box(0.095, 0.105, 0.05, chamfer: 0.02, material: pupilMaterial)
            pupil.position = SCNVector3(0, 0, 0.028)
            eye.addChildNode(pupil)
            let glint = SCNNode(geometry: SCNSphere(radius: 0.017))
            glint.geometry?.firstMaterial = glintMaterial
            glint.position = SCNVector3(0.020, 0.025, 0.050)
            eye.addChildNode(glint)
            head.addChildNode(eye)

            let ear = box(0.12, 0.16, 0.30, chamfer: 0.05, material: blackMaterial)
            ear.position = SCNVector3(side * 0.37, 0.20, 0.28)
            ear.eulerAngles = SCNVector3(0, 0, side * -0.45)
            head.addChildNode(ear)

            let horn = SCNNode(geometry: SCNCone(topRadius: 0.015, bottomRadius: 0.07, height: 0.18))
            horn.geometry?.firstMaterial = hornMaterial
            horn.position = SCNVector3(side * 0.19, 0.50, 0.30)
            horn.eulerAngles = SCNVector3(0, 0, side * -0.35)
            head.addChildNode(horn)
        }
    }

    private static func assembleTail(on tail: SCNNode) {
        let strand = box(0.075, 0.52, 0.075, chamfer: 0.03, material: blackMaterial)
        strand.position = SCNVector3(0, -0.26, 0)
        tail.addChildNode(strand)

        let tuft = box(0.14, 0.18, 0.13, chamfer: 0.05, material: blackMaterial)
        tuft.position = SCNVector3(0, -0.56, 0)
        tail.addChildNode(tuft)
    }

    /// Three billboarded "Z" planes that always face the camera; the wanderer moves and fades
    /// them while the cow is asleep.
    private static func makeSleepMarks() -> [SCNNode] {
        (0..<3).map { _ in
            let plane = SCNPlane(width: 0.26, height: 0.33)
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = CowTextures.sleepZ()
            material.blendMode = .alpha
            material.writesToDepthBuffer = false
            material.isDoubleSided = true
            plane.firstMaterial = material

            let node = SCNNode(geometry: plane)
            node.constraints = [SCNBillboardConstraint()]
            node.opacity = 0
            node.name = "sleepMark"
            node.position = SCNVector3(0.32, 1.30, 0.80)
            return node
        }
    }

    // MARK: - Geometry and materials

    private static func box(_ width: CGFloat, _ height: CGFloat, _ length: CGFloat,
                            chamfer: CGFloat, material: SCNMaterial) -> SCNNode {
        let geometry = SCNBox(width: width, height: height, length: length, chamferRadius: chamfer)
        geometry.firstMaterial = material
        return SCNNode(geometry: geometry)
    }

    private static func material(_ color: NSColor, roughness: CGFloat = 0.82) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color
        material.metalness.contents = 0.0
        material.roughness.contents = roughness
        material.locksAmbientWithDiffuse = true
        return material
    }

    private static let hideMaterial: SCNMaterial = {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = CowTextures.hide()
        material.metalness.contents = 0.0
        material.roughness.contents = 0.80
        material.locksAmbientWithDiffuse = true
        return material
    }()

    private static let whiteMaterial = material(NSColor(srgbRed: 0.972, green: 0.965, blue: 0.945, alpha: 1))
    private static let blackMaterial = material(NSColor(srgbRed: 0.106, green: 0.098, blue: 0.114, alpha: 1), roughness: 0.78)
    private static let hoofMaterial = material(NSColor(srgbRed: 0.204, green: 0.188, blue: 0.208, alpha: 1), roughness: 0.55)
    private static let pinkMaterial = material(NSColor(srgbRed: 0.957, green: 0.639, blue: 0.667, alpha: 1), roughness: 0.75)
    private static let nostrilMaterial = material(NSColor(srgbRed: 0.812, green: 0.451, blue: 0.494, alpha: 1), roughness: 0.7)
    private static let hornMaterial = material(NSColor(srgbRed: 0.937, green: 0.886, blue: 0.749, alpha: 1), roughness: 0.6)
    private static let eyeWhiteMaterial = material(NSColor(white: 1.0, alpha: 1), roughness: 0.25)
    private static let pupilMaterial = material(NSColor(srgbRed: 0.055, green: 0.051, blue: 0.063, alpha: 1), roughness: 0.18)
    private static let glintMaterial = material(NSColor(white: 1.0, alpha: 1), roughness: 0.1)
}
