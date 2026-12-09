//
//  Treats.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// A ball dropped on the desktop. She walks after it and noses it along, a push at a time,
/// until it has been brought back to the spot it fell on, where it rolls to a stop. It can be
/// picked up with the mouse and put down somewhere else, and it bounces as it lands.
final class Ball {

    let node = SCNNode()
    private(set) var isOut = false
    private(set) var isHeld = false
    /// How many times she has nosed it along, and how many she will before taking it back.
    private(set) var pushes = 0
    private(set) var plays = 6
    /// Where it fell, which is where she brings it back to.
    private(set) var home: (x: Float, z: Float) = (0, 0)
    /// Where it is now, for her to walk after.
    private(set) var spot: (x: Float, z: Float) = (0, 0)

    /// How far its centre is above the desktop, and how fast it is going up, while it is in
    /// the air on its way down, or on its way back up off a bounce.
    private var height: Float = 0
    private var riseSpeed: Float = 0
    private var airborne = false
    /// How many bounces it has taken since it was last dropped, which get smaller one by one.
    private var bounces = 0
    /// Rolling across the desktop after a push, which slows down over the grass.
    private var rollSpeed: Float = 0
    /// Whether the last nudge has already sent it back to where it fell from.
    private var didRollHome = false
    private var rollHeading: Float = 0
    private var restRemaining: Float = 0
    /// The skin of the ball, which is turned as it rolls so the pattern goes round with it.
    private var skin = SCNNode()

    private static let radius: CGFloat = 0.15
    /// How high its centre sits when it lies on the desktop, its underside on the grass.
    private static var restHeight: Float { Float(radius) }
    /// How much of a bounce it keeps as it comes down again.
    private static let bounce: Float = 0.55
    /// How small a bounce has to be before it lies still, and how many it may take.
    private static let smallestBounce: Float = 0.5
    private static let mostBounces = 6

    init() {
        node.name = "petBall"
        node.isHidden = true
        build()
    }

    /// Puts a ball at a spot on the desktop, falling towards it from above.
    func drop(at point: (x: Float, z: Float), from height: Float = 2.2) {
        node.removeAllActions()
        node.isHidden = false
        node.opacity = 1
        node.scale = SCNVector3(1, 1, 1)
        pushes = 0
        plays = Int.random(in: 5...9)
        rollSpeed = 0
        didRollHome = false
        restRemaining = 0
        isHeld = false
        home = point
        spot = point
        node.position = SCNVector3(CGFloat(point.x), CGFloat(height), CGFloat(point.z))

        self.height = height
        riseSpeed = 0
        bounces = 0
        airborne = true
        isOut = true
    }

    func update(delta: Float) {
        guard isOut, !isHeld else { return }

        if airborne {
            updateFlight(delta: delta)
            return
        }

        // Rolling after being nosed, slowing down as it goes.
        guard rollSpeed > 0.001 else {
            // Nobody has come for it: it is taken away on its own after a while.
            restRemaining += delta
            if restRemaining > 45 {
                hide()
            } else if restRemaining > 40 {
                node.opacity = CGFloat(max(0, (45 - restRemaining) / 5))
            }
            return
        }
        rollSpeed = max(0, rollSpeed - delta * 1.15)
        var x = Float(node.position.x) + sin(rollHeading) * rollSpeed * delta
        var z = Float(node.position.z) + cos(rollHeading) * rollSpeed * delta
        if didRollHome {
            let dx = home.x - x
            let dz = home.z - z
            if (dx * dx + dz * dz).squareRoot() < 0.06 {
                // Home: it stops on the very spot it fell on, rather than rolling past it.
                x = home.x
                z = home.z
                rollSpeed = 0
            }
        }
        spot = (x, z)
        node.position = SCNVector3(CGFloat(x), CGFloat(Self.restHeight), CGFloat(z))
        // The skin turns by the distance covered, so the ball rolls rather than sliding.
        skin.eulerAngles = SCNVector3(skin.eulerAngles.x + CGFloat(rollSpeed * delta / Float(Self.radius)),
                                      0,
                                      CGFloat(sin(rollHeading) * rollSpeed * delta / Float(Self.radius)))
    }

