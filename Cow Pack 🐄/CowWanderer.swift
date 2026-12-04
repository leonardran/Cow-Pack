//
//  CowWanderer.swift
//  Cow Pack 🐄
//

import Foundation
import SceneKit

/// Decides where the cow goes and how it moves there: plan a little route of waypoints in random
/// directions, walk it with a stepping gait, then rest and pick something to do — glance around,
/// graze, sit down or sleep — before walking on. Walking always wins over idling.
///
/// All motion is in units per second, so it is the same at any frame rate. Dragging the cow lifts
/// it into the air.
final class CowWanderer {

    /// What the cow is doing while it stands still.
    enum Idle: String {
        case glance, graze, sit, sleep
    }

    /// The rectangle of the desktop the cow may walk in, in scene units.
    struct Area {
        var minX: Float = -5.0
        var maxX: Float = 5.0
        var minZ: Float = -3.5
        var maxZ: Float = 3.5

        var centerX: Float { (minX + maxX) / 2 }
        var centerZ: Float { (minZ + maxZ) / 2 }
    }

    var area = Area() {
        didSet { keepInsideArea() }
    }

    /// Walking speed, in scene units per second (one unit is about 100 points on screen).
    var walkSpeed: Float = 0.95
    /// How fast the cow can turn, in radians per second.
    var turnSpeed: Float = 2.3

    private(set) var heading: Float = 0.7
    private(set) var isDragging = false
    private(set) var isFlying = false
    /// True while the cow is walking along its route.
    var isMoving: Bool { !isDragging && speed > 0.2 }

    /// How far off the ground the cow is: 0 walking, 1 held up in the air.
    private(set) var lift: Float = 0
    /// What it is doing right now, when it is not walking.
    private(set) var idle: Idle?

    var position: SCNVector3 {
        SCNVector3(CGFloat(x), 0, CGFloat(z))
    }

    /// The shapes the body eases between: standing, grazing, sitting, lying asleep.
    private struct Pose {
        var bodyDrop: Float = 0
        var bodyPitch: Float = 0
        var headPitch: Float = 0
        var headYaw: Float = 0
        var backFold: Float = 0
        var lyingFold: Float = 0
        var legSplay: Float = 0
        var breathing: Float = 0
        var sleep: Float = 0
        /// How flat the body is squashed, which sells lying down for a model without limbs.
        var squash: Float = 0
        /// Rolls a limbless model onto its side to lie down.
        var roll: Float = 0

        mutating func ease(towards target: Pose, delta: Float, rate: Float) {
            let step = min(1, delta * rate)
            bodyDrop += (target.bodyDrop - bodyDrop) * step
            bodyPitch += (target.bodyPitch - bodyPitch) * step
            headPitch += (target.headPitch - headPitch) * step
            headYaw += (target.headYaw - headYaw) * step
            backFold += (target.backFold - backFold) * step
            lyingFold += (target.lyingFold - lyingFold) * step
            legSplay += (target.legSplay - legSplay) * step
            breathing += (target.breathing - breathing) * step
            sleep += (target.sleep - sleep) * step
            squash += (target.squash - squash) * step
            roll += (target.roll - roll) * step
        }
    }

    /// A damped spring: the legs, body and head hang from one while the cow is carried.
    private struct Spring {
        var value: Float = 0
        var velocity: Float = 0

        mutating func step(delta: Float, target: Float, stiffness: Float = 70, damping: Float = 7.5) {
            let acceleration = (target - value) * stiffness - velocity * damping
            velocity += acceleration * delta
            value = min(max(value + velocity * delta, -1.4), 1.4)
        }
    }

    private let cow: CowModel
    private let shadow: SCNNode
    private var x: Float = -1.6
    private var z: Float = 0.6
    private var route: [(x: Float, z: Float)] = []
    private var restRemaining: Float = 0.25
    private var idleRemaining: Float = 0
    /// Set after an idle so the cow walks off instead of idling again straight away.
    private var walksNext = true
    private var speed: Float = 0
    private var gait: Float = 0
    private var gaitAmount: Float = 0
    private var clock: Float = 0
    private var dragOffsetX: Float = 0
    private var dragOffsetZ: Float = 0
    private var pose = Pose()

    /// How big the look is drawn; the lift height and the contact shadow follow it.
    var figureScale: CGFloat = 1

    // The ragdoll parts: they lag behind the drag and swing back into place.
    private var legSprings = [Spring](repeating: Spring(), count: 4)
    private var leanSpring = Spring()
    private var rollSpring = Spring()
    private var headSpring = Spring()
    private var lastFrameX: Float = -1.6
    private var lastFrameZ: Float = 0.6

    /// Leg phase offsets: the two diagonal pairs step together.
    private let legPhases: [Float] = [0, .pi, .pi, 0]

