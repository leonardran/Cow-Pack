//
//  PetSceneView.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// The transparent view that covers the screen. It runs the cow's simulation, lets clicks pass
/// through everywhere except on the cow itself, and turns presses on the cow into a drag.
final class PetSceneView: SCNView {

    let petScene: PetScene
    private(set) var wanderer: CowWanderer

    private var ticker: Timer?
    private var lastTick: CFTimeInterval = CACurrentMediaTime()
    private var isDraggingCow = false
    private var needsAreaUpdate = true
    private var calibrationAttempts = 0
    private let moo = MooEngine()
    private var mooCountdown: Float = Float.random(in: 8...20)
    private var dragMoved = false
    private var settings: CowSettings?
    private var appliedVariantID = ""
    private var appliedScale: CGFloat = 0
    private var hoverTick = 0
    /// The strip of screen along the bottom, where wild grass grows.
    private var dockArea = (minX: Float(-4), maxX: Float(4), minZ: Float(1), maxZ: Float(2))

    init(frame: NSRect, petScene: PetScene) {
        self.petScene = petScene
        self.wanderer = CowWanderer(cow: petScene.cow, shadow: petScene.shadowNode)
        super.init(frame: frame, options: nil)

        scene = petScene.scene
        pointOfView = petScene.cameraNode
        backgroundColor = .clear
        antialiasingMode = .none
        preferredFramesPerSecond = 60
        isPlaying = true
        rendersContinuously = true
        petScene.updateProjection(viewportSize: frame.size)
        startTicking()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Simulation

    private func startTicking() {
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let delta = Float(min(now - lastTick, 0.1))
        lastTick = now

        if needsAreaUpdate {
            needsAreaUpdate = !refreshWalkableArea()
        }
        guard isCowVisible else { return }
        wanderer.update(delta: delta)
        updateMoo(delta: delta)
        updateGrass()
        updateClickThrough()
    }

    override func layout() {
        super.layout()
        petScene.updateProjection(viewportSize: bounds.size)
        calibrationAttempts = 0
        needsAreaUpdate = true
    }

    // MARK: - Showing and hiding the cow

    var isCowVisible: Bool { !petScene.cow.root.isHidden }

    /// Takes the cow off the desktop, or puts it back, without stopping the app.
    func setCowVisible(_ visible: Bool) {
        petScene.cow.root.isHidden = !visible
        petScene.shadowNode.isHidden = !visible
        if !visible {
            window?.ignoresMouseEvents = true
        }
    }

    /// Follows the settings: a new look only when the model or size actually changed.
    func apply(settings: CowSettings) {
        self.settings = settings
        if appliedVariantID != settings.variantID || appliedScale != settings.sizeScale {
            appliedVariantID = settings.variantID
            appliedScale = settings.sizeScale
            rebuild(variantID: settings.variantID, scale: settings.sizeScale)
        }
        petScene.cow.setModelNudge(turnDegrees: Double(settings.modelTurn), scale: CGFloat(settings.modelScale))
        moo.isMuted = !settings.mooEnabled
        petScene.grass.configure(cowID: settings.variantID,
                                 grassID: settings.grassID,
                                 grazing: settings.grazingGrass,
                                 wild: settings.wildGrass)
    }

    /// Switches the cow to another look and size without moving it off its spot.
    func rebuild(variantID: String, scale: CGFloat) {
        let wasVisible = isCowVisible

        var variant = CowVariant.named(variantID) ?? .classic
        var model = CowModel(variant: variant)
        if !model.loaded {
            variant = .classic
            model = CowModel(variant: variant)
        }
        model.setScale(scale)
        petScene.replaceCow(with: model)

        wanderer = CowWanderer(cow: model, shadow: petScene.shadowNode, adopting: wanderer)
        wanderer.figureScale = scale

        model.root.isHidden = !wasVisible
        petScene.shadowNode.isHidden = !wasVisible
    }

    /// A moo now and then, while the cow is actually walking.
    private func updateMoo(delta: Float) {
        guard isCowVisible else { return }
        mooCountdown -= delta
        guard mooCountdown <= 0 else { return }

        mooCountdown = Float.random(in: 30...90)
        if wanderer.isMoving { moo.moo() }
    }

    /// Grass follows the cow: a tuft at the muzzle while it grazes, wild tufts now and then.
    private func updateGrass() {
        guard let settings else { return }
        let area = wanderer.area
        petScene.grass.update(cow: wanderer.position,
                              heading: wanderer.heading,
                              scale: settings.sizeScale,
                              grazing: wanderer.idle == .graze,
                              area: (area.minX, area.maxX, area.minZ, area.maxZ),
                              dockArea: dockArea)
    }

    // MARK: - Click-through

    /// The window ignores the mouse everywhere except over the cow, so the desktop and every
    /// app underneath stay usable.
    private func updateClickThrough() {
        guard let window else { return }

        if isDraggingCow {
            if window.ignoresMouseEvents { window.ignoresMouseEvents = false }
            return
        }

        // The hit test is the expensive part, and it only has to be right often enough to feel
        // instant, so it runs a few times a second rather than on every frame.
        hoverTick += 1
        guard hoverTick % 2 == 0 else { return }

        let inView = convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        let overCow = isOverCow(inView)
        if window.ignoresMouseEvents == overCow {
            window.ignoresMouseEvents = !overCow
        }
    }

    private func isOverCow(_ point: CGPoint) -> Bool {
        guard bounds.contains(point) else { return false }
        let hits = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
        let cowRoot = petScene.cow.root
        return hits.contains(where: { hit in
            var node: SCNNode? = hit.node
            while let candidate = node {
                if candidate === cowRoot { return true }
                node = candidate.parent
            }
            return false
        })
    }

    private func groundPoint(at point: CGPoint) -> SCNVector3? {
        let hits = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
        return hits.first { $0.node.name == PetScene.groundName }?.worldCoordinates
    }

    private enum Calibration {
        case settled
        case adjusted
        case failed
    }

    /// Measures the projection on the ground plane and corrects it until one scene unit is
    /// exactly `PetScene.pointsPerUnit` points, so the cow is the same size on any display.
    /// A measurement only reflects the previous frame, so the correction is applied one step
    /// at a time and the caller retries until it settles.
    private func calibrateProjection() -> Calibration {
        guard bounds.width > 200, bounds.height > 200 else { return .failed }
        let probe: CGFloat = 50

        guard let left = groundPoint(at: CGPoint(x: bounds.midX - probe, y: bounds.midY)),
              let right = groundPoint(at: CGPoint(x: bounds.midX + probe, y: bounds.midY))
        else { return .failed }

        // Screen x maps straight to ground x for a camera that only tilts, so the gap between
        // the probes is how much of the world one point of screen covers.
        let unitsPerPoint = abs(right.x - left.x) / (probe * 2)
        guard unitsPerPoint > 0.0001 else { return .failed }

        let correction = 1 / (unitsPerPoint * PetScene.pointsPerUnit)
        if abs(correction - 1) < 0.01 { return .settled }

        petScene.camera.orthographicScale *= CGFloat(correction)
        return .adjusted
    }

    /// Projects the useful part of the screen onto the cow's walking plane.
    @discardableResult
    private func refreshWalkableArea() -> Bool {
        guard bounds.width > 40, bounds.height > 40 else { return false }

        switch calibrateProjection() {
        case .failed:
            return false
        case .adjusted:
            calibrationAttempts += 1
            // Give up after a few frames and use the scale we have, so a stubborn renderer
            // can never keep the cow from walking.
            if calibrationAttempts < 8 { return false }
        case .settled:
            break
        }

        let horizontalInset: CGFloat = 175
        let topInset: CGFloat = 210
        let bottomInset: CGFloat = 150
        let corners = [
            CGPoint(x: horizontalInset, y: bottomInset),
            CGPoint(x: bounds.width - horizontalInset, y: bottomInset),
            CGPoint(x: horizontalInset, y: bounds.height - topInset),
            CGPoint(x: bounds.width - horizontalInset, y: bounds.height - topInset)
        ]

        let projected = corners.compactMap { groundPoint(at: $0) }
        guard projected.count == corners.count else { return false }

        let xs = projected.map { $0.x }
        let zs = projected.map { $0.z }
        guard let minX = xs.min(), let maxX = xs.max(),
              let minZ = zs.min(), let maxZ = zs.max() else { return false }

        wanderer.area = CowWanderer.Area(minX: Float(minX), maxX: Float(maxX),
                                        minZ: Float(minZ), maxZ: Float(maxZ))
        measureDockStrip()
        return true
    }

    /// The band of ground that shows along the bottom of the screen, where the Dock sits.
    private func measureDockStrip() {
        let corners = [
            CGPoint(x: bounds.width * 0.1, y: 12),
            CGPoint(x: bounds.width * 0.9, y: 12),
            CGPoint(x: bounds.width * 0.1, y: 110),
            CGPoint(x: bounds.width * 0.9, y: 110)
        ]
        let projected = corners.compactMap { groundPoint(at: $0) }
        guard projected.count == corners.count else { return }

        let xs = projected.map { $0.x }
        let zs = projected.map { $0.z }
        guard let minX = xs.min(), let maxX = xs.max(),
              let minZ = zs.min(), let maxZ = zs.max() else { return }
        dockArea = (Float(minX), Float(maxX), Float(minZ), Float(maxZ))
    }

    // MARK: - Mouse

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard isOverCow(point), let ground = groundPoint(at: point) else {
            super.mouseDown(with: event)
            return
        }
        isDraggingCow = true
        dragMoved = false
        wanderer.beginDrag(at: ground)
        window?.ignoresMouseEvents = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDraggingCow else { return }
        dragMoved = true
        wanderer.startFlying()
        let point = convert(event.locationInWindow, from: nil)
        guard let ground = groundPoint(at: point) else { return }
        wanderer.drag(to: ground)
    }

    override func mouseUp(with event: NSEvent) {
        guard isDraggingCow else {
            super.mouseUp(with: event)
            return
        }
        isDraggingCow = false
        wanderer.endDrag()
        // A plain click is a poke, and the cow answers it.
        if !dragMoved { moo.moo() }
    }
}