    /// In the air: it falls, bounces off the desktop a little lower each time, and lies still.
    private func updateFlight(delta: Float) {
        riseSpeed -= 9.8 * delta
        height += riseSpeed * delta
        if height <= Self.restHeight, riseSpeed <= 0 {
            // It comes down on the desktop and is thrown back up, keeping less of the fall
            // each time, until a bounce is too small to be seen.
            height = Self.restHeight
            bounces += 1
            riseSpeed = -riseSpeed * Self.bounce
            if riseSpeed < Self.smallestBounce || bounces > Self.mostBounces {
                riseSpeed = 0
                airborne = false
                // A small squash as it comes to a stop.
                node.runAction(.sequence([
                    .scale(to: 1.08, duration: 0.05),
                    .scale(to: 0.97, duration: 0.07),
                    .scale(to: 1, duration: 0.09)
                ]))
            }
        }
        node.position.y = CGFloat(height)
    }

    /// She has reached it and nosed it: it rolls off away from her nose.
    func push(towards heading: Float) {
        guard isOut, !isHeld, !airborne else { return }
        pushes += 1
        rollHeading = heading
        rollSpeed = 1.4
        didRollHome = false
        restRemaining = 0
    }

    /// The last nudge sends it back to where it fell from, on its own.
    func rollHome() {
        guard isOut, !didRollHome else { return }
        let dx = home.x - spot.x
        let dz = home.z - spot.z
        let distance = (dx * dx + dz * dz).squareRoot()
        guard distance > 0.05 else { return }
        rollHeading = atan2(dx, dz)
        // The speed that brings it to a stop exactly where it fell, since the grass slows it by
        // 1.15 a second: a sprint that ends short leaves it lying away from home for good.
        rollSpeed = max(0.6, min(2.6, (distance * 2.3).squareRoot()))
        didRollHome = true
    }

    /// Brought back: it stops where it fell, and lies there until it is taken away.
    func settle() {
        rollSpeed = 0
        restRemaining = 0
    }

    /// True while it is rolling from one of her pushes, so it is not pushed again mid-roll.
    var isRolling: Bool { rollSpeed > 0.05 }
    /// True while it is in the air, falling or bouncing, so it is not nosed until it lies still.
    var isInTheAir: Bool { airborne }
    /// Whether the ball is resting at the spot it fell on, brought back by her.
    var isHome: Bool {
        guard isOut, !isHeld, !airborne else { return false }
        let dx = home.x - spot.x
        let dz = home.z - spot.z
        return (dx * dx + dz * dz).squareRoot() < 0.30 && pushes >= plays
    }

    /// Picks the ball up off the desktop, so it can be carried somewhere else.
    func pickUp() {
        guard isOut else { return }
        isHeld = true
        airborne = false
        riseSpeed = 0
        rollSpeed = 0
        node.removeAllActions()
        node.scale = SCNVector3(1, 1, 1)
    }

    /// Moves the ball while it is being carried, held a little off the desktop.
    func carry(to point: (x: Float, z: Float)) {
        guard isHeld else { return }
        spot = point
        node.position = SCNVector3(CGFloat(point.x), 0.36, CGFloat(point.z))
    }

    /// Lets go of it, so it falls where it was put down, bounces, and lies there: she brings
    /// it back to this new spot from now on.
    func letGo(at point: (x: Float, z: Float)) {
        guard isHeld else { return }
        isHeld = false
        home = point
        spot = point
        pushes = 0
        plays = Int.random(in: 5...9)
        rollSpeed = 0
        didRollHome = false
        restRemaining = 0
        node.position = SCNVector3(CGFloat(point.x), 0.36, CGFloat(point.z))

        height = 0.36
        riseSpeed = 0
        bounces = 0
        airborne = true
    }

    func hide() {
        isOut = false
        isHeld = false
        airborne = false
        riseSpeed = 0
        rollSpeed = 0
        node.removeAllActions()
        node.isHidden = true
    }

    private func build() {
        let sphere = SCNSphere(radius: Self.radius)
        sphere.segmentCount = 24
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(srgbRed: 0.92, green: 0.30, blue: 0.28, alpha: 1)
        material.roughness.contents = 0.55
        material.metalness.contents = 0.0
        sphere.firstMaterial = material

        skin.addChildNode(SCNNode(geometry: sphere))
        node.addChildNode(skin)
    }
}

