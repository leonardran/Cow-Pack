//
//  CowWanderer.swift
//  Cow Pack 🐄
//

import Foundation
import SceneKit

/// Decides where the cow goes and how it moves there: plan a little route of waypoints in random
/// directions, wander it, then rest and pick something to do — glance around, sit down or
/// sleep — before moving on. Travelling always wins over idling. Her stride is measured out by how
/// far she actually travels, so her hooves stay on the ground she steps on, and her whole body
/// breathes, shifts and sways whether she is standing or walking.
///
/// All motion is in units per second, so it is the same at any frame rate. Dragging the cow lifts
/// it into the air.
final class CowWanderer {

    /// What the cow is doing while it stands still.
    enum Idle: String {
        case glance, sit, sleep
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

    /// A corner of her part of the desktop, which she can be told to keep off. In reading order,
    /// as the settings page lists them.
    enum Corner: String, CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    var area = Area() {
        didSet { keepInsideArea() }
    }
    /// Walking speed, in scene units per second (one unit is about 100 points on screen).
    var walkSpeed: Float = 0.95
    /// Where she was left, so she can walk back to it and start there next time.
    var home: (x: Float, z: Float)?
    /// A part of the desktop she keeps off, when the settings ask for one.
    var keepOut: Area?
    /// True while she is walking back to where she was left, after being carried off.
    private var goingHome = false
    /// How long she has been out and about since her last nap, in seconds.
    private var outFor: Float = 0
    /// How fast the cow can turn, in radians per second.
    var turnSpeed: Float = 2.3

    private(set) var heading: Float = 0.7
    private(set) var isDragging = false
    private(set) var isFlying = false
    /// What she is doing right now, in a few words, for the menu bar.
    var doing: String {
        if isSleepingWithMac { return "asleep with the Mac" }
        if isDragging { return "being carried" }
        if isEating { return "eating hay" }
        if isTalking { return "saying something" }
        if strokeLevel > 0.2 { return "being petted" }
        if isMoving { return "walking about" }
        switch idle {
        case .glance: return "looking around"
        case .sit: return "sitting down"
        case .sleep: return "napping"
        case nil: return "standing here"
        }
    }

    /// True while she is holding a bubble up over her head.
    var isTalking: Bool { talkRemaining > 0 }
    /// True while the cow is walking along its route.
    var isMoving: Bool { !isDragging && speed > 0.2 }

    /// How far through a step she is, from 0 to 1, which is when a hoof comes down.
    var stridePhase: Float { gait }
    /// True while she is in a trot rather than her usual amble, which rings the bell louder.
    var isTrotting: Bool { trotAmount > 0.5 }

    /// How far off the ground the cow is: 0 walking, 1 held up in the air.
    private(set) var lift: Float = 0
    /// What it is doing right now, when it is not walking.
    private(set) var idle: Idle?

    /// True while she is asleep because the Mac is: the screen is locked or the Mac is sleeping.
    private(set) var isSleepingWithMac = false
    /// How long she still has to stretch after waking, in seconds, and how long it lasts.
    private var stretching: Float = 0
    private let stretchLength: Float = 2.0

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
        /// Folds the model's own legs under her when she sits or lies down.
        var legFold: Float = 0
        /// Folds only her rear legs, for a sit: she sits back on them the way a dog does, with her
        /// front legs straight in front of her.
        var rearFold: Float = 0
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
            legFold += (target.legFold - legFold) * step
            rearFold += (target.rearFold - rearFold) * step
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

        mutating func step(delta: Float, target: Float, stiffness: Float = 70, damping: Float = 10.5) {
            let acceleration = (target - value) * stiffness - velocity * damping
            velocity += acceleration * delta
            value = min(max(value + velocity * delta, -1.4), 1.4)
        }
    }

    private let cow: CowModel
    private var x: Float = -1.6
    private var z: Float = 0.6
    private var route: [(x: Float, z: Float)] = []
    private var restRemaining: Float = 0.25
    private var idleRemaining: Float = 0
    /// True while she is holding a pose she was asked for, so saying a line doesn't stand her up.
    private var idleIsCommanded = false
    /// Set after an idle so the cow walks off instead of idling again straight away.
    private var walksNext = true
    private var speed: Float = 0
    /// How far through the stride she is, as a share of one four-beat step of every leg, how far
    /// she has travelled since she started walking, and how much of a walk is happening at all.
    private var gait: Float = 0
    private var travelled: Float = 0
    private var gaitAmount: Float = 0
    private var clock: Float = 0
    /// How quickly she is turning, so her body can lean into a turn.
    private var turnRate: Float = 0
    private var lastHeading: Float = 0.7

    /// Where the mouse is on the desktop, in scene units, set by the view every frame.
    var pointer: (x: Float, z: Float)?

    /// How she feels, which her walk, her ears and her lines follow.
    enum Mood {
        /// Her usual self.
        case plain
        /// Fed, and pleased about it: a little spring in her step and her ears up.
        case pleased
        /// Late at night: slower on her legs and her ears half down.
        case sleepy
    }

    /// Counts down to her next blink, and through the blink itself.
    private var blinkCooldown: Float = Float.random(in: 2.5...7)
    private var blinkRemaining: Float = 0
    /// How far her eyes are closed at this moment: 0 open, 0.6 shut.
    private var blinkAmount: Float {
        guard blinkRemaining > 0 else { return 0 }
        return sin((1 - blinkRemaining / 0.22) * .pi) * 0.6
    }

    /// The hour of the day, given by the view, so she is sleepy late at night.
    var hour = 12
    /// How long she stays pleased after a bale of hay, in seconds.
    private var pleasedRemaining: Float = 0

    /// How she feels right now.
    var mood: Mood {
        if pleasedRemaining > 0 { return .pleased }
        if hour >= 22 || hour < 6 { return .sleepy }
        return .plain
    }

    /// Whether the food she is going for suits her better than hay, which she hurries over to.
    private var hurriesForFood = false
    /// Where the ball is, while she is walking after it to nose it along.
    var playPoint: (x: Float, z: Float)?
    /// True while she is at the ball, up to her nose in it.
    var isPlaying: Bool { playPoint != nil }
    /// How much of a nose she has on the ball, for the pose.
    private var playAmount: Float = 0
    /// She has nosed the ball: a little hop, and a toss of her head, the way a cow plays.
    func kick() {
        guard !isSleepingWithMac, !isDragging, !isFlying, !isEating else { return }
        hopSpeed = max(hopSpeed, 0.45)
        headTilt = -0.22
        headTurn = 0.18 * (Bool.random() ? 1 : -1)
        sniffCooldown = Float.random(in: 3...6)
    }

    /// Where the bucket is, while she is walking over to drink from it.
    var drinkPoint: (x: Float, z: Float)?
    /// How much of the water she has drunk, from 0 to 1, and whether she is at it now.
    private(set) var drunk: Float = 0
    private(set) var isDrinking = false

    /// The bales lying on the desktop, so she can step over one that lands in her way.
    var bales: [(x: Float, z: Float)] = []
    /// A short wait after a hop, so she does not bounce along a row of them.
    private var hayHopCooldown: Float = 0

    /// Whether she walks after the mouse, keeping a little way behind it and never on top of it.
    var followsPointer = false
    /// How far behind the mouse she stops, in scene units.
    var pointerFollowDistance: Float = 1.7

    /// Her mother, when she is the calf following her: she keeps a little way behind, walks
    /// after her when she slips behind, trots when she is far, and stands beside her when she
    /// has caught up.
    var follow: (x: Float, z: Float)?
    /// How far behind her mother she likes to stand, in scene units.
    var followDistance: Float = 1.85
    /// True while she is trotting after her mother, for the pose that goes with it.
    private var followingTrot = false
    /// Counts down to her next glance or sit while she waits for her mother.
    private var followRest: Float = Float.random(in: 1...3)

