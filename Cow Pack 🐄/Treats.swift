//
//  Treats.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// A ball dropped on the desktop. She walks after it and noses it along, a push at a time,
/// until it has been brought back to the spot it fell on, where it rolls to a stop.
final class Ball {

    let node = SCNNode()
    private(set) var isOut = false
    private(set) var isHeld = false
    /// How many times she has nosed it along.
    private(set) var pushes = 0
    /// Where it fell, which is where she brings it back to.
    private(set) var home: (x: Float, z: Float) = (0, 0)
    /// Where it is now, for her to walk after.
    private(set) var spot: (x: Float, z: Float) = (0, 0)

    private var height: Float = 0
    private var fallSpeed: Float = 0
    private var falling = false
    /// Rolling across the desktop after a push, which slows down over the grass.
    private var rollSpeed: Float = 0
    /// Whether the last nudge has already sent it back to where it fell from.
    private var didRollHome = false
    private var rollHeading: Float = 0
    private var restRemaining: Float = 0
    /// The skin of the ball, which is turned as it rolls so the pattern goes round with it.
    private var skin = SCNNode()

    private static let radius: CGFloat = 0.15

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
        pushes = 0
        rollSpeed = 0
        didRollHome = false
        restRemaining = 0
        isHeld = false
        home = point
        spot = point
        node.position = SCNVector3(CGFloat(point.x), CGFloat(height), CGFloat(point.z))

        self.height = height
        fallSpeed = 0
        falling = true
        isOut = true
    }

    func update(delta: Float) {
        guard isOut, !isHeld else { return }

        if falling {
            fallSpeed += 9.8 * delta
            height = max(0, height - fallSpeed * delta)
            node.position.y = CGFloat(height)
            if height <= 0 {
                falling = false
                // A little bounce, then it lies still.
                node.runAction(.sequence([
                    .moveBy(x: 0, y: 0.09, z: 0, duration: 0.09),
                    .moveBy(x: 0, y: -0.09, z: 0, duration: 0.12)
                ]))
            }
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
        let x = Float(node.position.x) + sin(rollHeading) * rollSpeed * delta
        let z = Float(node.position.z) + cos(rollHeading) * rollSpeed * delta
        spot = (x, z)
        node.position = SCNVector3(CGFloat(x), -Self.radius, CGFloat(z))
        // The skin turns by the distance covered, so the ball rolls rather than sliding.
        skin.eulerAngles = SCNVector3(skin.eulerAngles.x + CGFloat(rollSpeed * delta / Float(Self.radius)),
                                      0,
                                      CGFloat(sin(rollHeading) * rollSpeed * delta / Float(Self.radius)))
    }

    /// She has reached it and nosed it: it rolls off away from her nose.
    func push(towards heading: Float) {
        guard isOut, !isHeld, !falling else { return }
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
        rollSpeed = max(0.6, min(2.2, distance * 1.6))
        didRollHome = true
    }

    /// Brought back: it stops where it fell, and lies there until it is taken away.
    func settle() {
        rollSpeed = 0
        restRemaining = 0
    }

    /// True while it is rolling from one of her pushes, so it is not pushed again mid-roll.
    var isRolling: Bool { rollSpeed > 0.05 }
    /// Whether the ball is resting at the spot it fell on, brought back by her.
    var isHome: Bool {
        guard isOut, !isHeld, !falling else { return false }
        let dx = home.x - spot.x
        let dz = home.z - spot.z
        return (dx * dx + dz * dz).squareRoot() < 0.30 && pushes >= 3
    }

    func pickUp() {
        guard isOut else { return }
        isHeld = true
        falling = false
        rollSpeed = 0
        node.removeAllActions()
    }

    func carry(to point: (x: Float, z: Float)) {
        guard isHeld else { return }
        spot = point
        node.position = SCNVector3(CGFloat(point.x), 0.36, CGFloat(point.z))
    }

    func letGo(at point: (x: Float, z: Float)) {
        guard isHeld else { return }
        isHeld = false
        spot = point
        height = 0.36
        fallSpeed = 0
        falling = true
        node.position.y = CGFloat(height)
    }

    func hide() {
        isOut = false
        isHeld = false
        falling = false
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

        // The bright band round the middle, which shows how it turns as it rolls.
        let band = SCNTorus(ringRadius: Self.radius * 0.99, pipeRadius: Self.radius * 0.13)
        let bandMaterial = SCNMaterial()
        bandMaterial.lightingModel = .physicallyBased
        bandMaterial.diffuse.contents = NSColor(srgbRed: 0.98, green: 0.95, blue: 0.88, alpha: 1)
        bandMaterial.roughness.contents = 0.6
        band.firstMaterial = bandMaterial
        let bandNode = SCNNode(geometry: band)
        bandNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)

        skin.addChildNode(SCNNode(geometry: sphere))
        skin.addChildNode(bandNode)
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

    private let waterNode = SCNNode()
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
        node.position = SCNVector3(CGFloat(point.x), CGFloat(height), CGFloat(point.z))
        node.eulerAngles = SCNVector3(0, CGFloat(Float.random(in: 0...(2 * .pi))), 0)

        self.height = height
        fallSpeed = 0
        falling = true
        isOut = true
    }

    func update(delta: Float) {
        guard isOut else { return }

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

        // Empty and left alone, it is taken away after a while.
        guard water <= 0.001 else { return }
        restRemaining += delta
        if restRemaining > 40 {
            hide()
        } else if restRemaining > 35 {
            node.opacity = CGFloat(max(0, (40 - restRemaining) / 5))
        }
    }

    /// Takes a gulp out of it, so the water in it goes down.
    func drink(_ amount: Float) {
        guard isOut else { return }
        water = max(0, water - amount)
        setWater(water)
        restRemaining = 0
    }

    func hide() {
        isOut = false
        falling = false
        node.removeAllActions()
        node.isHidden = true
    }

    private func setWater(_ level: Float) {
        let surface = max(0.0001, CGFloat(level))
        waterNode.scale = SCNVector3(1, surface, 1)
        waterNode.position.y = Self.depth * 0.82 * surface
        waterNode.isHidden = level <= 0.01
    }

    private func build() {
        // The pail: a wall with no bottom, so the water inside is seen from above.
        let pail = SCNCylinder(radius: Self.radius, height: Self.depth)
        pail.radialSegmentCount = 28
        let metal = SCNMaterial()
        metal.lightingModel = .physicallyBased
        metal.diffuse.contents = NSColor(srgbRed: 0.62, green: 0.66, blue: 0.70, alpha: 1)
        metal.roughness.contents = 0.35
        metal.metalness.contents = 0.85
        pail.firstMaterial = metal
        let pailNode = SCNNode(geometry: pail)
        pailNode.position.y = Self.depth / 2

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

        // The water: a disc that rises and falls with how much is left in it.
        let surface = SCNCylinder(radius: Self.radius * 0.88, height: Self.depth * 0.8)
        let water = SCNMaterial()
        water.lightingModel = .physicallyBased
        water.diffuse.contents = NSColor(srgbRed: 0.30, green: 0.52, blue: 0.72, alpha: 0.85)
        water.roughness.contents = 0.08
        water.metalness.contents = 0.0
        water.transparency = 0.75
        surface.firstMaterial = water
        waterNode.geometry = surface

        node.addChildNode(pailNode)
        node.addChildNode(rimNode)
        node.addChildNode(handleNode)
        node.addChildNode(waterNode)
    }
}