    init(cow: CowModel, shadow: SCNNode) {
        self.cow = cow
        self.shadow = shadow
        applyTransforms()
    }

    /// Swaps the look of a cow that is already on the desktop, keeping where it stands.
    convenience init(cow: CowModel, shadow: SCNNode, adopting previous: CowWanderer) {
        self.init(cow: cow, shadow: shadow)
        x = previous.x
        z = previous.z
        heading = previous.heading
        area = previous.area
        walkSpeed = previous.walkSpeed
        turnSpeed = previous.turnSpeed
        figureScale = previous.figureScale
        applyTransforms()
    }

    // MARK: - Simulating

    func update(delta rawDelta: Float) {
        let delta = min(max(rawDelta, 0), 1.0 / 20.0)
        clock += delta

        // The lift eases in and out, which is what makes a drag read as flying.
        let targetLift: Float = isFlying ? 1 : 0
        lift += (targetLift - lift) * min(1, delta * 7)

        if !isDragging {
            walk(delta: delta)
        }
        updateDangle(delta: delta)

        // Poses blend towards the idle the cow has picked, and back to standing for everything else.
        let target = (isDragging || isFlying) ? Pose() : targetPose()
        pose.ease(towards: target, delta: delta, rate: 3.2)

        applyTransforms()
    }

    /// Feeds the drag speed into the ragdoll springs, so the cow's body trails after the mouse
    /// and its legs swing loosely, settling when it is put down.
    private func updateDangle(delta: Float) {
        var forward: Float = 0
        var sideways: Float = 0
        if isDragging, delta > 0 {
            let velocityX = (x - lastFrameX) / delta
            let velocityZ = (z - lastFrameZ) / delta
            forward = min(max(velocityX * sin(heading) + velocityZ * cos(heading), -8), 8)
            sideways = min(max(velocityX * cos(heading) - velocityZ * sin(heading), -8), 8)
        }
        lastFrameX = x
        lastFrameZ = z

        let legTarget = min(max(-forward * 0.16, -1.1), 1.1)
        for index in legSprings.indices {
            legSprings[index].step(delta: delta, target: legTarget + (index % 2 == 0 ? 0.05 : -0.05))
        }
        leanSpring.step(delta: delta, target: min(max(-forward * 0.10, -0.6), 0.6))
        rollSpring.step(delta: delta, target: min(max(-sideways * 0.12, -0.5), 0.5))
        headSpring.step(delta: delta, target: min(max(-forward * 0.05, -0.3), 0.3))
    }

    private func walk(delta: Float) {
        var goalSpeed: Float = 0

        if idle != nil {
            idleRemaining -= delta
            if idleRemaining <= 0 {
                idle = nil
                idleRemaining = 0
                walksNext = true
                restRemaining = Float.random(in: 0.25...0.7)
            }
        } else if restRemaining > 0 {
            restRemaining = max(0, restRemaining - delta)
            if restRemaining == 0 {
                beginIdleOrWalk()
            }
        } else {
            if route.isEmpty { planRoute() }

            if let target = route.first {
                let dx = target.x - x
                let dz = target.z - z
                let distance = (dx * dx + dz * dz).squareRoot()

                if distance < 0.28 {
                    route.removeFirst()
                    if route.isEmpty { restRemaining = Float.random(in: 0.4...1.1) }
                } else {
                    // Aim a little to one side of the waypoint, swinging slowly, so the cow
                    // meanders instead of marching in a dead straight line.
                    let meander = sin(clock * 1.1) * 0.45
                    let aimX = target.x - (dz / distance) * meander
                    let aimZ = target.z + (dx / distance) * meander
                    let wanted = atan2(aimX - x, aimZ - z)

                    let difference = Self.shortestTurn(from: heading, to: wanted)
                    let maxTurn = turnSpeed * delta
                    heading = Self.wrap(heading + min(max(difference, -maxTurn), maxTurn))

                    let facing = cos(Self.shortestTurn(from: heading, to: wanted))
                    let easeOut = min(1, distance / 0.9)
                    goalSpeed = walkSpeed * max(0, facing) * easeOut
                }
            }
        }

        speed += (goalSpeed - speed) * min(1, delta * 8)
        if speed < 0.002 { speed = 0 }

        x += sin(heading) * speed * delta
        z += cos(heading) * speed * delta
        keepInsideArea()

        gait += speed * delta * 6.2
        gaitAmount += ((speed > 0.02 ? 1 : 0) - gaitAmount) * min(1, delta * 6)
    }