/// A bucket of water put down on the desktop. She comes over and drinks from it a gulp at a
/// time, and the water it holds goes down as she does.
final class Bucket {

    let node = SCNNode()
    private(set) var isOut = false
    /// How much water is left in it, from 1 down to none at all.
    private(set) var water: Float = 1
    /// Where it was put down.
    private(set) var spot: (x: Float, z: Float) = (0, 0)

    /// True while it is being carried about with the mouse.
    private(set) var isHeld = false

    private let waterNode = SCNNode()
    /// What the water leans in, turning about its own middle rather than about the bottom of the
    /// pail, so it tips in the pail as if it were a pan of water and not a swinging door.
    private let leanNode = SCNNode()
    /// How the water leans, as the pail is hurried one way or the other, and how it settles back.
    private var leanX: Float = 0
    private var leanZ: Float = 0
    /// How fast the pail is being carried across the desktop.
    private var speedX: Float = 0
    private var speedZ: Float = 0
    private var height: Float = 0
    private var fallSpeed: Float = 0
    private var falling = false
    private var restRemaining: Float = 0

    private static let radius: CGFloat = 0.26
    private static let depth: CGFloat = 0.34

    init() {
        node.name = "petBucket"
        node.isHidden = true
        build()
    }

    func drop(at point: (x: Float, z: Float), from height: Float = 2.2) {
        node.removeAllActions()
        node.isHidden = false
        node.opacity = 1
        water = 1
        restRemaining = 0
        spot = point
        setWater(1)
        isHeld = false
        speedX = 0
        speedZ = 0
        node.position = SCNVector3(CGFloat(point.x), CGFloat(height), CGFloat(point.z))
        node.eulerAngles = SCNVector3(0, CGFloat(Float.random(in: 0...(2 * .pi))), 0)

        self.height = height
        fallSpeed = 0
        falling = true
        isOut = true
    }

    func update(delta: Float) {
        guard isOut else { return }

        // The water leans away from the way the pail is being carried, and settles again when it
        // is put down, so it keeps its own pace with the movement instead of floating still.
        let leanToX = min(0.22, max(-0.22, -speedZ * 0.10))
        let leanToZ = min(0.22, max(-0.22, speedX * 0.10))
        leanX += (leanToX - leanX) * min(1, delta * 9)
        leanZ += (leanToZ - leanZ) * min(1, delta * 9)
        speedX *= max(0, 1 - delta * 5)
        speedZ *= max(0, 1 - delta * 5)
        leanNode.eulerAngles = SCNVector3(leanX, 0, leanZ)

        if falling {
            fallSpeed += 9.8 * delta
            height = max(0, height - fallSpeed * delta)
            node.position.y = CGFloat(height)
            if height <= 0 {
                falling = false
                node.runAction(.sequence([
                    .scale(to: 1.06, duration: 0.06),
                    .scale(to: 1, duration: 0.09)
                ]))
            }
            return
        }

        // Empty and left alone, it is taken away after a while; carried, it stays in the hand.
        guard water <= 0.001, !isHeld else { return }
        restRemaining += delta
        if restRemaining > 40 {
            hide()
        } else if restRemaining > 35 {
            node.opacity = CGFloat(max(0, (40 - restRemaining) / 5))
        }
    }

    /// Picks the pail up off the desktop, so it can be carried somewhere else.
    func pickUp() {
        guard isOut, !falling else { return }
        isHeld = true
        node.removeAllActions()
        node.scale = SCNVector3(1, 1, 1)
        restRemaining = 0
    }

    /// Moves the pail while it is being carried, held a little off the desktop, so the water
    /// leans with the way it is going.
    func carry(to point: (x: Float, z: Float)) {
        guard isHeld else { return }
        speedX = (point.x - spot.x) * 30
        speedZ = (point.z - spot.z) * 30
        spot = point
        node.position = SCNVector3(CGFloat(point.x), 0.34, CGFloat(point.z))
    }