    /// Where the screen she is looked at from sits, so she can look out at you.
    let viewer: (x: Float, z: Float) = (0, 15)

    /// How close the mouse has to come before she notices it, and how near she sniffs from.
    private let noticeDistance: Float = 2.5
    private let sniffDistance: Float = 1.0

    private var sniffCooldown: Float = Float.random(in: 1.5...3.5)
    private var sniffRemaining: Float = 0
    private var sniffPoint: (x: Float, z: Float)?
    private var petRemaining: Float = 0
    /// Where you called her to, while she is trotting over to it, and how long she has left to
    /// get there before she gives up and wanders off again.
    private var callPoint: (x: Float, z: Float)?
    private var callRemaining: Float = 0
    /// How much of a trot she is in: 0 her usual amble, 1 a full trot.
    private var trotAmount: Float = 0
    /// How long she still holds up what she is saying, and how much of that shows in her head.
    private var talkRemaining: Float = 0
    private var talkAmount: Float = 0
    /// How long she keeps her head turned towards you after you have spoken to her.
    private var talkLook: Float = 0
    /// Where a bale of hay is that she is going to eat, how long is left of the bite she is
    /// chewing, and how much of the bale she has eaten so far.
    private var foodPoint: (x: Float, z: Float)?
    /// Which bite she is in the middle of, how far through it, and how many she has had of the bale.
    private var bitePhase: Float = 0
    private var bitesDone: Int = 0
    /// How much of the chewing shows in her head.
    private var chewAmount: Float = 0
    private(set) var eaten: Float = 0
    private(set) var isEating = false
    /// How far her head is down over the bale.
    private var eatAmount: Float = 0
    /// How long she still has to dance, and how much of that shows.
    private var danceRemaining: Float = 0
    private var danceAmount: Float = 0

    /// One bite of hay: down to it, a pull that tears the mouthful off, then chewing with her head
    /// half up, and five of those to a bale.
    private static let biteLength: Float = 1.35
    private static let bitePullStart: Float = 0.45
    private static let bitePullLength: Float = 0.28
    private static let bitesPerBale: Float = 5
    /// How fast she trots, in scene units per second.
    private let trotSpeed: Float = 1.9
    /// Her head's turn and tilt, eased towards whatever she is looking at.
    private var headTurn: Float = 0
    private var headTilt: Float = 0
    private var headSquash: Float = 0
    private var hop: Float = 0
    private var hopSpeed: Float = 0
    /// Her ears flick on their own: two springs that are knocked now and then, so one ear twitches
    /// at a time instead of both of them moving together.
    private var leftEar: Float = 0
    private var leftEarSpeed: Float = 0
    private var rightEar: Float = 0
    private var rightEarSpeed: Float = 0
    private var twitchCountdown: Float = Float.random(in: 2...5)
    /// How much she is being stroked with the mouse right now, and which side the hand is on.
    private var strokeLevel: Float = 0
    private var strokeSide: Float = 0
    private var dragOffsetX: Float = 0
    private var dragOffsetZ: Float = 0
    private var pose = Pose()

    /// How big the look is drawn; the lift height follows it.
    var figureScale: CGFloat = 1

    // The ragdoll parts: they lag behind the drag and swing back into place.
    private var legSprings = [Spring](repeating: Spring(), count: 4)
    private var leanSpring = Spring()
    private var rollSpring = Spring()
    private var neckSpring = Spring()
    private var headSpring = Spring()
    private var tailSpring = Spring()
    private var jiggle = Spring()

    // Carrying her: where the mouse has her, how fast she is moving, and how hard she is being
    // swung about. Her body follows the mouse on a spring, so it is never stiff.
    private var dragTarget: (x: Float, z: Float)?
    private var velocityX: Float = 0
    private var velocityZ: Float = 0
    private var lastVelocityX: Float = 0
    private var lastVelocityZ: Float = 0
    private var accelX: Float = 0
    private var accelZ: Float = 0
    /// Falling back onto the desktop after she is let go.
    private var isFalling = false
    private var fallSpeed: Float = 0

    init(cow: CowModel) {
        self.cow = cow
        applyTransforms()
    }

    /// Starts her where she was left last time, if that spot is still on the desktop.
    func start(at point: (x: Float, z: Float)) {
        x = min(max(point.x, area.minX), area.maxX)
        z = min(max(point.z, area.minZ), area.maxZ)
        home = (x, z)
        applyTransforms()
    }

    /// The spot she is standing on now, to be saved and started from next time.
    var spot: (x: Float, z: Float) { (x, z) }

    /// Swaps the look of a cow that is already on the desktop, keeping where it stands.
    convenience init(cow: CowModel, adopting previous: CowWanderer) {
        self.init(cow: cow)
        x = previous.x
        z = previous.z
        heading = previous.heading
        area = previous.area
        walkSpeed = previous.walkSpeed
        turnSpeed = previous.turnSpeed
        home = previous.home
        keepOut = previous.keepOut
        figureScale = previous.figureScale
        isSleepingWithMac = previous.isSleepingWithMac
        stretching = previous.stretching
        applyTransforms()
    }

    // MARK: - Simulating

    func update(delta rawDelta: Float) {
        let delta = min(max(rawDelta, 0), 1.0 / 20.0)
        clock += delta

        // The mouse carries her on a spring, and letting go drops her back onto the desktop.
        carry(delta: delta)
        fall(delta: delta)

        if !isDragging {
            walk(delta: delta)
        } else {
            // Carried, her legs let go of the step they were in and hang.
            gaitAmount += (0 - gaitAmount) * min(1, delta * 5)
            trotAmount += (0 - trotAmount) * min(1, delta * 5)
        }
        updatePointer(delta: delta)
        updateDangle(delta: delta)
        updateEars(delta: delta)
        // A blink now and then, the way an eye closes and opens again.
        blinkCooldown = max(0, blinkCooldown - delta)
        blinkRemaining = max(0, blinkRemaining - delta)
        if blinkCooldown == 0, blinkRemaining == 0 {
            blinkRemaining = 0.22
            blinkCooldown = Float.random(in: 2.5...7)
        }

        // What she is saying fades in and out with the bubble over her head.
        talkRemaining = max(0, talkRemaining - delta)
        talkLook = max(0, talkLook - delta)
        pleasedRemaining = max(0, pleasedRemaining - delta)
        playAmount += ((playPoint != nil || drinkPoint != nil ? 1 : 0) - playAmount) * min(1, delta * 4)
        talkAmount += ((talkRemaining > 0 ? 1 : 0) - talkAmount) * min(1, delta * 6)
        eatAmount += ((isEating ? 1 : 0) - eatAmount) * min(1, delta * 5)
        // How long she has been up and about, for the nap she takes in the corner after a while.
        if idle == nil, !isEating, !isSleepingWithMac, !isDragging {
            outFor += delta
        }
        danceAmount += ((danceRemaining > 0 ? 1 : 0) - danceAmount) * min(1, delta * 5)
        let chewing: Float = isEating
            && bitePhase >= Self.bitePullStart + Self.bitePullLength ? 1 : 0
        chewAmount += (chewing - chewAmount) * min(1, delta * 8)

        // How fast she is turning, which is what tips her body into a turn.
        let turned = Self.shortestTurn(from: lastHeading, to: heading)
        lastHeading = heading
        let rate = delta > 0 ? turned / delta : 0
        turnRate += (rate - turnRate) * min(1, delta * 5)

        // Poses blend towards the idle the cow has picked, and back to standing for everything else.
        let target = (isDragging || isFlying) ? Pose() : targetPose()
        pose.ease(towards: target, delta: delta, rate: 3.2)

        applyTransforms(delta: delta)
    }

