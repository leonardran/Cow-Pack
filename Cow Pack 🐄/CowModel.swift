//
//  CowModel.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit
import simd

/// The cow on the desktop: the USDZ model in Resources/models, scaled and stood on the ground.
///
/// The hierarchy is always root (position, heading) -> rig (lean, poses) -> figure (the look,
/// scaled to size), with head and tail as empty pivots the wanderer poses. The model itself is
/// drawn exactly as it was exported: no mesh is cut up or altered.
final class CowModel {

    enum Size {
        /// The model is scaled to this height.
        static let height: CGFloat = 1.81
        /// The length of the cow, used to place the head and tail pivots.
        static let bodyLength: CGFloat = 2.00
    }

    let variant: CowVariant
    private let bundle: Bundle
    /// Placed on the desktop: position and heading only.
    let root = SCNNode()
    /// Carries the figure so it can lean and pose without moving the cow's place on the desktop.
    let rig = SCNNode()
    /// Everything visible; scaling this resizes the cow.
    let figure = SCNNode()
    /// Pivot at the neck, so the head can nod.
    let head = SCNNode()
    /// Pivot at the tail base, so the tail can sway.
    let tail = SCNNode()
    /// The collar around her neck, and the hinge the bell hangs from.
    let bellPivot = SCNNode()
    /// The model's own leg joints, in the order front-left, front-right, back-left, back-right,
    /// when its skeleton exposes them. Empty for a model that is drawn as one piece.
    private(set) var legs: [SCNNode]
    /// The skeleton built around a single mesh, which steps her legs without cutting it up.
    private var legRig: LegRig?
    /// Rest rotations keep the skeleton's joints in their authored pose between steps.
    private(set) var legRestAngles: [SCNVector3] = []
    /// The little Z's that drift up while the cow sleeps.
    let zMarks: [SCNNode]
    /// The name plate that floats above her, once she has been given a name.
    private let nameTag = SCNNode()
    /// The bubble she talks in, floating above her head.
    private let speech = SCNNode()
    /// How solid the bubble is drawn: the wanderer fades it in and out.
    var speechOpacity: Float = 0 {
        didSet { speech.opacity = CGFloat(min(1, max(0, speechOpacity))) }
    }

    /// True when the look has limb joints that can be posed independently.
    private(set) var hasLimbs: Bool
    /// How far the legs swing while the cow is carried.
    private(set) var legSwing: Float = 0.85
    /// The imported model node, so it can be turned and scaled from the settings page.
    private var importedNode: SCNNode?
    private var baseScale: CGFloat = 1
    private var turnDegrees: Double = 0
    private var nudge: CGFloat = 1
    /// False when the model could not be loaded.
    private(set) var loaded = true
    /// True for models placed by a skeleton rather than by their geometry bounds.
    private(set) var isSkinned = false

    init(variant: CowVariant = .cow, bundle: Bundle = .main) {
        self.variant = variant
        self.bundle = bundle
        legs = []
        hasLimbs = false
        zMarks = CowModel.makeSleepMarks()

        root.name = "cowRoot"
        root.addChildNode(rig)
        rig.addChildNode(figure)

        nameTag.name = "namePlate"
        nameTag.isHidden = true
        nameTag.constraints = [SCNBillboardConstraint()]
        root.addChildNode(nameTag)

        speech.constraints = [SCNBillboardConstraint()]
        speech.opacity = 0
        speech.renderingOrder = 20
        root.addChildNode(speech)

        buildImported(variant.resource)
        buildBell()

        legRestAngles = legs.map(\.eulerAngles)
        zMarks.forEach { root.addChildNode($0) }
    }

    /// Resizes the cow without touching its position, heading or animation.
    func setScale(_ factor: CGFloat) {
        baseScale = factor
        applyFigureScale()
        layoutNameTag()
        layoutSpeech()
    }

    /// Puts what she is saying in a bubble over her head, where the wanderer fades it in and out.
    func say(_ text: String) {
        guard let bubble = CowTextures.speechBubble(text) else { return }

        let plane = SCNPlane(width: bubble.size.width / Self.bubblePointsPerUnit,
                             height: bubble.size.height / Self.bubblePointsPerUnit)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = bubble.image
        material.blendMode = .alpha
        material.writesToDepthBuffer = false
        material.isDoubleSided = true
        plane.firstMaterial = material

        speech.geometry = plane
        layoutSpeech()
    }

    /// The bubble hangs above her head, clear of her name plate if she has one.
    private func layoutSpeech() {
        guard let geometry = speech.geometry else { return }
        let scale = max(0.85, figureScale)
        speech.scale = SCNVector3(scale, scale, scale)
        let half = (geometry.boundingBox.max.y - geometry.boundingBox.min.y) / 2
        speech.position = SCNVector3(0, CGFloat(Size.height) * figureScale + 0.62 + half * scale, 0)
    }

    /// How many pixels of a drawn bubble make one scene unit.
    private static let bubblePointsPerUnit: CGFloat = 200

    /// Gives her a name, shown on a small plate floating above her; no name, no plate.
    func setName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let image = CowTextures.nameTag(trimmed) else {
            nameTag.isHidden = true
            nameTag.geometry = nil
            return
        }

        let plane = SCNPlane(width: 1.1, height: 0.275)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = image
        material.blendMode = .alpha
        material.writesToDepthBuffer = false
        material.isDoubleSided = true
        plane.firstMaterial = material