    /// Lets go of it, so it falls onto the desktop where it was put down, and the water in it
    /// slops over one way and back again.
    func letGo(at point: (x: Float, z: Float)) {
        guard isHeld else { return }
        isHeld = false
        spot = point
        node.position = SCNVector3(CGFloat(point.x), 0.34, CGFloat(point.z))
        height = 0.34
        fallSpeed = 0
        falling = true
        restRemaining = 0
        // The slop of the water as the pail lands.
        speedX = speedX * 2.4
        speedZ = speedZ * 2.4
    }

    /// Takes a gulp out of it, so the water in it goes down, and ripples as it does.
    func drink(_ amount: Float) {
        guard isOut else { return }
        water = max(0, water - amount)
        setWater(water)
        restRemaining = 0
        // Her nose in the water sends a ripple across it.
        speedX += Float.random(in: -1.4...1.4)
        speedZ += Float.random(in: -1.4...1.4)
    }

    func hide() {
        isOut = false
        isHeld = false
        falling = false
        node.removeAllActions()
        node.isHidden = true
    }

    private func setWater(_ level: Float) {
        // The disc is as deep as the water, and its middle sits so that a full pail comes up to
        // just under the rim: the water is inside the pail, and still seen over the wall. Its
        // edge stays under the rim even while it leans over the fastest carried pail.
        let surface = max(0.0001, CGFloat(level))
        waterNode.scale = SCNVector3(1, surface, 1)
        leanNode.position.y = Self.depth * 0.45 * surface
        leanNode.isHidden = level <= 0.01
    }

    private func build() {
        // The pail: a wall with no lid, so the water inside is seen from above.
        let pail = SCNTube(innerRadius: Self.radius * 0.90, outerRadius: Self.radius,
                           height: Self.depth)
        pail.radialSegmentCount = 28
        let metal = SCNMaterial()
        metal.lightingModel = .physicallyBased
        metal.diffuse.contents = NSColor(srgbRed: 0.62, green: 0.66, blue: 0.70, alpha: 1)
        metal.roughness.contents = 0.35
        metal.metalness.contents = 0.85
        // Looking down into it, the inside of the wall is what holds the water, so it is drawn.
        metal.isDoubleSided = true
        pail.firstMaterial = metal
        let pailNode = SCNNode(geometry: pail)
        pailNode.position.y = Self.depth / 2

        // Its bottom, so an empty pail is a pail and not a pipe.
        let floor = SCNCylinder(radius: Self.radius * 0.90, height: 0.02)
        floor.radialSegmentCount = 28
        floor.firstMaterial = metal
        let floorNode = SCNNode(geometry: floor)
        floorNode.position.y = 0.01

        // The rim, which catches the light all the way round.
        let rim = SCNTorus(ringRadius: Self.radius, pipeRadius: 0.022)
        rim.firstMaterial = metal
        let rimNode = SCNNode(geometry: rim)
        rimNode.position.y = Self.depth

        // The handle, standing up over the pail.
        let handle = SCNTorus(ringRadius: Self.radius * 0.78, pipeRadius: 0.012)
        handle.firstMaterial = metal
        let handleNode = SCNNode(geometry: handle)
        handleNode.eulerAngles = SCNVector3(0, 0, CGFloat.pi / 2)
        handleNode.position = SCNVector3(0, Self.depth * 0.9, 0)

        // The water: a disc that rises and falls with how much is left in it, held inside the
        // wall rather than through it.
        let surface = SCNCylinder(radius: Self.radius * 0.84, height: Self.depth * 0.8)
        let water = SCNMaterial()
        water.lightingModel = .physicallyBased
        water.diffuse.contents = NSColor(srgbRed: 0.26, green: 0.50, blue: 0.74, alpha: 0.92)
        water.roughness.contents = 0.08
        water.metalness.contents = 0.0
        // Solid enough to be seen against the metal it sits in, and still see-through.
        water.transparency = 0.85
        surface.firstMaterial = water
        waterNode.geometry = surface

        // The water is tipped about its own middle, so it leans inside the pail.
        leanNode.addChildNode(waterNode)
        node.addChildNode(floorNode)
        node.addChildNode(pailNode)
        node.addChildNode(rimNode)
        node.addChildNode(handleNode)
        node.addChildNode(leanNode)
    }
}