    /// Picks what the cow does after it has come to a stop.
    private func beginIdleOrWalk() {
        if walksNext {
            walksNext = false
            planRoute()
            return
        }

        guard Float.random(in: 0...1) < 0.72 else {
            planRoute()
            return
        }

        let roll = Float.random(in: 0...1)
        let chosen: Idle
        if roll < 0.32 {
            chosen = .glance
        } else if roll < 0.68 {
            chosen = .graze
        } else if roll < 0.88 {
            chosen = .sit
        } else {
            chosen = .sleep
        }

        idle = chosen
        idleRemaining = chosen == .sleep ? Float.random(in: 6...11) : Float.random(in: 3...7)
    }

    private func targetPose() -> Pose {
        var target = Pose()
        guard let idle else { return target }

        switch idle {
        case .glance:
            target.headYaw = sin(clock * 0.8) * 0.55
            target.headPitch = 0.02 + sin(clock * 0.5) * 0.03
            if !cow.hasLimbs {
                target.bodyPitch = sin(clock * 0.8) * 0.10
                target.bodyDrop = 0.04
            }

        case .graze:
            if cow.hasLimbs {
                target.headPitch = 1.05 + sin(clock * 5.5) * 0.06
                target.bodyPitch = 0.06
                target.bodyDrop = 0.05
            } else {
                // No head to lower, so the whole body dips and chews.
                target.bodyPitch = 0.34 + sin(clock * 5.5) * 0.03
                target.bodyDrop = 0.20
            }

        case .sit:
            if cow.hasLimbs {
                // Sits back on its haunches: the rump drops, the front legs stay straight.
                target.bodyDrop = 0.10
                target.bodyPitch = -0.28
                target.backFold = -1.40
                target.headPitch = 0.10
            } else {
                target.bodyDrop = 0.24
                target.bodyPitch = -0.30
            }

        case .sleep:
            if cow.hasLimbs {
                target.bodyDrop = 0.38
                target.bodyPitch = -0.04
                target.lyingFold = -0.30
                target.legSplay = 1.15
                target.headPitch = 0.55
                target.headYaw = 0.30
            } else {
                // No legs to fold, so it lies over on its side instead of being squashed.
                target.bodyDrop = 0.34
                target.bodyPitch = -0.05
                target.roll = 1.15
            }
            target.breathing = 1
            target.sleep = 1
        }
        return target
    }

    // MARK: - Dragging

    func beginDrag(at point: SCNVector3) {
        isDragging = true
        dragOffsetX = x - Float(point.x)
        dragOffsetZ = z - Float(point.z)
        wake()
        applyTransforms()
    }

    /// Called as soon as the drag actually moves, so a plain click doesn't make the cow hop.
    func startFlying() {
        guard isDragging else { return }
        isFlying = true
    }

    func drag(to point: SCNVector3) {
        guard isDragging else { return }
        x = Float(point.x) + dragOffsetX
        z = Float(point.z) + dragOffsetZ
        keepInsideArea()
        applyTransforms()
    }

    func endDrag() {
        guard isDragging else { return }
        isDragging = false
        isFlying = false
        route.removeAll()
        restRemaining = 0.5
    }

    /// Standing back up after a click, a drag or a new destination.
    private func wake() {
        idle = nil
        idleRemaining = 0
        route.removeAll()
        speed = 0
        restRemaining = 0.5
        walksNext = true
    }

    // MARK: - Route planning

    /// Plans two to four waypoints at random bearings, so the cow takes a different path every
    /// time instead of pacing between the same two spots.
    private func planRoute() {
        let steps = Int.random(in: 2...4)
        var fromX = x
        var fromZ = z

        for _ in 0..<steps {
            var bearing = Float.random(in: 0..<(2 * .pi))
            let edgeDistance = min(fromX - area.minX, area.maxX - fromX, fromZ - area.minZ, area.maxZ - fromZ)
            if edgeDistance < 1.2 {
                // Near an edge: pick a bearing that leads back onto the desktop.
                bearing = atan2(area.centerX - fromX, area.centerZ - fromZ) + Float.random(in: -0.7...0.7)
            }

            let reach = Float.random(in: 1.6...4.2)
            let nextX = min(max(fromX + sin(bearing) * reach, area.minX), area.maxX)
            let nextZ = min(max(fromZ + cos(bearing) * reach, area.minZ), area.maxZ)
            route.append((nextX, nextZ))
            fromX = nextX
            fromZ = nextZ
        }
    }

    private func keepInsideArea() {
        let clampedX = min(max(x, area.minX), area.maxX)
        let clampedZ = min(max(z, area.minZ), area.maxZ)
        let wasOutside = clampedX != x || clampedZ != z
        x = clampedX
        z = clampedZ
        guard wasOutside, !isDragging else { return }

        // Reached a screen edge: head back towards the middle, but let the steering do the
        // turning so the cow never snaps round in a single frame.
        idle = nil
        route.removeAll()
        restRemaining = 0
        route.append((area.centerX + (x - area.centerX) * 0.5,
                      area.centerZ + (z - area.centerZ) * 0.5))
    }