        nameTag.geometry = plane
        nameTag.isHidden = false
        layoutNameTag()
    }

    /// The plate hangs just above her head and grows with her.
    private func layoutNameTag() {
        let scale = max(0.80, figureScale)
        nameTag.scale = SCNVector3(scale, scale, scale)
        nameTag.position = SCNVector3(0, CGFloat(Size.height) * figureScale + 0.30, 0)
    }

    /// How big she is drawn, which the name plate follows.
    private var figureScale: CGFloat { baseScale * nudge }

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

    // MARK: - The model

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
            // Stand it on the ground, centre it, and scale it to the cow's height.
            let height = box.high.y - box.low.y
            let scale = height > 0.001 ? Size.height / height : 1
            model.scale = SCNVector3(scale, scale, scale)
            model.position = SCNVector3(-(box.low.x + box.high.x) / 2 * scale,
                                        -box.low.y * scale,
                                        -(box.low.z + box.high.z) / 2 * scale)
        }
        model.eulerAngles = SCNVector3(0, variant.yawOffset, 0)
        importedNode = model

        // Use the authored skeleton joints where the model has them; otherwise bind the mesh to
        // a small skeleton of our own, so her legs step without the mesh being cut up.
        if isSkinned, let bones = CowModel.legBones(in: model) {
            legs = bones
            hasLimbs = true
            legSwing = 0.85
        } else if !isSkinned, let rig = CowModel.buildLegRig(in: model, tuning: variant.rig) {
            legRig = rig
            hasLimbs = true
        }

        // Empty pivots, so the body poses have somewhere to go.
        head.position = SCNVector3(0, Size.height * 0.72, Size.bodyLength * 0.45)
        tail.position = SCNVector3(0, Size.height * 0.66, -Size.bodyLength * 0.45)
        figure.addChildNode(head)
        figure.addChildNode(tail)
        figure.addChildNode(model)
    }

    // MARK: - The leg skeleton

    /// The rig that steps the model's own legs by hand: the pivots, the per-vertex weights and
    /// the rest shape. Nothing is cut out of the mesh; its vertices are bent instead.
    private struct LegRig {
        let target: SCNNode
        let geometry: SCNGeometry
        /// Every vertex and normal of the mesh, in its own space, as it was exported.
        let vertices: [SIMD3<Float>]
        let normals: [SIMD3<Float>]?
        /// Where each leg turns: a hip inside her body and a knee halfway down the leg.
        let hips: [SIMD3<Float>]
        let knees: [SIMD3<Float>]
        /// The top of each hoof: the point the foot turns on so its sole can stay level.
        let ankles: [SIMD3<Float>]
        /// The two bones of each leg, in the mesh's own space, so a hoof can be placed by folding
        /// them instead of swinging the whole leg rigidly from the hip.
        let thighs: [Float]
        let shanks: [Float]
        /// The base of her neck, which her head turns on.
        let neck: SIMD3<Float>
        /// Her tail's base, and the two ears: the points they swing from.
        let tailBase: SIMD3<Float>
        let ears: [SIMD3<Float>]
        /// The model's left-right axis, its up axis and its forward axis, in the mesh's own space.
        let axis: SIMD3<Float>
        let upAxis: SIMD3<Float>
        let forwardAxis: SIMD3<Float>
        /// Body, hip, knee and head weight for every vertex, and which leg it belongs to.
        let weights: [Float]
        let legs: [UInt8]
        /// Her middle, which her front half turns and dips on, and the middle of her belly.
        let spineCentre: SIMD3<Float>
        let bellyCentre: SIMD3<Float>
        /// How much of the front half and of the belly each vertex is.
        let shoulderWeights: [Float]
        let bellyWeights: [Float]
        /// How far down her tail each vertex is: 0 where it meets her rump, 1 at its tip.
        let tailWeights: [Float]
        let earWeights: [Float]
        let earSides: [UInt8]
        /// How much of each vertex is the hoof itself, whose sole is kept level as she steps.
        let ankleWeights: [Float]
        var deformed: Bool
        /// The angles the mesh was last deformed for, so a held pose is not rebuilt every frame.
        var lastPose: [Float] = []
    }

    /// The stride each leg starts its step at: a four-beat cow walk, left hind, left fore, right
    /// hind, right fore, in the order front-left, front-right, back-left, back-right.
    private static let legPhases: [Float] = [0.25, 0.75, 0, 0.5]
    /// A trot is two beats, not four: her diagonal pairs move together, front-left with back-right.
    private static let trotPhases: [Float] = [0, 0.5, 0.5, 0]

    /// How far a hip swings forward and back at the ends of its step, in radians.
    private static let stepReach: Float = 0.42
    /// The share of the stride a hoof stays on the ground; the rest of it is in the air.
    private static let stepDuty: Float = 0.62
    /// A trot spends less of the stride on the ground, which leaves her briefly in the air between
    /// one diagonal pair and the other.
    private static let trotDuty: Float = 0.44
    /// How high a hoof lifts through its swing, as a share of its leg's length.
    private static let stepLift: Float = 0.14
    private static let trotLift: Float = 0.20

    /// The stride each leg starts its step at, part way from a four-beat walk to a two-beat trot.
    private static func phases(trot: Float) -> [Float] {
        guard trot > 0.001 else { return legPhases }
        return (0..<4).map { legPhases[$0] + (trotPhases[$0] - legPhases[$0]) * trot }
    }

    /// Binds the mesh to a small skeleton of hips and knees. Returns nil when the mesh does not
    /// clearly stand on four legs, and the model is then only posed as a whole.
    private static func buildLegRig(in model: SCNNode, tuning: CowRigTuning) -> LegRig? {
        guard let overall = bounds(of: model) else { return nil }
        let lowX = Float(overall.low.x), highX = Float(overall.high.x)
        let lowY = Float(overall.low.y), highY = Float(overall.high.y)
        let lowZ = Float(overall.low.z), highZ = Float(overall.high.z)
        let height = highY - lowY
        let width = highX - lowX
        guard height > 0.01, width > 0.01 else { return nil }

        // The node carrying the body of the mesh; the eyes and trims stay where they are.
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

        let local = vertexPositions(of: vertexSource)
        guard local.count > 3 else { return nil }

        // Everything is worked out in the model's own space, where +y is up and +z is forward.
        var points = [SIMD3<Float>]()
        points.reserveCapacity(local.count)
        for position in local {
            let converted = target.convertPosition(SCNVector3(CGFloat(position.x),
                                                               CGFloat(position.y),
                                                               CGFloat(position.z)), to: model)
            points.append(SIMD3(Float(converted.x), Float(converted.y), Float(converted.z)))
        }

        // The four hooves: the sole of each foot, which is the lowest part of each quadrant around her
        // body. Averaging everything low in a quadrant drags the foot towards the belly between the
        // legs, and on a long-bodied model that set the front feet back under her ribs.
        let centreX = (lowX + highX) / 2
        let centreZ = (lowZ + highZ) / 2
        let soleLimit = lowY + height * 0.06
        var lowest: [Int: (y: Float, x: Float, z: Float)] = [:]
        for point in points {
            let quadrant = (point.x > centreX ? 1 : 0) + (point.z > centreZ ? 2 : 0)
            if let current = lowest[quadrant], current.y <= point.y { continue }
            lowest[quadrant] = (point.y, point.x, point.z)
        }
        guard lowest.count == 4 else { return nil }

        // Front-left, front-right, back-left, back-right: the front pair goes first, where the head
        // is, so the wanderer poses the pair at the front of the cow as the front legs. Each foot is
        // the low vertices lying within a hoof's width of its lowest point.
        let footReach = width * 0.08
        var hooves = [SIMD3<Float>]()
        for quadrant in [2, 3, 0, 1] {
            guard let corner = lowest[quadrant] else { return nil }
            var sumX: Float = 0
            var sumZ: Float = 0
            var count: Float = 0
            for point in points where point.y <= soleLimit {
                let pointQuadrant = (point.x > centreX ? 1 : 0) + (point.z > centreZ ? 2 : 0)
                guard pointQuadrant == quadrant else { continue }
                let dx = point.x - corner.x
                let dz = point.z - corner.z
                guard dx * dx + dz * dz <= footReach * footReach else { continue }
                sumX += point.x
                sumZ += point.z
                count += 1
            }
            guard count > 2 else { return nil }
            hooves.append(SIMD3(sumX / count, 0, sumZ / count))
        }

        // How wide each leg is, so every vertex of a hoof follows it and not just its middle:
        // a radius measured from the hoof's own vertices, with a soft edge beyond them.
        var spreads = [Float](repeating: 0, count: 4)
        for point in points where point.y <= soleLimit {
            let key = (point.x > centreX ? 1 : 0) + (point.z > centreZ ? 2 : 0)
            guard let index = [2: 0, 3: 1, 0: 2, 1: 3][key] else { continue }
            let hoof = hooves[index]
            let dx = point.x - hoof.x
            let dz = point.z - hoof.z
            spreads[index] = max(spreads[index], (dx * dx + dz * dz).squareRoot())
        }

        // The joints: hips at the top of each leg and knees halfway down, with a soft radius
        // around each leg so only that leg's vertices follow it.
        let kneeHeight = lowY + height * Float(tuning.kneeHeight)
        let kneeBand = height * 0.05

        // Every leg is a thin column that widens into her body at its own height. The underside of
        // her belly lies between the legs, low down, and must stay behind with the body: a leg that
        // reaches into it drags it about and pulls her underside out of shape with every step.
        var tops = [Float](repeating: lowY + height * 0.4, count: 4)
        var innerRadii = [Float](repeating: width * 0.05, count: 4)
        var outerRadii = [Float](repeating: width * 0.07, count: 4)
        let bands = 22
        let bandHeight = height * 0.55 / Float(bands)
        let reach = max(0.08, width * 0.16)

        for index in 0..<4 {
            let hoof = hooves[index]
            var extents = [Float](repeating: 0, count: bands)
            for band in 0..<bands {
                let low = lowY + bandHeight * Float(band)
                let high = low + bandHeight
                var minX = Float.greatestFiniteMagnitude, maxX = -Float.greatestFiniteMagnitude
                var minZ = Float.greatestFiniteMagnitude, maxZ = -Float.greatestFiniteMagnitude
                for point in points where point.y >= low && point.y < high {
                    let dx = point.x - hoof.x
                    let dz = point.z - hoof.z
                    guard dx * dx + dz * dz <= reach * reach else { continue }
                    minX = min(minX, point.x); maxX = max(maxX, point.x)
                    minZ = min(minZ, point.z); maxZ = max(maxZ, point.z)
                }
                guard minX.isFinite else { continue }
                extents[band] = max(maxX - minX, maxZ - minZ)
            }

            // How wide each leg's hoof is, from the lowest vertices of that leg: this keeps the
            // foot whole without ever taking hold of the body above it.
            var thickness: Float = 0
            // foot whole without ever taking hold of the body above it.
            for band in 0..<min(5, bands) { thickness = max(thickness, extents[band]) }
            innerRadii[index] = max(thickness * 0.62, width * 0.036)
            outerRadii[index] = max(thickness * 0.80, width * 0.044)

            // How far up the thin column reaches before it widens into her body.
            var top = lowY + bandHeight * Float(min(4, bands))
            for band in 4..<bands {
                if extents[band] > thickness * 1.9 { break }
                top = lowY + bandHeight * Float(band + 1)
            }
            tops[index] = min(top, lowY + height * 0.40)
        }

        // Her head and neck: the front of the mesh, above her chest and behind the muzzle.
        let depth = highZ - lowZ
        let neckLow = lowZ + depth * Float(tuning.neckLow)
        let neckHigh = lowZ + depth * Float(tuning.neckHigh)
        let chestLow = lowY + height * Float(tuning.chestLow)
        let chestHigh = lowY + height * Float(tuning.chestHigh)
        let neckZ = lowZ + depth * Float(tuning.neckDepth)
        let neckY = lowY + height * Float(tuning.neckHeight)

        // The per-vertex weights: her body stays put, her legs follow their hip and their knee.
        var weights = [Float]()
        var legs = [UInt8]()
        var tailWeights = [Float]()
        var earWeights = [Float]()
        var earSides = [UInt8]()
        var shoulderWeights = [Float]()
        var bellyWeights = [Float]()
        var ankleWeights = [Float]()
        weights.reserveCapacity(points.count * 4)
        legs.reserveCapacity(points.count)
        tailWeights.reserveCapacity(points.count)
        earWeights.reserveCapacity(points.count)
        earSides.reserveCapacity(points.count)
        ankleWeights.reserveCapacity(points.count)

        for point in points {
            var legWeight: Float = 0
            var legIndex = 0
            var soleWeight: Float = 0
            var soleIndex = 0
            for (index, hoof) in hooves.enumerated() {
                let dx = point.x - hoof.x
                let dz = point.z - hoof.z
                let along = (dx * dx + dz * dz).squareRoot() / max(0.01, spreads[index])
                let vertical = 1 - smoothstep(tops[index] - height * 0.05, tops[index] + height * 0.01, point.y)
                let weight = (1 - smoothstep(0.70, 1.05, along)) * vertical
                if weight > legWeight {
                    legWeight = weight
                    legIndex = index
                }

                // The sole of a hoof is one piece of horn: every vertex of it moves with that hoof,
                // out to its rim. Blended like the leg above, the rim stayed behind with her body
                // and the foot stretched and tipped with every step.
                let onTheGround = 1 - smoothstep(soleLimit, soleLimit + height * 0.05, point.y)
                let wholeFoot = 1 - smoothstep(1.10, 1.45, along)
                let sole = onTheGround * wholeFoot * vertical
                if sole > soleWeight {
                    soleWeight = sole
                    soleIndex = index
                }
            }
            if soleWeight > legWeight {
                legWeight = soleWeight
                legIndex = soleIndex
            }

            // Her head and the top of her neck turn on her neck, clear of her chest and legs.
            let headPart = smoothstep(neckLow, neckHigh, point.z) * smoothstep(chestLow, chestHigh, point.y)
            let head = min(1, max(0, headPart))

            // A soft edge on the circle, not a hard change of weight across it: everything that
            // belongs to this leg moves together, and the edge only thins out where the leg itself
            // stops. That is what keeps a hoof from tearing into strips.
            let leg = min(1, max(0, legWeight)) * (1 - head)
            let hipPart = smoothstep(kneeHeight - kneeBand, kneeHeight + kneeBand, point.y)
            weights.append((1 - leg) * (1 - head))
            weights.append(leg * hipPart)
            weights.append(leg * (1 - hipPart))
            weights.append(head)
            legs.append(UInt8(legIndex))
            ankleWeights.append(min(1, max(0, soleWeight)) * (1 - head))

            // Her tail is the thin strip of mesh that hangs behind her rump. It is measured along
            // its length, so it curves after her instead of swinging like a stick: nothing at the
            // root, the full swing at its tip.
            let fromBack = (point.z - lowZ) / depth
            let atBack = 1 - smoothstep(0.10, 0.17, fromBack)
            let onMiddle = 1 - smoothstep(width * 0.05, width * 0.11, abs(point.x))
            let aboveGround = smoothstep(lowY + height * 0.20, lowY + height * 0.30, point.y)
            let downTheTail = min(1, max(0, (lowY + height * 0.795 - point.y) / (height * 0.42)))
            tailWeights.append(atBack * onMiddle * aboveGround * downTheTail)

            // Her ears are what reaches out to the sides at the top of her head, ahead of her neck.
            let outToTheSide = smoothstep(width * 0.15, width * 0.24, abs(point.x))
            let upHigh = smoothstep(lowY + height * 0.79, lowY + height * 0.86, point.y)
            let atTheHead = smoothstep(0.78, 0.83, fromBack) * (1 - smoothstep(0.93, 0.97, fromBack))
            earWeights.append(outToTheSide * upHigh * atTheHead)
            earSides.append(point.x < 0 ? 0 : 1)

            // Her front half, which turns and dips a little against her back half as she walks,
            // and the soft middle of her belly, which swells with a breath.
            shoulderWeights.append(smoothstep(0.35, 0.75, fromBack) * (1 - leg) * (1 - head))
            let bellyAlong = smoothstep(0.30, 0.45, fromBack) * (1 - smoothstep(0.62, 0.80, fromBack))
            let bellyUp = smoothstep(lowY + height * 0.18, lowY + height * 0.34, point.y)
                * (1 - smoothstep(lowY + height * 0.62, lowY + height * 0.78, point.y))
            bellyWeights.append(bellyAlong * bellyUp * (1 - leg) * (1 - head))
        }

        // The mesh's own space, where the pivots and the swing axis live, and its rest normals.
        var vertices = [SIMD3<Float>]()
        vertices.reserveCapacity(local.count)
        for position in local {
            vertices.append(SIMD3(Float(position.x), Float(position.y), Float(position.z)))
        }

        var hips = [SIMD3<Float>]()
        var knees = [SIMD3<Float>]()
        for (index, hoof) in hooves.enumerated() {
            let hip = target.convertPosition(SCNVector3(CGFloat(hoof.x), CGFloat(tops[index]), CGFloat(hoof.z)),
                                              from: model)
            let knee = target.convertPosition(SCNVector3(CGFloat(hoof.x), CGFloat(kneeHeight), CGFloat(hoof.z)),
                                               from: model)
            hips.append(SIMD3(Float(hip.x), Float(hip.y), Float(hip.z)))
            knees.append(SIMD3(Float(knee.x), Float(knee.y), Float(knee.z)))
        }

        // The two bones of each leg, measured in the mesh's own space: hip to knee, and knee to
        // the ground. Placing a hoof by folding them is what keeps it on the ground it steps on.
        var thighs = [Float]()
        var shanks = [Float]()
        for (index, hoof) in hooves.enumerated() {
            let ground = target.convertPosition(SCNVector3(CGFloat(hoof.x), CGFloat(lowY), CGFloat(hoof.z)),
                                                from: model)
            let foot = SIMD3(Float(ground.x), Float(ground.y), Float(ground.z))
            let thigh = simd_length(hips[index] - knees[index])
            let shank = simd_length(knees[index] - foot)
            guard thigh > 0.0001, shank > 0.0001 else { return nil }
            thighs.append(thigh)
            shanks.append(shank)
        }

        // The top of each hoof, where the foot turns so its sole can stay level as she steps.
        var ankles = [SIMD3<Float>]()
        for hoof in hooves {
            let ankle = target.convertPosition(SCNVector3(CGFloat(hoof.x),
                                                          CGFloat(lowY + height * 0.055),
                                                          CGFloat(hoof.z)),
                                               from: model)
            ankles.append(SIMD3(Float(ankle.x), Float(ankle.y), Float(ankle.z)))
        }

        let neck = target.convertPosition(SCNVector3(0, CGFloat(neckY), CGFloat(neckZ)), from: model)

        // Her middle and her belly, in the mesh's own space.
        let middle = target.convertPosition(SCNVector3(0, CGFloat(lowY + height * 0.62),
                                                       CGFloat(lowZ + depth * 0.50)), from: model)
        let belly = target.convertPosition(SCNVector3(0, CGFloat(lowY + height * 0.45),
                                                      CGFloat(lowZ + depth * 0.55)), from: model)

        // Her tail swings from where it leaves her rump, and each ear from where it meets her head.
        let tailAnchor = target.convertPosition(SCNVector3(0,
                                                           CGFloat(lowY + height * 0.795),
                                                           CGFloat(lowZ + depth * 0.135)),
                                                from: model)
        var earAnchors = [SIMD3<Float>]()
        for side in [-1.0, 1.0] {
            let ear = target.convertPosition(SCNVector3(CGFloat(side * Double(width * 0.18)),
                                                        CGFloat(lowY + height * 0.85),
                                                        CGFloat(lowZ + depth * 0.845)),
                                             from: model)
            earAnchors.append(SIMD3(Float(ear.x), Float(ear.y), Float(ear.z)))
        }

        let across = target.convertVector(SCNVector3(1, 0, 0), from: model)
        let axis = SIMD3<Float>(Float(across.x), Float(across.y), Float(across.z))
        let length = (axis.x * axis.x + axis.y * axis.y + axis.z * axis.z).squareRoot()

        let upwards = target.convertVector(SCNVector3(0, 1, 0), from: model)
        let up = SIMD3<Float>(Float(upwards.x), Float(upwards.y), Float(upwards.z))
        let upLength = (up.x * up.x + up.y * up.y + up.z * up.z).squareRoot()

        var restNormals: [SIMD3<Float>]?
        if let normalSource = geometry.sources(for: .normal).first,
           normalSource.bytesPerComponent == 4,
           normalSource.componentsPerVector == 3 {
            restNormals = vertexPositions(of: normalSource)
        }

        return LegRig(target: target,
                      geometry: geometry,
                      vertices: vertices,
                      normals: restNormals,
                      hips: hips,
                      knees: knees,
                      ankles: ankles,
                      thighs: thighs,
                      shanks: shanks,
                      neck: SIMD3(Float(neck.x), Float(neck.y), Float(neck.z)),
                      tailBase: SIMD3(Float(tailAnchor.x), Float(tailAnchor.y), Float(tailAnchor.z)),
                      ears: earAnchors,
                      axis: length > 0.0001 ? axis / length : SIMD3(1, 0, 0),
                      upAxis: upLength > 0.0001 ? up / upLength : SIMD3(0, 1, 0),
                      forwardAxis: simd_normalize(simd_cross(length > 0.0001 ? axis / length : SIMD3(1, 0, 0),
                                                             upLength > 0.0001 ? up / upLength : SIMD3(0, 1, 0))),
                      weights: weights,
                      legs: legs,
                      spineCentre: SIMD3(Float(middle.x), Float(middle.y), Float(middle.z)),
                      bellyCentre: SIMD3(Float(belly.x), Float(belly.y), Float(belly.z)),
                      shoulderWeights: shoulderWeights,
                      bellyWeights: bellyWeights,
                      tailWeights: tailWeights,
                      earWeights: earWeights,
                      earSides: earSides,
                      ankleWeights: ankleWeights,
                      deformed: false)
    }

    /// Where one hoof is in the stride: how far behind her hip it sits and how high it is held,
    /// both as shares of its leg's length. On the ground it sweeps steadily back past her as her
    /// weight crosses it; in the air it folds up and swings forward to land in front of her.
    private static func hoof(phase: Float, reach: Float, lift: Float, duty: Float) -> (back: Float, up: Float) {
        let stride = phase - floor(phase)
        if stride < duty {
            let stance = stride / duty
            return (sin(reach * (2 * stance - 1)), 0)
        }
        let swing = (stride - duty) / (1 - duty)
        let eased = swing * swing * (3 - 2 * swing)
        return (sin(reach * (1 - 2 * eased)), sin(.pi * swing) * lift)
    }

    /// The hip and knee angles that put a hoof `back` behind and `lift` above the ground, both in
    /// the mesh's own units: two bones folding at the knee, so the hoof follows the ground instead
    /// of being swung away from it on a stiff leg.
    private static func legAngles(back: Float, lift: Float, thigh: Float, shank: Float) -> (hip: Float, knee: Float) {
        let total = thigh + shank
        let down = total - lift
        var span = (back * back + down * down).squareRoot()
        span = min(max(span, abs(thigh - shank) + 0.001), total - 0.001)
        let lean = atan2(back, max(down, 0.0001))
        let cosine = min(1, max(-1, (span * span - thigh * thigh - shank * shank) / (2 * thigh * shank)))
        let knee = acos(cosine)
        let fold = atan2(shank * sin(knee), thigh + shank * cos(knee))
        return (lean - fold, knee)
    }

    /// A smooth ramp from 0 at `edge0` to 1 at `edge1`.
    private static func smoothstep(_ edge0: Float, _ edge1: Float, _ value: Float) -> Float {
        guard edge1 > edge0 else { return value >= edge1 ? 1 : 0 }
        let t = min(1, max(0, (value - edge0) / (edge1 - edge0)))
        return t * t * (3 - 2 * t)
    }

    /// How large one unit of a node's own space is drawn in another's, so lengths measured in the
    /// mesh can be given to the desktop in its own units whatever size the cow is shown at.
    private static func worldScale(of node: SCNNode, to space: SCNNode) -> Float {
        let unit = node.convertVector(SCNVector3(1, 0, 0), to: space)
        let length = (Float(unit.x) * Float(unit.x)
            + Float(unit.y) * Float(unit.y)
            + Float(unit.z) * Float(unit.z)).squareRoot()
        return length > 0.0001 ? length : 1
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

    /// The same values as a geometry source, so a deformed mesh can be handed back to the scene.
    private static func source(_ values: [SIMD3<Float>], semantic: SCNGeometrySource.Semantic) -> SCNGeometrySource? {
        guard !values.isEmpty else { return nil }
        var data = Data(count: values.count * 12)
        data.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return }
            for (index, value) in values.enumerated() {
                let offset = index * 12
                base.storeBytes(of: value.x, toByteOffset: offset, as: Float.self)
                base.storeBytes(of: value.y, toByteOffset: offset + 4, as: Float.self)
                base.storeBytes(of: value.z, toByteOffset: offset + 8, as: Float.self)
            }
        }
        return SCNGeometrySource(data: data,
                                  semantic: semantic,
                                  vectorCount: values.count,
                                  usesFloatComponents: true,
                                  componentsPerVector: 3,
                                  bytesPerComponent: 4,
                                  dataOffset: 0,
                                  dataStride: 12)
    }

    // MARK: - Stepping

    /// Where in the walk cycle the legs are, and how much of the walk is happening at all.
    var stride: Float = 0
    var gaitAmount: Float = 0
    /// How far the legs are folded under her by her pose: 0 standing, 1 lying down.
    var legFold: Float = 0
    /// How far only her rear legs fold, for a dog-style sit: 0 standing, 1 sitting back on them.
    var rearFold: Float = 0
    /// How much longer her stride is than usual: 1 for her amble, more for a trot. Both the swing
    /// of her legs and the distance she covers in one step are measured from it.
    var strideReach: Float = 1
    /// How much of a trot she is in: 0 her four-beat walk, 1 a two-beat trot with her diagonal
    /// pairs together and a moment in the air between them.
    var trot: Float = 0
    /// How far her front half twists and dips against her back half, in radians, and how much her
    /// chest and belly swell with a breath.
    var spineTwist: Float = 0
    var spineFlex: Float = 0
    var bellyBreath: Float = 0
    /// How far each leg hangs from the swing of being carried, in radians, front-left first.
    var legDangle: [Float] = [0, 0, 0, 0]
    /// How far each leg is moved by dancing, in radians: her front legs go up like arms.
    var legDance: [Float] = [0, 0, 0, 0]
    /// How much she is held up in the air, which lets her legs dangle when she is carried,
    /// and the clock that times their sway.
    var airborne: Float = 0
    var carryClock: Float = 0
    /// How far her head is turned and tilted, in radians, on her neck.
    var headTurn: Float = 0
    var headTilt: Float = 0
    /// How far her head is squashed shut, which is how a blink reads on a single mesh.
    var headSquash: Float = 0
    /// Her tail, swinging side to side and lifted, in radians from where it hangs.
    var tailSwing: Float = 0
    var tailLift: Float = 0
    /// How far each ear is raised, and how far both ears swivel together.
    var earLeft: Float = 0
    var earRight: Float = 0
    var earTurn: Float = 0

    /// How far her body has to sink this frame so the hooves that carry her stay on the ground,
    /// in world units, with the small pitch and roll the four legs give her as they take her
    /// weight. The wanderer applies all three to her rig.
    private(set) var strideDrop: Float = 0
    private(set) var stridePitch: Float = 0
    private(set) var strideRoll: Float = 0
    /// How far she travels, in world units, for one full four-beat step of every leg. The
    /// wanderer measures her stride out in distance, so a hoof is never in the air too long.
    private(set) var worldStride: Float = 1.3

    /// Steps the legs: every hoof is placed on the ground, carried back under her and lifted
    /// forward again on a leg that folds at the knee, and her body sinks onto whichever hoof is
    /// reaching furthest, which is where the rise and fall of a walk comes from. Her mesh is
    /// deformed by hand and handed back as a new geometry, so nothing is cut out of it and nothing
    /// floats: standing still restores the model exactly as it was exported.
    func poseMesh(delta: Float) {
        guard let rig = legRig else { return }
        let walks = min(1, max(0, gaitAmount))
        let folding = min(1, max(0, legFold))
        let dangle: Float = min(1, max(0, airborne))
        let trotting = min(1, max(0, trot))
        let phases = Self.phases(trot: trotting)
        let duty = Self.stepDuty + (Self.trotDuty - Self.stepDuty) * trotting
        let reach = Self.stepReach * max(0.4, strideReach) * walks
        let lift = (Self.stepLift + (Self.trotLift - Self.stepLift) * trotting) * walks

        var hipAngles = [Float](repeating: 0, count: 4)
        var kneeAngles = [Float](repeating: 0, count: 4)
        // How far her body has to sink for each hoof that is on the ground to reach it.
        var sinks = [Float](repeating: 0, count: 4)

        // Where the ankle of a leg ends up when the hip and knee are folded to put its hoof
        // `back` behind and `up` above the ground, measured from the hip: the hoof's own travel,
        // and how far the leg has had to stretch to keep it on the ground.
        var ankleLengths = [Float](repeating: 0, count: 4)
        for index in 0..<4 {
            ankleLengths[index] = simd_length(rig.ankles[index] - rig.knees[index])
        }
        func ankle(back: Float, up: Float, _ index: Int) -> (z: Float, y: Float) {
            let thigh = rig.thighs[index]
            let total = thigh + rig.shanks[index]
            let angles = Self.legAngles(back: back * total, lift: up * total,
                                        thigh: thigh, shank: rig.shanks[index])
            let kneeZ = -sin(angles.hip) * thigh
            let kneeY = -cos(angles.hip) * thigh
            let shankAngle = angles.hip + angles.knee
            return (kneeZ - sin(shankAngle) * ankleLengths[index],
                    kneeY - cos(shankAngle) * ankleLengths[index])
        }

        for index in 0..<4 {
            let thigh = rig.thighs[index]
            let shank = rig.shanks[index]
            let total = thigh + shank
            let (back, up) = Self.hoof(phase: stride + phases[index], reach: reach, lift: lift, duty: duty)
            let angles = Self.legAngles(back: back * total, lift: up * total, thigh: thigh, shank: shank)

            // A planted hoof whose leg is stretched out to the side sits higher than it does at
            // rest, so her body has to sink by exactly that much for the hoof to stay on the
            // ground. The leg's own chain says how much, rather than a guess from the angle.
            if up < 0.0005 {
                let rest = -(thigh + ankleLengths[index])
                sinks[index] = max(0, ankle(back: back, up: 0, index).y - rest)
            } else {
                sinks[index] = 0
            }

            // Carried, her legs hang loose and swing about a little, each on its own timing.
            let step = Float(index)
            let sway = sin(carryClock * 3.1 + step * 1.9) * 0.14 * dangle
            let hangingKnee = (0.26 + sin(carryClock * 2.6 + step * 2.2) * 0.10) * dangle
            let dancing = index < legDance.count ? legDance[index] : 0
            // The rear legs fold on their own when she sits like a dog; the front ones stay put.
            let rearShare: Float = index >= 2 ? min(1, max(0, rearFold)) : 0
            let legShare = max(folding, rearShare)
            hipAngles[index] = angles.hip * (1 - legShare) - 0.42 * legShare + sway
                + (index < legDangle.count ? legDangle[index] : 0) * dangle
                + dancing
            kneeAngles[index] = angles.knee * (1 - legShare) + 0.95 * legShare + hangingKnee
                + (index < legDance.count ? abs(legDance[index]) * 1.5 : 0)
        }

        // Her stride and the sink of her body are measured in her mesh's own space, so they are
        // converted to the units of the desktop before the wanderer uses them.
        let unit = Self.worldScale(of: rig.target, to: root)
        // How far a hoof really travels backwards while it is planted, taken from the leg itself:
        // a straight leg cannot reach past its own length, so a hoof at the end of its step lands
        // short of the lean it was asked for. The wanderer measures her stride with this, so her
        // hooves stay on the ground they step on instead of skating over it. It is worked out for
        // the full swing she walks with, whatever part of a step she happens to be in.
        let plantedReach = sin(min(1.2, Self.stepReach * max(0.4, strideReach)))
        var sweep: Float = 0
        for index in 0..<4 {
            sweep += abs(ankle(back: plantedReach, up: 0, index).z
                         - ankle(back: -plantedReach, up: 0, index).z)
        }
        sweep /= 4
        worldStride = max(0.3, sweep * unit / duty)

        let deepest = sinks.max() ?? 0
        let front = (sinks[0] + sinks[1]) / 2
        let rear = (sinks[2] + sinks[3]) / 2
        let left = (sinks[0] + sinks[2]) / 2
        let right = (sinks[1] + sinks[3]) / 2
        let ease = min(1, max(0, delta) * 22)
        strideDrop += (deepest * unit - strideDrop) * ease
        stridePitch += ((front - rear) * unit * 0.35 - stridePitch) * ease
        strideRoll += ((left - right) * unit * 0.30 - strideRoll) * ease

        // Her head nods with her front legs, and her neck gives her the whole reach of a step.
        let nod = cos((stride + phases[0]) * 2 * .pi) * (0.06 + 0.04 * trotting) * walks
        let sway = sin((stride + phases[0]) * 2 * .pi) * 0.05 * walks
        let headYaw = min(0.9, max(-0.9, headTurn + sway))
        let headPitch = min(0.8, max(-0.8, headTilt + nod))
        let blink = min(0.6, max(0, headSquash))
        // Her tail hangs and swings; each ear lifts and flicks on its own, and both swivel.
        let tailSwing = min(1.0, max(-1.0, self.tailSwing))
        let tailLift = min(1.0, max(-1.0, self.tailLift))
        let earLeft = min(0.7, max(-0.7, self.earLeft))
        let earRight = min(0.7, max(-0.7, self.earRight))
        let earTurn = min(0.6, max(-0.6, self.earTurn))
        let spineTwist = min(0.4, max(-0.4, self.spineTwist))
        let spineFlex = min(0.3, max(-0.3, self.spineFlex))
        let bellyBreath = min(1, max(0, self.bellyBreath))

        // Standing still with straight legs is exactly the model as it was exported.
        var pose = hipAngles + kneeAngles
        pose.append(contentsOf: [headYaw, headPitch, blink, tailSwing, tailLift, earLeft, earRight,
                                 earTurn, spineTwist, spineFlex, bellyBreath])
        let standing = pose.allSatisfy { abs($0) < 0.002 }
        if standing {
            if rig.deformed {
                rig.target.geometry = rig.geometry
                legRig?.deformed = false
                legRig?.lastPose = pose
            }
            return
        }

        // A held pose, such as sitting down, only has to be handed to the scene once.
        let changed = pose.count != rig.lastPose.count
            || zip(pose, rig.lastPose).contains { abs($0 - $1) > 0.0008 }
        guard changed else { return }

        let hipRotations = hipAngles.map { simd_quatf(angle: $0, axis: rig.axis) }
        let kneeRotations = kneeAngles.map { simd_quatf(angle: $0, axis: rig.axis) }
        var kneePivots = [SIMD3<Float>](repeating: .zero, count: 4)
        for index in 0..<4 {
            kneePivots[index] = rig.hips[index] + hipRotations[index].act(rig.knees[index] - rig.hips[index])
        }

        // The ankle of each leg, at the top of its hoof. Walking, the hoof is carried by the ankle
        // but kept level, so the sole lies on the ground it stands on instead of tipping with the
        // shank. A leg she folds under herself — sitting or lying down — follows the leg itself.
        let levelShare = walks
        var anklePivots = [SIMD3<Float>](repeating: .zero, count: 4)
        for index in 0..<4 {
            let spin = hipRotations[index] * kneeRotations[index]
            anklePivots[index] = kneePivots[index] + spin.act(rig.ankles[index] - rig.knees[index])
        }

        let headSpin = simd_quatf(angle: headYaw, axis: rig.upAxis)
            * simd_quatf(angle: headPitch, axis: rig.axis)

        // Her ears lift and turn: they follow her head, so they are turned about the points they
        // join it at.
        let earSpins = [earTurn, earTurn].enumerated().map { index, turn in
            simd_quatf(angle: turn, axis: rig.upAxis)
                * simd_quatf(angle: index == 0 ? -earLeft : earRight, axis: rig.forwardAxis)
        }
        let earPivots = (0..<2).map { side in
            rig.neck + headSpin.act(rig.ears[side] - rig.neck)
        }

        let count = rig.vertices.count
        var points = [SIMD3<Float>](repeating: .zero, count: count)
        for index in 0..<count {
            let vertex = rig.vertices[index]
            let body = rig.weights[index * 4]
            let hipWeight = rig.weights[index * 4 + 1]
            let kneeWeight = rig.weights[index * 4 + 2]
            let headWeight = rig.weights[index * 4 + 3]
            let leg = Int(rig.legs[index])

            var moved = vertex * body
            if hipWeight > 0.0001 {
                moved += (rig.hips[leg] + hipRotations[leg].act(vertex - rig.hips[leg])) * hipWeight
            }
            if kneeWeight > 0.0001 {
                let spin = hipRotations[leg] * kneeRotations[leg]
                let folded = kneePivots[leg] + spin.act(vertex - rig.knees[leg])
                let level = anklePivots[leg] + (vertex - rig.ankles[leg])
                let foot = rig.ankleWeights[index] * levelShare
                moved += (folded * (1 - foot) + level * foot) * kneeWeight
            }
            if headWeight > 0.0001 {
                let relative = vertex - rig.neck
                let closed = SIMD3<Float>(relative.x, relative.y * (1 - blink), relative.z)
                moved += (rig.neck + headSpin.act(closed)) * headWeight
            }
            let bend = rig.tailWeights[index]
            if bend > 0.0001 {
                // A little further round the swing for every step down her tail, which is what
                // makes it curving and loose rather than a stick turning on a hinge.
                let spin = simd_quatf(angle: tailSwing * bend, axis: rig.forwardAxis)
                    * simd_quatf(angle: tailLift * bend, axis: rig.axis)
                moved = rig.tailBase + spin.act(moved - rig.tailBase)
            }
            let earWeight = rig.earWeights[index]
            if earWeight > 0.0001 {
                let side = Int(rig.earSides[index])
                let anchor = earPivots[side]
                moved += (anchor + earSpins[side].act(moved - anchor) - moved) * earWeight
            }

            // Her front half twisting and dipping against her back half, more the further forward
            // it is, and her belly swelling out with a breath.
            let shoulder = rig.shoulderWeights[index]
            if shoulder > 0.0001, abs(spineTwist) > 0.0001 || abs(spineFlex) > 0.0001 {
                let spin = simd_quatf(angle: spineTwist * shoulder, axis: rig.upAxis)
                    * simd_quatf(angle: spineFlex * shoulder, axis: rig.axis)
                moved = rig.spineCentre + spin.act(moved - rig.spineCentre)
            }
            let belly = rig.bellyWeights[index]
            if belly > 0.0001, bellyBreath > 0.0001 {
                moved += (moved - rig.bellyCentre) * bellyBreath * 0.06 * belly
            }
            points[index] = moved
        }

        var movedNormals = [SIMD3<Float>]()
        if let restNormals = rig.normals {
            movedNormals.reserveCapacity(count)
            for index in 0..<count {
                let body = rig.weights[index * 4]
                let hipWeight = rig.weights[index * 4 + 1]
                let kneeWeight = rig.weights[index * 4 + 2]
                let headWeight = rig.weights[index * 4 + 3]
                let leg = Int(rig.legs[index])
                let rest = restNormals[index]

                var normal = rest * body
                if hipWeight > 0.0001 { normal += hipRotations[leg].act(rest) * hipWeight }
                if kneeWeight > 0.0001 {
                    let spun = (hipRotations[leg] * kneeRotations[leg]).act(rest)
                    let foot = rig.ankleWeights[index] * levelShare
                    normal += (spun * (1 - foot) + rest * foot) * kneeWeight
                }
                if headWeight > 0.0001 { normal += headSpin.act(rest) * headWeight }
                let bend = rig.tailWeights[index]
                if bend > 0.0001 {
                    normal = (simd_quatf(angle: tailSwing * bend, axis: rig.forwardAxis)
                        * simd_quatf(angle: tailLift * bend, axis: rig.axis)).act(normal)
                }
                let earWeight = rig.earWeights[index]
                if earWeight > 0.0001 {
                    let spin = earSpins[Int(rig.earSides[index])]
                    normal += (spin.act(normal) - normal) * earWeight
                }
                let shoulder = rig.shoulderWeights[index]
                if shoulder > 0.0001, abs(spineTwist) > 0.0001 || abs(spineFlex) > 0.0001 {
                    normal = (simd_quatf(angle: spineTwist * shoulder, axis: rig.upAxis)
                        * simd_quatf(angle: spineFlex * shoulder, axis: rig.axis)).act(normal)
                }
                movedNormals.append(simd_length(normal) > 0.0001 ? simd_normalize(normal) : rest)
            }
        }

        guard let vertexSource = Self.source(points, semantic: .vertex) else { return }
        var sources = rig.geometry.sources.filter { $0.semantic != .vertex && $0.semantic != .normal }
        sources.append(vertexSource)
        if let normalSource = Self.source(movedNormals, semantic: .normal) { sources.append(normalSource) }

        let stepped = SCNGeometry(sources: sources, elements: rig.geometry.elements)
        stepped.materials = rig.geometry.materials
        rig.target.geometry = stepped
        legRig?.deformed = true
        legRig?.lastPose = pose
    }

    /// A leather collar around her neck with a small brass bell hanging from it on a hinge, so
    /// the wanderer can swing it and tuck it away.
    private func buildBell() {
        let ring = SCNTorus(ringRadius: 0.20, pipeRadius: 0.022)
        ring.ringSegmentCount = 40
        ring.pipeSegmentCount = 12
        ring.firstMaterial = CowModel.leatherMaterial
        let collar = SCNNode(geometry: ring)
        collar.position = SCNVector3(0, 1.28, 0.86)
        // A torus lies flat by default; turned on its side it wraps around her neck.
        collar.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
        figure.addChildNode(collar)

        bellPivot.position = SCNVector3(0, 1.20, 0.92)
        figure.addChildNode(bellPivot)

        let body = SCNCylinder(radius: 0.052, height: 0.10)
        body.firstMaterial = CowModel.brassMaterial
        let bell = SCNNode(geometry: body)
        bell.position = SCNVector3(0, -0.05, 0)
        bellPivot.addChildNode(bell)

        let rim = SCNTorus(ringRadius: 0.050, pipeRadius: 0.016)
        rim.ringSegmentCount = 24
        rim.pipeSegmentCount = 10
        rim.firstMaterial = CowModel.brassMaterial
        let rimNode = SCNNode(geometry: rim)
        rimNode.position = SCNVector3(0, -0.10, 0)
        bellPivot.addChildNode(rimNode)

        let clapper = SCNSphere(radius: 0.020)
        clapper.firstMaterial = CowModel.bellIronMaterial
        let clapperNode = SCNNode(geometry: clapper)
        clapperNode.position = SCNVector3(0, -0.078, 0.014)
        bellPivot.addChildNode(clapperNode)
    }

    /// Finds the authored joint for each skinned leg mesh. Keep its original pivot and rotation;
    /// changing either breaks the skin binding and makes the leg separate from the body.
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
                  index < skinner.bones.count
            else { return nil }

            bones.append(skinner.bones[index])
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

    // MARK: - Materials

    private static func material(_ colour: NSColor, roughness: CGFloat, metalness: CGFloat) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = colour
        material.roughness.contents = roughness
        material.metalness.contents = metalness
        material.locksAmbientWithDiffuse = true
        return material
    }

    private static let leatherMaterial = material(NSColor(srgbRed: 0.29, green: 0.20, blue: 0.15, alpha: 1),
                                                 roughness: 0.72, metalness: 0.0)
    private static let brassMaterial = material(NSColor(srgbRed: 0.84, green: 0.67, blue: 0.32, alpha: 1),
                                               roughness: 0.32, metalness: 0.85)
    private static let bellIronMaterial = material(NSColor(srgbRed: 0.26, green: 0.23, blue: 0.19, alpha: 1),
                                                  roughness: 0.48, metalness: 0.7)

}