    /// Feeds how hard she is being swung about into the springs that carry her body, legs, neck and
    /// tail: she hangs heavy from the mouse, and everything settles slowly once she is put down.
    private func updateDangle(delta: Float) {
        let forward = min(10, max(-10, velocityX * sin(heading) + velocityZ * cos(heading)))
        let sideways = min(10, max(-10, velocityX * cos(heading) - velocityZ * sin(heading)))
        let pull = min(10, max(-10, accelX * sin(heading) + accelZ * cos(heading)))
        let shove = min(10, max(-10, accelX * cos(heading) - accelZ * sin(heading)))
        let carried = isDragging || isFlying || lift > 0.02

        // Her body lags the cursor, so a flick sends her swinging after it and stopping leaves her
        // rocking back the other way.
        let swaying = min(1, (velocityX * velocityX + velocityZ * velocityZ).squareRoot() / 2.5)
        let hang = carried ? sin(clock * 1.35) * (0.05 + 0.05 * swaying) : 0
        let swing = carried ? sin(clock * 1.1 + 0.8) * (0.04 + 0.04 * swaying) : 0

        leanSpring.step(delta: delta,
                        target: carried ? min(max(-pull * 0.016 - forward * 0.035 + hang, -0.55), 0.55) : 0,
                        stiffness: 26, damping: 5.2)
        rollSpring.step(delta: delta,
                        target: carried ? min(max(shove * 0.02 + sideways * 0.03 + swing, -0.45), 0.45) : 0,
                        stiffness: 22, damping: 4.6)

        // Four legs on long, soft springs, each with its own weight and stiffness, so they swing
        // out of step with her body and with each other.
        for index in legSprings.indices {
            let weight: Float = [1.0, 0.9, 0.84, 1.08][index]
            legSprings[index].step(delta: delta,
                                   target: carried
                                       ? min(max(-forward * 0.09 * weight - pull * 0.004, -0.7), 0.7)
                                       : 0,
                                   stiffness: 20 + Float(index % 2) * 3,
                                   damping: 3.6)
        }

        // Neck then head, one spring after another, so her head keeps wobbling after her body has
        // come to rest instead of moving with it.
        neckSpring.step(delta: delta,
                        target: carried ? min(max(-pull * 0.006 - forward * 0.02, -0.4), 0.4) : 0,
                        stiffness: 24, damping: 4.4)
        headSpring.step(delta: delta, target: neckSpring.value * 0.85,
                        stiffness: 19, damping: 3.4)

        // Her tail is the last of her to catch up.
        tailSpring.step(delta: delta,
                        target: carried ? min(max(-forward * 0.05 - shove * 0.004, -0.7), 0.7) : 0,
                        stiffness: 15, damping: 3.2)

        // The soft weight of her, jiggling when she is bumped or lands.
        jiggle.step(delta: delta, target: 0, stiffness: 120, damping: 10)
    }

    /// The mouse carries her: her body trails it on a spring, so she gathers speed, overshoots when
    /// it stops and swings wide when it turns.
    private func carry(delta: Float) {
        guard isDragging, let target = dragTarget else { return }

        let pullX = (target.x - x) * 58 - velocityX * 9.4
        let pullZ = (target.z - z) * 58 - velocityZ * 9.4
        velocityX += pullX * delta
        velocityZ += pullZ * delta
        x += velocityX * delta
        z += velocityZ * delta

        let wasX = x
        let wasZ = z
        keepInsideArea()
        if x != wasX || z != wasZ {
            // The edge of the desktop stops her, and she swings back from it.
            knock(impact: min(3, (velocityX * velocityX + velocityZ * velocityZ).squareRoot() * 0.5))
            velocityX = 0
            velocityZ = 0
        }

        let rateX = (velocityX - lastVelocityX) / max(delta, 0.0001)
        let rateZ = (velocityZ - lastVelocityZ) / max(delta, 0.0001)
        accelX += (min(60, max(-60, rateX)) - accelX) * min(1, delta * 10)
        accelZ += (min(60, max(-60, rateZ)) - accelZ) * min(1, delta * 10)
        lastVelocityX = velocityX
        lastVelocityZ = velocityZ
    }

    /// Letting go: she falls, bounces if she was dropped from high enough, and settles.
    private func fall(delta: Float) {
        if isFalling {
            fallSpeed += 15 * delta
            lift -= fallSpeed * delta
            if lift <= 0 {
                lift = 0
                if fallSpeed > 2.2 {
                    fallSpeed = -fallSpeed * 0.26
                    knock(impact: min(2.5, abs(fallSpeed) * 1.4))
                } else {
                    fallSpeed = 0
                    isFalling = false
                    knock(impact: 0.8)
                }
            }
            return
        }

        // Being carried: she comes up off the desktop the moment she is picked up, and goes back
        // down when she is set down again.
        let wantedLift: Float = (isDragging || isFlying) ? 1 : 0
        lift += (wantedLift - lift) * min(1, delta * 7)
    }

    /// Something knocks her: her legs and body jolt, then settle.
    private func knock(impact: Float) {
        jiggle.velocity += impact * 0.9
        for index in legSprings.indices {
            legSprings[index].velocity += (index % 2 == 0 ? 1 : -1) * impact * 0.5
        }
        neckSpring.velocity += impact * 0.3
    }

    /// Her ears flick on their own every few seconds, each on a spring that settles back to rest,
    /// so one ear twitches at a time rather than both of them together.
    private func updateEars(delta: Float) {
        leftEar += leftEarSpeed * delta
        leftEarSpeed -= leftEar * 96 * delta
        leftEarSpeed *= max(0, 1 - delta * 9)
        rightEar += rightEarSpeed * delta
        rightEarSpeed -= rightEar * 96 * delta
        rightEarSpeed *= max(0, 1 - delta * 9)

        twitchCountdown -= delta
        guard twitchCountdown <= 0 else { return }
        twitchCountdown = Float.random(in: 2.2...6.5)
        let flick = Float.random(in: 1.8...2.9)
        if Bool.random() {
            leftEarSpeed += flick
        } else {
            rightEarSpeed += flick
        }
    }

    /// How far her nose is down over the bale at this point in a bite.
    private var noseDown: Float {
        guard isEating else { return 0 }
        if bitePhase < 0.18 { return bitePhase / 0.18 }
        if bitePhase < Self.bitePullStart { return 1 }
        if bitePhase < Self.bitePullStart + Self.bitePullLength {
            return 1 - (bitePhase - Self.bitePullStart) / Self.bitePullLength * 0.45
        }
        return 0.55
    }