    // MARK: - Posing

    private func applyTransforms() {
        let airborne = lift
        let walking = gaitAmount * (1 - airborne)
        let motion = Float(cow.bodyMotion)
        let liftHeight = Float(figureScale) * 0.62

        cow.root.position = SCNVector3(CGFloat(x), CGFloat(airborne * liftHeight), CGFloat(z))
        cow.root.eulerAngles = SCNVector3(0, CGFloat(heading), 0)

        // The body bobs twice per stride, floats in the air, and breathes when asleep. A model
        // without legs gets a stronger body rhythm, because that is all the movement it has.
        let bob = abs(sin(gait)) * 0.045 * motion * walking
        let float = sin(clock * 3.1) * 0.035 * airborne
        let breath = sin(clock * 1.9) * 0.014 * pose.breathing
        // A single-mesh model has no legs to bend, so it is kept level rather than tilted.
        let tilt: Float = cow.hasLimbs ? 1 : 0.35
        let stepRhythm = cos(gait) * 0.012 * motion * walking * tilt
        cow.rig.position = SCNVector3(0, CGFloat(bob + float + breath - pose.bodyDrop - 0.06 * airborne), 0)
        cow.rig.scale = SCNVector3(1, CGFloat(1 - pose.squash * 0.30), 1)

        // Carried by the scruff: nose up, body swinging after the mouse, everything floppy.
        let hang = -0.38 * airborne
        cow.rig.eulerAngles = SCNVector3(
            CGFloat(hang + (pose.bodyPitch * tilt) + stepRhythm + leanSpring.value - 0.02 * sin(clock * 1.9) * pose.breathing),
            0,
            CGFloat((sin(gait) * 0.022 * motion * walking + sin(clock * 2.3) * 0.05 * airborne) * tilt
                    + rollSpring.value + pose.roll)
        )

        let swingLimit = cow.legSwing
        for (index, leg) in cow.legs.enumerated() {
            let side: Float = index % 2 == 0 ? -1 : 1
            let stride = sin(gait + legPhases[index]) * 0.42 * walking * swingLimit
            let flutter = sin(clock * 5.0 + Float(index) * 1.7) * 0.20 * airborne * swingLimit
            let hanging = legSprings[index].value * swingLimit
            let foldForward = ((index >= 2 ? pose.backFold : 0) + pose.lyingFold) * swingLimit
            let splay = side * (pose.legSplay + 0.26 * airborne) * swingLimit
            leg.eulerAngles = SCNVector3(CGFloat(stride + flutter + hanging + foldForward), 0, CGFloat(splay))
        }

        cow.head.eulerAngles = SCNVector3(
            CGFloat(0.05 + sin(gait * 2) * 0.035 * walking + 0.32 * airborne + headSpring.value + pose.headPitch),
            CGFloat(pose.headYaw),
            0
        )
        cow.tail.eulerAngles = SCNVector3(0, 0, CGFloat(sin(clock * (1.7 + 1.0 * airborne)) * 0.20 * (1 - 0.8 * airborne) + 0.06))

        // The shadow stays on the desktop and shrinks away as the cow lifts off.
        let shadowScale = figureScale * (1 - 0.22 * CGFloat(airborne))
        shadow.position = SCNVector3(CGFloat(x), shadow.position.y, CGFloat(z))
        shadow.scale = SCNVector3(shadowScale, shadowScale, 1)
        shadow.opacity = CGFloat(1 - 0.45 * airborne)

        animateSleepMarks()
    }

    private func animateSleepMarks() {
        for (index, mark) in cow.zMarks.enumerated() {
            guard pose.sleep > 0.01 else {
                if mark.opacity != 0 { mark.opacity = 0 }
                continue
            }

            let phase = (clock * 0.30 + Float(index) * 0.33).truncatingRemainder(dividingBy: 1)
            let fade = sin(phase * .pi)
            let size = Float(figureScale)
            mark.position = SCNVector3(CGFloat((0.32 + Float(index) * 0.17) * size),
                                       CGFloat((1.30 + phase * 0.90) * size),
                                       CGFloat(0.80 * size))
            mark.opacity = CGFloat(fade * pose.sleep)
            let scale = CGFloat(0.72 + 0.5 * phase)
            mark.scale = SCNVector3(scale, scale, scale)
        }
    }

    // MARK: - Angles

    private static func shortestTurn(from: Float, to: Float) -> Float {
        var delta = to - from
        while delta > .pi { delta -= 2 * .pi }
        while delta < -.pi { delta += 2 * .pi }
        return delta
    }

    private static func wrap(_ angle: Float) -> Float {
        var value = angle
        while value > .pi { value -= 2 * .pi }
        while value < -.pi { value += 2 * .pi }
        return value
    }
}