    private func walk(delta: Float) {
        var goalSpeed: Float = 0
        let headingBefore = heading
        followingTrot = false

        if isSleepingWithMac {
            // Asleep with the Mac: she stays where she is until you come back.
            goalSpeed = 0
        } else if stretching > 0 {
            // Up on her feet again, stretching before she goes on.
            goalSpeed = 0
            stretching = max(0, stretching - delta)
            if stretching == 0 {
                walksNext = true
                restRemaining = 0.4
            }
        } else if let call = callPoint {
            // Trotting over to where you called her.
            callRemaining -= delta
            let dx = call.x - x
            let dz = call.z - z
            let distance = (dx * dx + dz * dz).squareRoot()
            if distance < 0.30 || callRemaining <= 0 {
                // Arrived: she stops where you called her, faces the mouse and has a sniff.
                callPoint = nil
                route.removeAll()
                restRemaining = 0.6
                if let pointer {
                    sniffPoint = pointer
                    sniffRemaining = 2.0
                }
            } else {
                let facing = steer(towards: atan2(dx, dz), delta: delta)
                goalSpeed = trotSpeed * max(0, facing) * min(1, distance / 0.6)
            }
        } else if let play = playPoint {
            // The ball: she walks after it and noses it along.
            let dx = play.x - x
            let dz = play.z - z
            let distance = (dx * dx + dz * dz).squareRoot()
            if distance > 0.42 {
                let facing = steer(towards: atan2(dx, dz), delta: delta)
                goalSpeed = walkSpeed * max(0, facing) * min(1, distance / 0.5)
            } else {
                goalSpeed = 0
                _ = steer(towards: atan2(dx, dz), delta: delta)
            }
        } else if let drink = drinkPoint {
            // The bucket: she walks over to it, and then drinks with her head down.
            let dx = drink.x - x
            let dz = drink.z - z
            let distance = (dx * dx + dz * dz).squareRoot()
            isDrinking = false
            if distance > 0.5 {
                let facing = steer(towards: atan2(dx, dz), delta: delta)
                goalSpeed = walkSpeed * max(0, facing) * min(1, distance / 0.5)
            } else {
                // Standing at the pail, taking a gulp at a time.
                goalSpeed = 0
                _ = steer(towards: atan2(dx, dz), delta: delta)
                isDrinking = true
                drunk = min(1, drunk + delta / 9)
                if drunk >= 1 {
                    drinkPoint = nil
                    isDrinking = false
                    // Done: up comes her head, and she is pleased with the drink.
                    restRemaining = 0.6
                    pleasedRemaining = 45
                }
            }
        } else if let food = foodPoint {
            // Over to the bale, and then head down over it for a few bites.
            let dx = food.x - x
            let dz = food.z - z
            let distance = (dx * dx + dz * dz).squareRoot()
            if distance > 0.55 {
                let facing = steer(towards: atan2(dx, dz), delta: delta)
                // Hay a long way off, or a treat she likes better: she trots over to it rather than
                // ambling the whole way.
                let pace = distance > 2.5 || hurriesForFood ? trotSpeed * 0.85 : walkSpeed
                goalSpeed = pace * max(0, facing) * min(1, distance / 0.6)
                isEating = false
            } else {
                // Standing over it, taking one bite after another. The mouthful comes away as she
                // pulls, so the bale is eaten away between one bite and the next.
                goalSpeed = 0
                isEating = true
                _ = steer(towards: atan2(dx, dz), delta: delta)

                // A treat of grain is eaten twice as quick as a mouthful of hay.
                bitePhase += delta / Self.biteLength * (hurriesForFood ? 2 : 1)
                if bitePhase >= 1 {
                    bitePhase -= 1
                    bitesDone += 1
                }
                let pull = min(1, max(0, (bitePhase - Self.bitePullStart) / Self.bitePullLength))
                eaten = min(1, (Float(bitesDone) + pull) / Self.bitesPerBale)
                if bitesDone >= Int(Self.bitesPerBale) {
                    foodPoint = nil
                    isEating = false
                    hurriesForFood = false
                    // A bale eaten: she is pleased with herself for a while after.
                    pleasedRemaining = 60
                    walksNext = true
                    restRemaining = 0.6
                }
            }
        } else if danceRemaining > 0 {
            // Dancing: she stays on the spot and bounces instead of walking.
            goalSpeed = 0
            danceRemaining = max(0, danceRemaining - delta)
        } else if talkRemaining > 0 {
            // Saying something: she stands where she is and holds her head up to it.
            goalSpeed = 0
        } else if strokeLevel > 0.15 {
            // Being petted: she stands still and lets the hand move over her.
            goalSpeed = 0
        } else if followsPointer, let pointer {
            // Walking after the mouse: a little way behind it, and never underneath it.
            let dx = pointer.x - x
            let dz = pointer.z - z
            let distance = (dx * dx + dz * dz).squareRoot()
            if distance > pointerFollowDistance {
                let facing = steer(towards: atan2(dx, dz), delta: delta)
                let pace = distance > 3.5 ? trotSpeed * 0.9 : walkSpeed
                goalSpeed = pace * max(0, facing) * min(1, (distance - pointerFollowDistance) / 0.5)
            } else {
                // Close enough: she stops and stands by the mouse instead of crowding it.
                goalSpeed = 0
            }
            idle = nil
            idleRemaining = 0
            idleIsCommanded = false
            route.removeAll()
        } else if let mother = follow {
            // The calf keeps a little way behind her mother: she walks after her when she
            // slips behind, trots when she is far, and stands beside her when she has caught up.
            let dx = mother.x - x
            let dz = mother.z - z
            let distance = (dx * dx + dz * dz).squareRoot()
            let far = distance > followDistance + 0.55

            if distance > followDistance {
                // Catching up on her own legs, faster the further her mother has got away.
                followingTrot = far
                let facing = steer(towards: atan2(dx, dz), delta: delta)
                let hurry: Float = far ? trotSpeed * 0.9 : walkSpeed * 1.05
                goalSpeed = hurry * max(0, facing) * min(1, (distance - followDistance) / 0.5)
                idle = nil
                idleRemaining = 0
                idleIsCommanded = false
                followRest = Float.random(in: 1.2...3)
            } else if distance < followDistance * 0.55 {
                // Her mother has come right up to her: she steps aside to keep a little room.
                let facing = steer(towards: atan2(-dx, -dz), delta: delta)
                goalSpeed = walkSpeed * 0.55 * max(0, facing)
                idle = nil
                idleRemaining = 0
                idleIsCommanded = false
            } else {
                // Close enough: she stays beside her mother, looking around or sitting down.
                goalSpeed = 0
                if idle != nil {
                    idleRemaining -= delta
                    if idleRemaining <= 0 {
                        self.idle = nil
                        idleIsCommanded = false
                        followRest = Float.random(in: 2...6)
                    }
                } else {
                    followRest -= delta
                    if followRest <= 0 {
                        idle = Float.random(in: 0...1) < 0.34 ? .sit : .glance
                        idleRemaining = Float.random(in: 2.5...5.5)
                    }
                }
            }
        } else if sniffRemaining > 0, let point = sniffPoint {
            // Walk over to the mouse, stop just in front of it and turn to face it.
            let dx = point.x - x
            let dz = point.z - z
            let distance = (dx * dx + dz * dz).squareRoot()
            if distance > 0.32 {
                let facing = steer(towards: atan2(dx, dz), delta: delta)
                goalSpeed = walkSpeed * 0.65 * max(0, facing) * min(1, distance / 0.7)
            } else if let pointer {
                _ = steer(towards: atan2(pointer.x - x, pointer.z - z), delta: delta)
            }
        } else if idle != nil {
            idleRemaining -= delta
            if idleRemaining <= 0 {
                idle = nil
                idleIsCommanded = false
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
            // Carried off and put down far from where she was left: she finds her way back.
            if goingHome, let home {
                let dx = home.x - x
                let dz = home.z - z
                if (dx * dx + dz * dz).squareRoot() < 0.35 {
                    goingHome = false
                } else {
                    head(for: home)
                }
            } else if outFor > 150, idle == nil, route.isEmpty, !isEating, talkRemaining <= 0 {
                // Out and about for a long while: a quiet corner, and a nap in it.
                let corner = Self.corner(of: area)
                let distance = ((corner.x - x) * (corner.x - x) + (corner.z - z) * (corner.z - z)).squareRoot()
                if distance > 0.4 {
                    head(for: corner)
                } else {
                    outFor = 0
                    idle = .sleep
                    idleRemaining = Float.random(in: 12...20)
                    walksNext = false
                }
            }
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

        // Sleepy, she is a little slower on her legs; fed, she steps out.
        goalSpeed *= mood == .sleepy ? 0.88 : 1

        // A bale that lands in her way is stepped over, not walked through.
        hayHopCooldown = max(0, hayHopCooldown - delta)
        if speed > 0.35, hayHopCooldown == 0, !isEating {
            for bale in bales {
                let dx = bale.x - x
                let dz = bale.z - z
                guard (dx * dx + dz * dz).squareRoot() < 0.62 else { continue }
                // The one she has come over to eat is not jumped over: she stops at it.
                if let food = foodPoint, abs(food.x - bale.x) < 0.35, abs(food.z - bale.z) < 0.35 {
                    continue
                }
                hopSpeed = max(hopSpeed, 0.75)
                hayHopCooldown = 1.6
                break
            }
        }

        speed += (goalSpeed - speed) * min(1, delta * 8)
        if speed < 0.002 { speed = 0 }

        x += sin(heading) * speed * delta
        z += cos(heading) * speed * delta
        keepInsideArea()

        // Her stride is measured out by the distance she actually covers, so a hoof is only in
        // the air for as long as it takes to swing forward and land again: no skating. A turn
        // counts too, so she steps round on her legs instead of pivoting on stiff ones.
        let turned = abs(Self.shortestTurn(from: headingBefore, to: heading))
        travelled += speed * delta + turned * 0.42

        let cycleLength = max(0.30, cow.worldStride)
        gait = (travelled / cycleLength).truncatingRemainder(dividingBy: 1)

        let pace = min(1, speed / max(walkSpeed, 0.1))
        let turning = min(1, (delta > 0 ? turned / delta : 0) / 1.5)
        let stepping = max(pace, turning * 0.7)
        gaitAmount += (stepping * stepping - gaitAmount) * min(1, delta * 9)
        // A trot is a trot as long as she is going faster than her amble: the pose follows the
        // pace she is actually keeping, so it never settles back halfway to her destination.
        let trotting = callPoint != nil || followingTrot || speed > walkSpeed * 1.25
        trotAmount += ((trotting ? 1 : 0) - trotAmount) * min(1, delta * 3.5)
    }

    /// Turns towards a bearing, as fast as she can, and returns how squarely she is facing it.
    private func steer(towards wanted: Float, delta: Float) -> Float {
        let difference = Self.shortestTurn(from: heading, to: wanted)
        let maxTurn = turnSpeed * delta
        heading = Self.wrap(heading + min(max(difference, -maxTurn), maxTurn))
        return cos(Self.shortestTurn(from: heading, to: wanted))
    }

    /// Notices the mouse: she walks over to sniff it when it comes close, turns her head to
    /// follow it, and looks up and hops when a click pets her.
    private func updatePointer(delta: Float) {
        // The little hop settles back onto her feet.
        hop += hopSpeed * delta
        hopSpeed -= hop * 46 * delta
        hopSpeed *= max(0, 1 - delta * 7)
        if hop < 0 { hop = 0; hopSpeed = 0 }

        petRemaining = max(0, petRemaining - delta)
        // Petting fades away as soon as the mouse stops moving over her or leaves.
        strokeLevel = max(0, strokeLevel - delta * 0.55)
        sniffCooldown = max(0, sniffCooldown - delta)

        guard !isDragging, !isFlying else {
            sniffRemaining = 0
            sniffPoint = nil
            return
        }

        var targetTurn: Float = 0
        var targetTilt: Float = 0

        if sniffRemaining > 0 {
            sniffRemaining = max(0, sniffRemaining - delta)
            if let pointer {
                let wanted = Self.shortestTurn(from: heading, to: atan2(pointer.x - x, pointer.z - z))
                targetTurn = min(0.7, max(-0.7, wanted))
                targetTilt = 0.26 + sin(clock * 9.5) * 0.09
            }
            if sniffRemaining == 0 {
                sniffPoint = nil
                sniffCooldown = Float.random(in: 2.5...5)
            }
        } else if let pointer, sniffCooldown <= 0, !isSleepingWithMac {
            let distance = ((pointer.x - x) * (pointer.x - x) + (pointer.z - z) * (pointer.z - z)).squareRoot()
            if distance < noticeDistance, distance > sniffDistance {
                wake()
                sniffPoint = (pointer.x - (pointer.x - x) / distance * sniffDistance,
                              pointer.z - (pointer.z - z) / distance * sniffDistance)
                sniffRemaining = 2.4
            }
        }

        if petRemaining > 0 {
            // Look up, with a quick blink as her eyes close.
            let lift = sin(min(1, (0.9 - petRemaining) / 0.3) * .pi / 2)
            targetTurn = 0
            targetTilt = -0.34 * lift
            let blink = petRemaining > 0.68 && petRemaining < 0.78 ? 1 - abs(petRemaining - 0.73) / 0.05 : 0
            headSquash = Float(min(1, max(0, blink)))
        } else {
            headSquash = blinkAmount
        }

        if talkLook > 0, let pointer {
            // Talking to you: her head comes round to the mouse while she says her piece.
            let wanted = Self.shortestTurn(from: heading, to: atan2(pointer.x - x, pointer.z - z))
            targetTurn = min(0.75, max(-0.75, wanted))
            targetTilt = -0.05
        }

        if strokeLevel > 0.15 {
            // Stroked with the mouse: she lifts her head towards the hand and leans into it.
            targetTurn = 0.38 * strokeSide * strokeLevel
            targetTilt = -0.30 * strokeLevel + sin(clock * 5.5) * 0.04 * strokeLevel
        }

        headTurn += (targetTurn - headTurn) * min(1, delta * 6)
        headTilt += (targetTilt - headTilt) * min(1, delta * 8)
    }

    /// Moving the mouse over her pets her: she stops, leans into the hand and lifts her head.
    func stroke(at point: (x: Float, z: Float)) {
        guard !isDragging, !isFlying, !isSleepingWithMac else { return }
        let wasQuiet = strokeLevel < 0.2
        strokeLevel = min(1, strokeLevel + 0.12)
        strokeSide = min(1, max(-1, (point.x - x) * 0.9))
        if wasQuiet {
            hopSpeed = 0.30
            wake()
        }
    }

    /// A click without a drag pets her: she stands up, looks at you, blinks and hops once.
    func pet() {
        guard !isDragging, !isFlying, !isSleepingWithMac else { return }
        petRemaining = 0.9
        hopSpeed = 0.62
        sniffRemaining = 0
        sniffPoint = nil
        sniffCooldown = Float.random(in: 5...9)
        wake()
    }

    /// She dances: a bounce on her legs with her body swinging and her head going.
    func dance(for seconds: Float = 6) {
        guard !isSleepingWithMac, !isDragging else { return }
        idle = nil
        idleIsCommanded = false
        idleRemaining = 0
        route.removeAll()
        sniffRemaining = 0
        sniffPoint = nil
        talkRemaining = 0
        foodPoint = nil
        danceRemaining = seconds
        restRemaining = 0.3
        walksNext = true
    }

    /// She lies down to sleep, or sits, until she is woken or moves on by herself.
    func rest(_ what: Idle, for seconds: Float = 14) {
        guard !isSleepingWithMac, !isDragging else { return }
        route.removeAll()
        foodPoint = nil
        sniffRemaining = 0
        danceRemaining = 0
        idle = what
        idleRemaining = seconds
        idleIsCommanded = true
        walksNext = false
        restRemaining = 0.4
    }

    /// Up on her feet again.
    func standUp() {
        idle = nil
        idleRemaining = 0
        idleIsCommanded = false
        danceRemaining = 0
        route.removeAll()
        restRemaining = 0.4
        walksNext = true
    }

    /// Takes down whatever she was saying, for when talking is turned off.
    func stopTalking() {
        talkRemaining = 0
    }

    /// There is a bale of hay on the desktop: she goes over and eats it, a bite at a time. A bale
    /// she has already started on is picked up where she left off.
    func seeFood(at point: (x: Float, z: Float), alreadyEaten: Float = 0,
                 hurrying: Bool = false) {
        guard !isSleepingWithMac, !isDragging, !isFlying else { return }
        hurriesForFood = hurrying
        foodPoint = (min(max(point.x, area.minX), area.maxX),
                     min(max(point.z, area.minZ), area.maxZ))
        eaten = min(0.75, max(0, alreadyEaten))
        bitesDone = min(Int(Self.bitesPerBale) - 1,
                       max(0, Int((alreadyEaten * Self.bitesPerBale).rounded(.down))))
        bitePhase = 0
        isEating = false
        callPoint = nil
        idle = nil
        idleRemaining = 0
        route.removeAll()
        sniffRemaining = 0
        sniffPoint = nil
        restRemaining = 0
        walksNext = true
    }

    /// The bale is gone, whether she finished it or it faded away by itself.
    func foodGone() {
        foodPoint = nil
        bitePhase = 0
        bitesDone = 0
        isEating = false
        eaten = 0
        walksNext = true
        restRemaining = 0.5
    }

    /// She says something: the bubble goes up over her head and she stands still to say it.
    func say(_ text: String) {
        guard !isSleepingWithMac else { return }
        cow.say(text)
        talkRemaining = max(4.5, min(15, 3.2 + Float(text.count) * 0.07))
        // She looks at you before she answers, rather than talking on past you.
        talkLook = 2.2
        // A pose she was asked to hold stays, whatever she has to say about it.
        guard !idleIsCommanded else { return }
        idle = nil
        idleRemaining = 0
        route.removeAll()
        sniffRemaining = 0
        sniffPoint = nil
        restRemaining = 0.5
    }

    /// A ball is on the desktop: she walks after it, and noses it along when she reaches it.
    func play(with point: (x: Float, z: Float)) {
        guard !isSleepingWithMac, !isDragging, !isFlying else { return }
        playPoint = (min(max(point.x, area.minX), area.maxX),
                     min(max(point.z, area.minZ), area.maxZ))
        foodPoint = nil
        callPoint = nil
        idle = nil
        idleRemaining = 0
        route.removeAll()
        snacksGone()
    }

    /// The bucket is on the desktop: she walks over to drink from it.
    func drink(from point: (x: Float, z: Float)) {
        guard !isSleepingWithMac, !isDragging, !isFlying else { return }
        drinkPoint = (min(max(point.x, area.minX), area.maxX),
                      min(max(point.z, area.minZ), area.maxZ))
        drunk = 0
        isDrinking = false
        foodPoint = nil
        callPoint = nil
        playPoint = nil
        idle = nil
        idleRemaining = 0
        route.removeAll()
        snacksGone()
    }

    /// The ball or the bucket is gone: she stops going for it.
    func treatGone() {
        playPoint = nil
        drinkPoint = nil
        isDrinking = false
        route.removeAll()
        restRemaining = 0.4
    }

    private func snacksGone() {
        sniffRemaining = 0
        sniffPoint = nil
        restRemaining = 0
    }

    /// You called her: she turns towards the spot and trots over to it.
    func call(to point: (x: Float, z: Float)) {
        guard !isSleepingWithMac, !isDragging, !isFlying else { return }
        callPoint = (min(max(point.x, area.minX), area.maxX),
                     min(max(point.z, area.minZ), area.maxZ))
        callRemaining = 12
        idle = nil
        idleRemaining = 0
        route.removeAll()
        sniffRemaining = 0
        sniffPoint = nil
        restRemaining = 0
        strokeLevel = 0
        walksNext = true
    }

    // MARK: - Sleeping with the Mac
    /// The Mac is going to sleep, or the screen is locking: she lies down and sleeps with it.
    func sleepWithMac() {
        guard !isSleepingWithMac else { return }
        isSleepingWithMac = true
        stretching = 0
        idle = nil
        idleRemaining = 0
        route.removeAll()
        speed = 0
        restRemaining = 0
        strokeLevel = 0
        sniffRemaining = 0
        sniffPoint = nil
        headSquash = 0
    }

    /// Someone is there and talking to her, so she is not asleep with the Mac after all.
    func wakeIfAsleep() {
        guard isSleepingWithMac else { return }
        isSleepingWithMac = false
        stretching = 0
        restRemaining = 0
        walksNext = true
    }

    /// She gets up and stretches, as she does when she wakes from sleeping with the Mac.
    func stretch() {
        guard !isSleepingWithMac else { return }
        stretching = stretchLength
        restRemaining = 0
        walksNext = true
    }

    /// You are back: she wakes, stretches, and then carries on from where she was.
    func wakeWithMac() {
        guard isSleepingWithMac else { return }
        isSleepingWithMac = false
        stretching = stretchLength
        restRemaining = 0
        walksNext = true
    }

    /// Picks what the cow does after it has come to a stop.
    private func beginIdleOrWalk() {        if walksNext {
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
        if roll < 0.50 {
            chosen = .glance
        } else if roll < 0.82 {
            chosen = .sit
        } else {
            chosen = .sleep
        }

        idle = chosen
        idleRemaining = chosen == .sleep ? Float.random(in: 6...11) : Float.random(in: 3...7)
    }

    private func targetPose() -> Pose {
        // While the Mac sleeps or the screen is locked, she lies down with it.
        if isSleepingWithMac {
            var target = lyingPose()
            target.breathing = 0.6
            target.sleep = 1
            return target
        }

        // Once you are back she gets up and stretches, rump high and nose up, before she goes on.
        if stretching > 0 {
            let arc = sin(.pi * (1 - stretching / stretchLength))
            var target = Pose()
            target.bodyDrop = -0.06 * arc
            target.bodyPitch = 0.13 * arc
            target.headPitch = -0.34 * arc
            target.breathing = 0.3
            return target
        }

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

        case .sit:
            if cow.hasLimbs {
                // Sits the way a dog does: her rear legs fold under her and her rump drops onto the
                // desktop, while her front legs stay straight and hold her up in front.
                target.bodyDrop = 0.26
                target.bodyPitch = -0.12
                target.backFold = -1.40
                target.rearFold = 1
                target.headPitch = 0.08
            } else {
                target.bodyDrop = 0.24
                target.bodyPitch = -0.30
            }

        case .sleep:
            target = lyingPose()
            target.breathing = 1
            target.sleep = 1
        }
        return target
    }

    /// Lying down with her legs folded under her, which is how she sleeps.
    private func lyingPose() -> Pose {
        var target = Pose()
        if cow.hasLimbs {
            // Down on her belly with her legs tucked under her, and her neck curled round so her
            // head rests against her flank, which is how a cow sleeps.
            target.bodyDrop = 0.46
            target.bodyPitch = -0.04
            target.lyingFold = -0.40
            target.legSplay = 0.85
            target.legFold = 1
            target.headPitch = 0.62
            target.headYaw = 0.62
            target.roll = 0.08
        } else {
            // No legs to fold, so she lies over on her side instead of being squashed.
            target.bodyDrop = 0.34
            target.bodyPitch = -0.05
            target.roll = 1.15
        }
        return target
    }

    // MARK: - Dragging

    func beginDrag(at point: SCNVector3) {
        isDragging = true
        isFalling = false
        fallSpeed = 0
        dragOffsetX = x - Float(point.x)
        dragOffsetZ = z - Float(point.z)
        dragTarget = (x, z)
        velocityX = 0
        velocityZ = 0
        lastVelocityX = 0
        lastVelocityZ = 0
        accelX = 0
        accelZ = 0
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
        // Where the mouse wants her: the spring does the rest, so her body never snaps to it.
        let target = (x: Float(point.x) + dragOffsetX, z: Float(point.z) + dragOffsetZ)
        dragTarget = target

        // Moving the mouse off the spot she was grabbed at is what picks her up.
        if !isFlying, (abs(target.x - x) + abs(target.z - z)) > 0.12 {
            startFlying()
        }

        // However fast the mouse goes, she is never left hanging behind it.
        let dx = target.x - x
        let dz = target.z - z
        let distance = (dx * dx + dz * dz).squareRoot()
        if distance > 1.2 {
            let catchUp = (distance - 1.2) / distance
            x += dx * catchUp
            z += dz * catchUp
            keepInsideArea()
        }
    }

    func endDrag() {
        guard isDragging else { return }
        isDragging = false
        // Put down far from where she was left: she finds her way back there.
        if let home {
            let dx = home.x - x
            let dz = home.z - z
            goingHome = (dx * dx + dz * dz).squareRoot() > 2.0
        }
        isFlying = false
        dragTarget = nil
        velocityX = 0
        velocityZ = 0
        if lift > 0.02 {
            isFalling = true
            fallSpeed = 0
        }
        route.removeAll()
        restRemaining = 0.5
    }

    /// Standing back up after a click, a drag or a new destination.
    private func wake() {
        sniffRemaining = 0
        sniffPoint = nil
        idle = nil
        idleIsCommanded = false
        idleRemaining = 0
        route.removeAll()
        speed = 0
        restRemaining = 0.5
        walksNext = true
    }

    // MARK: - Route planning

    /// Sends her to a spot, on a route of one waypoint.
    private func head(for point: (x: Float, z: Float)) {
        let spot = keepOut.map { Self.outside($0, point.x, point.z) } ?? point
        route = [(min(max(spot.x, area.minX), area.maxX), min(max(spot.z, area.minZ), area.maxZ))]
    }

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
            var nextX = min(max(fromX + sin(bearing) * reach, area.minX), area.maxX)
            var nextZ = min(max(fromZ + cos(bearing) * reach, area.minZ), area.maxZ)
            // Her patch of the desktop is stepped around, never walked across.
            if let keepOut {
                let outside = Self.outside(keepOut, nextX, nextZ)
                nextX = outside.x
                nextZ = outside.z
            }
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
        guard !isDragging else { return }

        // A corner she keeps off is stepped out of, rather than stood in: a walk that drifts
        // across it is put back on its edge.
        if let keepOut, !isFlying {
            let out = Self.outside(keepOut, x, z)
            if out.x != x || out.z != z {
                x = out.x
                z = out.z
                idle = nil
                idleRemaining = 0
                route.removeAll()
                restRemaining = 0
            }
        }

        guard wasOutside else { return }

        // Reached a screen edge: head back towards the middle, but let the steering do the
        // turning so the cow never snaps round in a single frame.
        idle = nil
        route.removeAll()
        restRemaining = 0
        route.append((area.centerX + (x - area.centerX) * 0.5,
                      area.centerZ + (z - area.centerZ) * 0.5))
    }

    // MARK: - Posing

    private func applyTransforms(delta: Float = 1.0 / 60.0) {
        let airborne = lift
        let liftHeight = Float(figureScale) * 0.62
        let walking = gaitAmount * (1 - airborne)
        let cycle = gait * 2 * Float.pi
        let tuck = min(1, max(0, pose.legFold))

        // Her own legs step from the bones inside the mesh: every hoof is set on the ground and
        // carried back under her, and she sinks and tips as they take her weight.
        cow.stride = gait
        cow.gaitAmount = walking
        cow.legFold = pose.legFold
        cow.rearFold = pose.rearFold
        cow.headTurn = headTurn + pose.headYaw
            + sin(clock * 1.55) * 0.40 * danceAmount
            + sin(clock * 3.1) * 0.08 * danceAmount
        // Trotting, she carries her head higher than when she ambles; talking, she lifts it too,
        // and bobs it a little as the words come out.
        cow.legDangle = legSprings.map(\.value)
        // Dancing the Macarena she is up on her hind legs, with her front legs up like arms:
        // they go up one at a time and her hips swing the other way.
        if danceAmount > 0.001 {
            // Up on her hind legs, her front legs are her arms: they lift one at a time and
            // fold at the knee, so they bend rather than stretching out of her shoulder. Her hind
            // legs hold still under her, carrying her weight.
            cow.legDance = (0..<4).map { index in
                switch index {
                case 0: return (0.34 + sin(clock * 3.1) * 0.24) * danceAmount
                case 1: return (0.34 + sin(clock * 3.1 + .pi) * 0.24) * danceAmount
                default: return 0
                }
            }
        } else {
            cow.legDance = [0, 0, 0, 0]
        }

        // Dancing, she looks out at you instead of staring off across the desktop.
        if danceAmount > 0.3 {
            let toYou = atan2(viewer.x - x, viewer.z - z)
            headTurn = min(0.5, max(-0.5, Self.shortestTurn(from: heading, to: toYou)))
            headTilt = -0.16
        }
        cow.headTilt = headTilt + pose.headPitch - 0.14 * trotAmount - 0.10 * talkAmount
            + sin(clock * 8.5) * 0.025 * talkAmount
            + noseDown * 0.58 * eatAmount
            + playAmount * 0.22
            + (isDrinking ? 0.34 + sin(clock * 7.5) * 0.05 : 0)
            + sin(clock * 9.5) * 0.05 * chewAmount * eatAmount
            + (neckSpring.value + headSpring.value) * airborne
            + sin(clock * 5.2) * 0.12 * danceAmount
        cow.speechOpacity = talkAmount * (1 - airborne)
        cow.headSquash = headSquash
        cow.airborne = airborne
        cow.carryClock = clock
        // A trot is quicker and covers more ground per step than her usual amble, and it moves her
        // diagonal pairs together, with a moment in the air between them.
        cow.strideReach = 1 + 0.35 * trotAmount
        cow.trot = trotAmount
        // Her tail swishes all the time, faster when she walks, trails behind her turns, streams
        // out behind a trot and lies back when she settles down.
        let swish = clock * (1.45 + 1.5 * walking + 1.2 * trotAmount)
        cow.tailSwing = (sin(swish) * (0.20 + 0.16 * walking) * (1 + 0.4 * trotAmount)
            + sin(swish * 2.7) * 0.03) * (1 - 0.55 * tuck)
            + min(0.35, max(-0.35, turnRate * 0.12))
            + tailSpring.value * 0.6 + sin(clock * 5.2) * 0.22 * danceAmount
        cow.tailLift = 0.05 * sin(clock * 0.8) - 0.34 * tuck - 0.05 * walking + 0.22 * trotAmount
        // Her ears prick towards a hand or the mouse, droop as she falls asleep, and flick.
        let perked = (sniffRemaining > 0 ? 0.16 : 0) + 0.16 * strokeLevel - 0.22 * pose.sleep
            + (mood == .pleased ? 0.12 : 0) - (mood == .sleepy ? 0.10 : 0)
        cow.earLeft = 0.05 * sin(clock * 2.1) - 0.10 * airborne + perked + leftEar
            + sin(clock * 5.2) * 0.08 * danceAmount
        cow.earRight = 0.05 * sin(clock * 2.4 + 1.2) - 0.10 * airborne + perked + rightEar
            + sin(clock * 5.2 + 1.2) * 0.08 * danceAmount
        cow.earTurn = headTurn * 0.55 + sin(clock * 0.7) * 0.08
        cow.poseMesh(delta: delta)

        cow.root.position = SCNVector3(CGFloat(x), CGFloat(airborne * liftHeight), CGFloat(z))
        cow.root.eulerAngles = SCNVector3(0, CGFloat(heading), 0)

        // She is never quite still: she breathes, shifts her weight from one side to the other and
        // rolls a little over every step, so the whole body moves and not just her legs.
        let breathRate: Float = isSleepingWithMac ? 1.05 : 1.9
        let breath = sin(clock * breathRate) * (0.010 + 0.014 * pose.breathing)

        // Her front half leads a turn and her back half follows, her torso dips with every step,
        // and her chest and belly swell with each breath.
        let shoulders: Float = sin(cycle) * 0.045 * walking
        cow.spineTwist = shoulders + min(0.20, max(-0.20, turnRate * 0.05))
            + sin(clock * 5.2) * 0.16 * danceAmount
        cow.spineFlex = cos(cycle) * (0.02 + 0.02 * trotAmount) * walking
        cow.bellyBreath = (0.5 + 0.5 * sin(clock * breathRate)) * (0.55 + 0.45 * pose.breathing)
        let shift = sin(clock * 0.53) * 0.020 + sin(clock * 0.31 + 1.7) * 0.012
        let standing = 1 - walking
        let float = sin(clock * 3.1) * 0.035 * airborne
        let poseTilt: Float = cow.hasLimbs ? 1 : 0.35
        let lean = min(0.07, max(-0.07, turnRate * 0.04))

        // Standing up to dance, her weight comes onto her hind legs: she rises, so her rear hooves
        // stay on the desktop while her body tips back, and shifts back a little over them.
        let rearRoof: Float = 0.9
        let upright = danceAmount
        cow.rig.position = SCNVector3(CGFloat(sin(clock * 0.43) * 0.014 * standing),
                                      CGFloat(float + breath + hop - pose.bodyDrop - 0.06 * airborne
                                          - cow.strideDrop - 0.018 * eatAmount
                                          + abs(sin(clock * 3.1)) * 0.05 * danceAmount
                                          + rearRoof * sin(1.25) * upright),
                                      CGFloat(-rearRoof * (1 - cos(1.25)) * upright))
        cow.rig.scale = SCNVector3(CGFloat(1 + jiggle.value * 0.03),
                                    CGFloat(1 - pose.squash * 0.30 + breath * 0.55 - jiggle.value * 0.05),
                                    CGFloat(1 + jiggle.value * 0.03))

        // Carried by the scruff: nose up, body swinging after the mouse, everything floppy.
        let hang = -0.52 * airborne
        cow.rig.eulerAngles = SCNVector3(
            CGFloat(hang + (pose.bodyPitch * poseTilt) + cow.stridePitch + leanSpring.value
                + sin(cycle) * 0.014 * walking - 0.02 * sin(clock * 1.9) * pose.breathing
                + 0.035 * eatAmount
                // Up on her hind legs to dance, her body tips back until she is standing.
                - 1.25 * danceAmount),
            CGFloat(sin(clock * 0.37) * 0.020 * standing),
            CGFloat(cow.strideRoll + lean + shift * standing + sin(cycle) * 0.022 * walking
                + sin(clock * 2.3) * 0.05 * airborne * poseTilt + rollSpring.value + pose.roll
                + sin(clock * 4.2) * 0.035 * strokeLevel
                + sin(clock * 1.55) * 0.16 * danceAmount)
        )

        let swingLimit = cow.legSwing
        for (index, leg) in cow.legs.enumerated() {
            let side: Float = index % 2 == 0 ? -1 : 1
            let flutter = sin(clock * 5.0 + Float(index) * 1.7) * 0.20 * airborne * swingLimit
            let hanging = legSprings[index].value * swingLimit
            let foldForward = ((index >= 2 ? pose.backFold : 0) + pose.lyingFold) * swingLimit
            let splay = side * (pose.legSplay + 0.26 * airborne) * swingLimit
            let rest = index < cow.legRestAngles.count ? cow.legRestAngles[index] : SCNVector3(0, 0, 0)
            leg.eulerAngles = SCNVector3(rest.x + CGFloat(flutter + hanging + foldForward),
                                         rest.y,
                                         rest.z + CGFloat(splay))
        }

        cow.head.eulerAngles = SCNVector3(
            CGFloat(0.05 + 0.32 * airborne + headSpring.value + pose.headPitch),
            CGFloat(pose.headYaw),
            0
        )

        // The bell swings on her collar with her steps and her lean, and tucks under her chin
        // when she lies down.
        cow.bellPivot.eulerAngles = SCNVector3(
            CGFloat((sin(cycle * 2) * 0.16 * walking + leanSpring.value * 0.45) * (1 - tuck) - 1.05 * tuck),
            CGFloat(sin(clock * 1.4) * 0.06),
            CGFloat((sin(cycle) * 0.12 * walking + rollSpring.value * 0.35) * (1 - tuck))
        )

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

    /// Pushes a spot out of the part of the desktop she keeps off, to the nearest edge of it. A spot
    /// already outside comes back untouched.
    static func outside(_ keepOut: Area, _ x: Float, _ z: Float) -> (x: Float, z: Float) {
        guard x > keepOut.minX, x < keepOut.maxX, z > keepOut.minZ, z < keepOut.maxZ else { return (x, z) }
        let toLeft = x - keepOut.minX
        let toRight = keepOut.maxX - x
        let toBack = z - keepOut.minZ
        let toFront = keepOut.maxZ - z
        let nearest = min(toLeft, toRight, toBack, toFront)
        if nearest == toLeft { return (keepOut.minX, z) }
        if nearest == toRight { return (keepOut.maxX, z) }
        if nearest == toBack { return (x, keepOut.minZ) }
        return (x, keepOut.maxZ)
    }

    /// Her amble for the hour: slower in the morning, quicker in the evening.
    static func walkSpeed(forHour hour: Int) -> Float {
        switch hour {
        case 0..<5: return 1.1
        case 5..<11: return 0.72
        case 11..<19: return 0.95
        default: return 1.15
        }
    }

    /// Her shadow as the sun has it: short and round at noon, long and thin towards the evening,
    /// and reaching off to the side she is not standing on.
    static func shadow(forHour hour: Int) -> (length: CGFloat, width: CGFloat, offset: CGFloat) {
        // The sun is low in the morning and the evening, and highest at noon.
        let low: CGFloat
        switch hour {
        case 0..<6, 22...23: low = 0.25
        case 6..<10: low = 0.85
        case 10..<15: low = 0.1
        case 15..<19: low = 0.6
        default: low = 0.9
        }
        // Low sun, long shadow: it stretches away and thins out as it goes.
        let length = 1 + 1.1 * low
        let width = 1 - 0.22 * low
        // In the morning the sun is in the east, so her shadow falls to the west, and the other
        // way round towards the evening.
        let offset = hour < 12 ? -0.5 * low : 0.5 * low
        return (length, width, offset)
    }

    /// The patch of the desktop at one corner of it, which she keeps off: a third of the way
    /// across and down from that corner, so one corner stays clear and the rest of her part of
    /// the desktop is still hers.
    static func keptOff(_ corner: Corner, of area: Area) -> Area {
        let width = (area.maxX - area.minX) * 0.32
        let depth = (area.maxZ - area.minZ) * 0.32
        let left = corner == .topLeft || corner == .bottomLeft
        let bottom = corner == .bottomRight || corner == .bottomLeft
        return Area(minX: left ? area.minX : area.maxX - width,
                    maxX: left ? area.minX + width : area.maxX,
                    minZ: bottom ? area.maxZ - depth : area.minZ,
                    maxZ: bottom ? area.maxZ : area.minZ + depth)
    }

    /// The quietest corner of her part of the desktop, for a nap: the one furthest from the middle.
    static func corner(of area: Area) -> (x: Float, z: Float) {
        let x = abs(area.minX - area.centerX) > abs(area.maxX - area.centerX) ? area.minX : area.maxX
        let z = abs(area.minZ - area.centerZ) > abs(area.maxZ - area.centerZ) ? area.minZ : area.maxZ
        return (x, z)
    }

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
