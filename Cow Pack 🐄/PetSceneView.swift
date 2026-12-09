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
    /// Her calf, when the settings ask for one, and whether they do.
    private var calf: Calf?
    private var calfEnabled = false

    private var ticker: Timer?
    private var lastTick: CFTimeInterval = CACurrentMediaTime()
    private var isDraggingCow = false
    private var needsAreaUpdate = true
    private var calibrationAttempts = 0
    /// True once she has been put where she was left, so a resize never moves her back there.
    private var placedForTheDay = false
    private let moo = MooEngine()
    /// What she says is read out in the Mac's own voice, when her settings ask for it.
    private let voice = CowVoice()
    private var mooCountdown: Float = Float.random(in: 6...16)
    /// Where she was left, under the names it is kept in between launches.
    private static let spotX = "cowSpotX"
    private static let spotZ = "cowSpotZ"
    /// Counts ticks between saving her spot, so it is not written thirty times a second.
    private var savedSpotTicks = 0
    /// Whether she has been put where she belongs for this launch, once her area is known.
    private var didPlaceHer = false
    /// Whether a click has petted her since her last line of her own.
    private var wasPetted = false
    /// The mood she was in the last time it was looked at, so a change can be said out loud.
    private var lastMood: CowWanderer.Mood = .plain
    private var settings: CowSettings?
    private var appliedScale: CGFloat = 0
    private var appliedModel = CowVariant.cow.id
    private var hoverTick = 0
    /// Where the mouse was the last time it was over her, to tell a stroke from a still hand.
    private var lastStrokePoint: CGPoint?
    /// Whether she may talk at all, from the settings page.
    private var talkingEnabled = true
    /// Counts down to her greeting after waking, so the stretch comes first.
    private var greetCountdown: Float = -1
    /// Counts down to the next question she asks you of her own accord.
    private var askCountdown: Float = Float.random(in: 90...200)
    /// The notifications that follow the Mac's sleep and its screen lock.
    private var watchers: [(centre: NotificationCenter, token: NSObjectProtocol)] = []
    /// The monitor that hears clicks on the desktop, and where the last one landed.
    private var callWatcher: Any?
    private var lastDesktopClick: (time: TimeInterval, point: CGPoint)?
    /// The bale she is going over to eat, the one being carried with the mouse, and the ball
    /// being carried with it.
    private var targetBale: HayBale?
    private var draggedBale: HayBale?
    private var draggedBall: Ball?
    private var draggedBucket: Bucket?
    /// Called when she is double-clicked, which is how you talk to her.
    var onTalk: (() -> Void)?
    /// Called a moment after she wakes, so she can wish you good morning.
    var onWoke: (() -> Void)?
    /// Called with a point on the screen when her menu is asked for where she stands.
    var onMenu: ((NSPoint) -> Void)?

    init(frame: NSRect, petScene: PetScene) {
        self.petScene = petScene
        self.wanderer = CowWanderer(cow: petScene.cow)
        super.init(frame: frame, options: nil)

        scene = petScene.scene
        pointOfView = petScene.cameraNode
        backgroundColor = .clear
        antialiasingMode = .none
        // A desktop pet doesn't need a game's frame rate: 30 frames a second keep the motion
        // smooth and halve the work of rendering the whole screen every frame.
        preferredFramesPerSecond = 30
        isPlaying = true
        rendersContinuously = true
        petScene.updateProjection(viewportSize: frame.size)
        startTicking()
        watchTheDay()
        watchForCalls()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Follows the Mac's day: when it goes to sleep or the screen locks she lies down with it, and
    /// when you are back she wakes up and stretches before carrying on.
    private func watchTheDay() {
        let workspace = NSWorkspace.shared.notificationCenter
        let screen = DistributedNotificationCenter.default()

        compose(workspace, [NSWorkspace.willSleepNotification,
                            NSWorkspace.screensDidSleepNotification]) {
            $0?.wanderer.sleepWithMac()
            $0?.calf?.wanderer.sleepWithMac()
        }
        compose(workspace, [NSWorkspace.didWakeNotification,
                            NSWorkspace.screensDidWakeNotification]) {
            $0?.wanderer.wakeWithMac()
            $0?.calf?.wanderer.wakeWithMac()
        }
        compose(screen, [Notification.Name("com.apple.screenIsLocked")]) {
            $0?.wanderer.sleepWithMac()
            $0?.calf?.wanderer.sleepWithMac()
        }
        compose(screen, [Notification.Name("com.apple.screenIsUnlocked")]) { $0?.wokeUp() }
    }

    private func compose(_ centre: NotificationCenter,
                         _ names: [Notification.Name],
                         then action: @escaping (PetSceneView?) -> Void) {
        for name in names {
            let token = centre.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                action(self)
            }
            watchers.append((centre, token))
        }
    }

    deinit {
        for watcher in watchers {
            watcher.centre.removeObserver(watcher.token)
        }
        if let callWatcher {
            NSEvent.removeMonitor(callWatcher)
        }
    }

    /// Clicks anywhere else on the desktop never reach this window, because it lets them through,
    /// so a global monitor is what hears them: a double-click calls her over, and an option-click
    /// drops a bale of hay.
    private func watchForCalls() {
        callWatcher = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            DispatchQueue.main.async { self?.desktopWasClicked(event) }
        }
    }

    private func desktopWasClicked(_ event: NSEvent) {
        let point = NSEvent.mouseLocation
        guard let window, isCowVisible else { return }
        let inView = convert(window.convertPoint(fromScreen: point), from: nil)

        if event.modifierFlags.contains(.option) {
            lastDesktopClick = nil
            if let ground = groundPoint(at: inView) {
                dropHay(at: (Float(ground.x), Float(ground.z)))
            }
            return
        }

        let now = CACurrentMediaTime()
        let previous = lastDesktopClick
        lastDesktopClick = (now, point)

        guard let previous,
              now - previous.time < NSEvent.doubleClickInterval,
              (point.x - previous.point.x) * (point.x - previous.point.x)
                + (point.y - previous.point.y) * (point.y - previous.point.y) < 36,
              let ground = groundPoint(at: inView)
        else { return }

        lastDesktopClick = nil
        wanderer.call(to: (Float(ground.x), Float(ground.z)))
    }

    // MARK: - Simulation

    private func startTicking() {
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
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
        updatePointer()
        wanderer.update(delta: delta)
        calf?.update(delta: delta, mother: wanderer)
        updateMoo(delta: delta)
        updateMood()
        updateShadow()
        updateNamePlate()
        updateHay(delta: delta)
        updateTreats(delta: delta)
        updateQuestions(delta: delta)
        updateClickThrough()
        updateFrameRate()
        saveHerSpot()
    }

    /// The mouse on the desktop, so the cow can notice it and turn her head towards it.
    private func updatePointer() {
        guard let window else { return }
        let point = convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        guard let ground = groundPoint(at: point) else { return }
        wanderer.pointer = (Float(ground.x), Float(ground.z))
    }

    /// Rests the whole scene while the cow stands still and only its idle pose moves, which
    /// is where most of the battery goes on a full-screen, always-on-top window.
    private func updateFrameRate() {
        let moving = wanderer.isMoving || (calf?.wanderer.isMoving ?? false) || isDraggingCow
            || draggedBall != nil || draggedBucket != nil || petScene.ball.isInTheAir
        let rate = moving ? 30 : 20
        if preferredFramesPerSecond != rate {
            preferredFramesPerSecond = rate
        }
    }

    override func layout() {
        super.layout()
        petScene.updateProjection(viewportSize: bounds.size)
        calibrationAttempts = 0
        needsAreaUpdate = true
    }

    // MARK: - Showing and hiding the cow

    var isCowVisible: Bool { !petScene.cow.root.isHidden }

    /// What she is doing right now, for the menu bar.
    var doing: String {
        isCowVisible ? wanderer.doing : "out of sight"
    }

    /// Takes the cow off the desktop, or puts it back, without stopping the app.
    func setCowVisible(_ visible: Bool) {
        petScene.cow.root.isHidden = !visible
        calf?.model.root.isHidden = !visible
        if !visible { voice.hush() }
        updateShadow()
        // Nothing on the desktop moves while the cow is away, so the screen can stop being redrawn.
        isPlaying = visible
        if !visible {
            window?.ignoresMouseEvents = true
        } else {
            lastTick = CACurrentMediaTime()
        }
    }

    /// Puts a bale of hay in front of her, falling onto the desktop, and brings her back for it
    /// if she was away.
    func dropHay() {
        bringHerBack()
        let here = wanderer.position
        let heading = wanderer.heading
        dropHay(at: (Float(here.x) + sin(heading) * 1.1, Float(here.z) + cos(heading) * 1.1))
    }

    /// Puts her back on the desktop when something is dropped for her while she is away, so no
    /// treat is ever dropped for nobody.
    private func bringHerBack() {
        if !isCowVisible { setCowVisible(true) }
    }

    /// Puts another bale of hay where you asked for one, and lets it fall to the desktop.
    func dropHay(at point: (x: Float, z: Float)) {
        let area = wanderer.area
        let spot = (min(max(point.x, area.minX), area.maxX),
                    min(max(point.z, area.minZ), area.maxZ))
        petScene.hay.drop(at: spot)
    }

    /// The bales: they fall, she goes for the nearest one lying there, and it shrinks as she eats.
    private func updateHay(delta: Float) {
        petScene.hay.update(delta: delta)

        // The bale she has gone over to shrinks as she takes bites out of it.
        if let bale = targetBale {
            if bale.isOut, !bale.isHeld {
                bale.shrink(to: wanderer.eaten)
            }
            if !bale.isOut || bale.isHeld {
                targetBale = nil
                wanderer.foodGone()
            }
        }

        // Where the bales are lying, so she can step over any that lands in her way.
        wanderer.bales = petScene.hay.resting.map {
            (Float($0.node.position.x), Float($0.node.position.z))
        }

        // With nothing in front of her, she makes for the closest bale that has landed.
        guard targetBale == nil else { return }
        let here = wanderer.position
        let nearest = petScene.hay.resting.min { first, second in
            Self.distance(from: first.node.position, to: here) < Self.distance(from: second.node.position, to: here)
        }
        guard let nearest else { return }

        targetBale = nearest
        wanderer.seeFood(at: (Float(nearest.node.position.x), Float(nearest.node.position.z)),
                         alreadyEaten: nearest.eaten, hurrying: nearest.kind == .grain)
    }

    private static func distance(from point: SCNVector3, to other: SCNVector3) -> CGFloat {
        let dx = point.x - other.x
        let dz = point.z - other.z
        return (dx * dx + dz * dz).squareRoot()
    }

    /// The ball and the bucket: how they fall and roll, and her part in them.
    private func updateTreats(delta: Float) {
        let ball = petScene.ball
        ball.update(delta: delta)
        petScene.bucket.update(delta: delta)

        guard !wanderer.isSleepingWithMac, !wanderer.isEating else { return }

        // The ball: she walks after it, noses it along, and it is brought back to where it fell.
        if ball.isOut, !ball.isHeld {
            if ball.pushes >= ball.plays, ball.isHome {
                // Back where it fell: it is left lying there, and she walks on rather than
                // standing over it until it is taken away.
                if ball.isRolling { ball.settle() }
                wanderer.playPoint = nil
            } else {
                let here = wanderer.position
                let spot = ball.spot
                let distance = Self.distance(from: SCNVector3(CGFloat(spot.x), 0, CGFloat(spot.z)),
                                              to: here)
                wanderer.playPoint = spot
                if distance < 0.5, ball.pushes < ball.plays, !ball.isRolling, !ball.isInTheAir {
                    // She has reached it: it rolls off away from her nose, and she hops after it.
                    let away = atan2(Float(here.x) - spot.x, Float(here.z) - spot.z)
                    ball.push(towards: away + Float.random(in: -0.6...0.6))
                    wanderer.kick()
                } else if ball.pushes >= ball.plays, !ball.isRolling, !ball.isInTheAir {
                    ball.rollHome()
                }
            }
        } else if wanderer.playPoint != nil {
            wanderer.playPoint = nil
        }

        // The bucket: she walks over and drinks, a gulp at a time.
        if petScene.bucket.isOut, petScene.bucket.water > 0.001 {
            if !wanderer.isDrinking {
                wanderer.drink(from: petScene.bucket.spot)
            }
            if wanderer.isDrinking {
                petScene.bucket.drink(delta * 0.055)
            }
        } else if wanderer.drinkPoint != nil {
            wanderer.treatGone()
        }
    }

    /// Puts a ball on the desktop for her, a little way from where she is, and brings her back
    /// for it if she was away.
    func dropBall() {
        bringHerBack()
        petScene.ball.drop(at: spotInFront())
    }

    /// Drops a handful of grain for her, which she likes better than hay and comes for twice as
    /// fast, and brings her back for it if she was away.
    func dropGrain() {
        bringHerBack()
        let bale = petScene.hay.drop(at: spotInFront(), kind: .grain)
        targetBale = bale
        wanderer.seeFood(at: (Float(bale.node.position.x), Float(bale.node.position.z)),
                         alreadyEaten: bale.eaten, hurrying: true)
    }

    /// Puts a bucket of water down for her, a little way from where she is, and brings her back
    /// for it if she was away.
    func dropBucket() {
        bringHerBack()
        petScene.bucket.drop(at: spotInFront())
    }

    /// A spot on the desktop a little way from her, where something new is put down.
    private func spotInFront() -> (x: Float, z: Float) {
        let here = wanderer.position
        let area = wanderer.area
        let ahead = wanderer.heading
        let x = min(max(Float(here.x) + sin(ahead) * 2.2, area.minX), area.maxX)
        let z = min(max(Float(here.z) + cos(ahead) * 2.2, area.minZ), area.maxZ)
        return (x, z)
    }

    /// You are back: she wakes, stretches, and greets you once the stretch has started.
    private func wokeUp() {
        wanderer.wakeWithMac()
        calf?.wanderer.wakeWithMac()
        greetCountdown = 0.7
    }

    /// Says what a command did, whatever the talking setting is: you asked her to do it.
    func reply(_ text: String) {
        wanderer.say(text)
        voice.say(text)
    }

    /// Wakes her with a stretch, as when the app comes back after a while.
    func wakeUp() {
        wanderer.wakeWithMac()
        wanderer.stretch()
        calf?.wanderer.wakeWithMac()
        calf?.wanderer.stretch()
    }

    /// Wakes her from sleeping with the Mac, because a command was given.
    func wakeIfAsleep() {
        wanderer.wakeIfAsleep()
        calf?.wanderer.wakeIfAsleep()
    }

    /// Now and then, when she has nothing else on, she asks you something herself.
    private func updateQuestions(delta: Float) {
        askCountdown -= delta
        guard askCountdown <= 0 else { return }
        askCountdown = Float.random(in: 150...340)

        guard talkingEnabled, !wanderer.isEating, !wanderer.isMoving, !wanderer.isTalking,
              !wanderer.isSleepingWithMac, isCowVisible, !isDraggingCow else { return }

        // Petted since her last line: the next one is about the hand, and uses her own name.
        if wasPetted {
            wasPetted = false
            wanderer.say(CowChatter.pettedLine(dutch: settings?.speaksDutch ?? false,
                                              name: settings?.name ?? ""))
            return
        }
        wanderer.say(CowChatter.question(dutch: settings?.speaksDutch ?? false))
    }

    /// She moos once, from the menu or a command, and says whether it was heard. Her calf moos
    /// too, whether her mother's voice came out or not.
    @discardableResult
    func mooNow() -> Bool {
        let heard = moo.mooNow()
        calf?.mooNow()
        return heard
    }

    /// She dances on the spot for a few seconds.
    func dance() {
        wanderer.dance()
    }

    /// She sits or lies down.
    func rest(_ what: CowWanderer.Idle) {
        wanderer.rest(what)
    }

    /// She gets up again.
    func standUp() {
        wanderer.standUp()
    }

    /// She trots over to wherever the mouse is.
    func comeToPointer() {
        if let pointer = wanderer.pointer {
            wanderer.call(to: pointer)
        }
    }

    /// Puts what she is saying in a bubble over her head, and has her stand still to say it.
    func say(_ text: String) {
        guard talkingEnabled else { return }
        wanderer.say(text)
        voice.say(text)
    }

    /// Starts her where she was left, and keeps her off a corner if the settings ask for one.
    /// The spot is only taken once, at the first calibration: the desktop being resized or a screen
    /// coming and going must not carry her back to where she was left last.
    private func placeHerForTheDay() {
        guard let settings else { return }
        if !placedForTheDay {
            placedForTheDay = true
            if settings.rememberSpot {
                let defaults = UserDefaults.standard
                if defaults.object(forKey: Self.spotX) != nil {
                    wanderer.start(at: (Float(defaults.double(forKey: Self.spotX)),
                                        Float(defaults.double(forKey: Self.spotZ))))
                }
            }
        }
        applyKeepOff(settings)
        applyHourlyPace()
    }

    /// Her own patch of the desktop: a corner she keeps off, when the settings ask for one.
    private func applyKeepOff(_ settings: CowSettings) {
        guard settings.keepOffCorner else {
            wanderer.keepOut = nil
            return
        }
        let area = wanderer.area
        let width = (area.maxX - area.minX) * 0.32
        let depth = (area.maxZ - area.minZ) * 0.32
        // The bottom right corner, where the Dock and its icons are.
        wanderer.keepOut = CowWanderer.Area(minX: area.maxX - width, maxX: area.maxX,
                                            minZ: area.maxZ - depth, maxZ: area.maxZ)
    }

    /// Slower in the morning, quicker in the evening.
    private func applyHourlyPace() {
        let hour = Calendar.current.component(.hour, from: Date())
        wanderer.hour = hour
        calf?.wanderer.hour = hour
        wanderer.walkSpeed = CowWanderer.walkSpeed(forHour: hour)
    }

    /// Saves where she is standing, now and then, so she starts there next time, and keeps her
    /// amble in step with the hour as the day goes on.
    private func saveHerSpot() {
        savedSpotTicks += 1
        guard savedSpotTicks % 90 == 0 else { return }
        applyHourlyPace()
        guard !isDraggingCow else { return }
        let spot = wanderer.spot
        let defaults = UserDefaults.standard
        defaults.set(Double(spot.x), forKey: Self.spotX)
        defaults.set(Double(spot.z), forKey: Self.spotZ)
    }

    /// Follows the settings: a new size only when it actually changed.
    func apply(settings: CowSettings) {
        self.settings = settings

        let rebuilt = appliedScale != settings.sizeScale || appliedModel != settings.modelID
        if rebuilt {
            appliedScale = settings.sizeScale
            appliedModel = settings.modelID
            rebuild(scale: settings.sizeScale, variant: settings.variant)
        }

        let calfChanged = calfEnabled != settings.calfEnabled
        calfEnabled = settings.calfEnabled
        if calfChanged || (rebuilt && calfEnabled) {
            rebuildCalf()
        }

        petScene.cow.setModelNudge(turnDegrees: Double(settings.modelTurn), scale: CGFloat(settings.modelScale))
        applyKeepOff(settings)
        applyHourlyPace()
        wanderer.followsPointer = settings.followPointer
        calf?.model.setModelNudge(turnDegrees: Double(settings.modelTurn), scale: CGFloat(settings.modelScale))
        calf?.setMotherScale(settings.sizeScale * CGFloat(settings.modelScale))
        moo.isMuted = !settings.mooEnabled
        moo.extraVoices = settings.extraVoices
        moo.loudMoo = settings.loudMoo
        moo.style = settings.chosenMooStyle
        calf?.isMuted = !settings.mooEnabled
        calf?.setMooStyle(settings.chosenMooStyle)
        talkingEnabled = settings.talkingEnabled
        if !talkingEnabled { wanderer.stopTalking() }
        voice.isDutch = settings.speaksDutch
        voice.isEnabled = settings.talkingEnabled && settings.voiceEnabled
        if !voice.isEnabled { voice.hush() }
        updateShadow()
    }

    /// Her name plate, above her head or at her collar, in the colour the settings ask for.
    private func updateNamePlate() {
        let plate = petScene.namePlate
        guard let settings, isCowVisible else {
            plate.hide()
            return
        }
        let place = NamePlate.Place(rawValue: settings.namePlate) ?? .collar
        guard place != .off else {
            plate.hide()
            return
        }
        plate.show(settings.name, colour: NamePlate.Colour(rawValue: settings.namePlateColour) ?? .cream)
        let liftHeight = wanderer.lift * Float(wanderer.figureScale) * 0.62
        plate.place(place,
                    at: SCNVector3(wanderer.position.x, CGFloat(liftHeight), wanderer.position.z),
                    scale: wanderer.figureScale, heading: wanderer.heading)
    }

    /// Resizes the cow without moving it off its spot.
    func rebuild(scale: CGFloat, variant: CowVariant = .cow) {
        let wasVisible = isCowVisible

        // A model that cannot be read leaves her as the cartoon cow rather than gone.
        var model = CowModel(variant: variant)
        if !model.loaded {
            model = CowModel(variant: .cow)
        }
        model.setScale(scale)
        petScene.replaceCow(with: model)

        wanderer = CowWanderer(cow: model, adopting: wanderer)
        wanderer.figureScale = scale

        model.root.isHidden = !wasVisible
    }

    /// Builds her calf in the look and size she has now, or takes her off the desktop, keeping
    /// where the last calf was so a new one doesn't jump to the middle of the screen.
    private func rebuildCalf() {
        let previous = calf
        if let previous {
            petScene.remove(calf: previous.model)
        }
        calf = nil

        guard calfEnabled else {
            updateShadow()
            return
        }

        let sizeScale = settings?.sizeScale ?? 1
        let motherScale = sizeScale * CGFloat(settings?.modelScale ?? 1)
        let calf = Calf(variant: settings?.variant ?? .cow,
                        scale: sizeScale * Calf.sizeOfMother,
                        motherScale: motherScale,
                        turn: settings?.modelTurn ?? 0,
                        nudge: settings?.modelScale ?? 1,
                        adopting: previous)
        petScene.add(calf: calf.model)
        calf.model.root.isHidden = !isCowVisible
        calf.isMuted = !(settings?.mooEnabled ?? true)
        self.calf = calf
        updateShadow()
    }

    /// Her mood, which her walk and her ears already follow, said out loud when it changes.
    private func updateMood() {
        let mood = wanderer.mood
        guard mood != lastMood else { return }
        lastMood = mood
        // Pleased after a bale and sleepy late at night are worth a word; back to her usual self
        // is not, or she would say it every time she stopped being pleased.
        guard mood != .plain else { return }
        say(CowChatter.moodLine(mood, dutch: settings?.speaksDutch ?? false,
                                name: settings?.name ?? ""))
    }

    /// A moo now and then, which is what a cow does: more often when she is walking about, less
    /// often while she stands or rests, and never while she is asleep with the Mac.
    private func updateMoo(delta: Float) {
        guard isCowVisible else { return }
        mooCountdown -= delta
        guard mooCountdown <= 0 else { return }

        mooCountdown = wanderer.isMoving ? Float.random(in: 10...28) : Float.random(in: 18...42)
        guard !wanderer.isSleepingWithMac, !wanderer.isEating else { return }
        moo.moo()
    }

    /// Their shadows sit on the desktop under them, shrink as they are picked up, and follow
    /// their size.
    private func updateShadow() {
        let shadowOn = (settings?.shadowEnabled ?? false) && isCowVisible

        let node = petScene.shadowNode
        node.isHidden = !shadowOn
        if shadowOn {
            let scale = wanderer.figureScale * (1 - 0.22 * CGFloat(wanderer.lift))
            let here = wanderer.position
            // The sun has a say in it: long and thin in the morning and the evening, short at noon.
            let shape = CowWanderer.shadow(forHour: wanderer.hour)
            node.position = SCNVector3(here.x + shape.offset * scale, node.position.y, here.z)
            node.scale = SCNVector3(scale * shape.length, scale * shape.width, 1)
            node.opacity = CGFloat(1 - 0.45 * wanderer.lift)
        }

        let calfNode = petScene.calfShadowNode
        calfNode.isHidden = !(shadowOn && calf != nil)
        if shadowOn, let calf {
            let scale = calf.wanderer.figureScale * (1 - 0.22 * CGFloat(calf.wanderer.lift))
            let here = calf.wanderer.position
            calfNode.position = SCNVector3(here.x, calfNode.position.y, here.z)
            calfNode.scale = SCNVector3(scale, scale, 1)
            calfNode.opacity = CGFloat(1 - 0.45 * calf.wanderer.lift)
        }
    }

    // MARK: - Click-through

    /// The window ignores the mouse everywhere except over the cow, so the desktop and every
    /// app underneath stay usable.
    private func updateClickThrough() {
        guard let window else { return }

        // The window keeps taking the mouse while something is being carried with it, so a drag
        // that strays off the ball or the bale is still felt.
        if isDraggingCow || draggedBale != nil || draggedBall != nil || draggedBucket != nil {
            if window.ignoresMouseEvents { window.ignoresMouseEvents = false }
            return
        }

        // The hit test is the expensive part, and it only has to be right often enough to feel
        // instant, so it runs a few times a second rather than on every frame.
        hoverTick += 1
        guard hoverTick % 2 == 0 else { return }

        let inView = convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        // One hit test answers for all of them, since it is the expensive part.
        let hits = hitTest(inView, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
        let overCow = hits.contains { owns($0.node, petScene.cow.root) }
        let ball = petScene.ball
        let interactive = overCow || hits.contains { hit in
            petScene.hay.bale(with: hit.node) != nil
                || (ball.isOut && owns(hit.node, ball.node))
                || (petScene.bucket.isOut && owns(hit.node, petScene.bucket.node))
        }
        if window.ignoresMouseEvents == interactive {
            window.ignoresMouseEvents = !interactive
        }

        // Moving the mouse over her is petting her; a still hand is not.
        if overCow, let previous = lastStrokePoint {
            let moved = ((inView.x - previous.x) * (inView.x - previous.x)
                + (inView.y - previous.y) * (inView.y - previous.y)).squareRoot()
            if moved > 1.5, let ground = groundPoint(at: inView) {
                wanderer.stroke(at: (Float(ground.x), Float(ground.z)))
            }
        }
        lastStrokePoint = overCow ? inView : nil
    }

    /// Whether a node is one of the things above, or one of its own parts.
    private func owns(_ node: SCNNode, _ root: SCNNode) -> Bool {
        var candidate: SCNNode? = node
        while let current = candidate {
            if current === root { return true }
            candidate = current.parent
        }
        return false
    }

    private func isOverCow(_ point: CGPoint) -> Bool {
        guard bounds.contains(point) else { return false }
        let hits = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
        return hits.contains { owns($0.node, petScene.cow.root) }
    }

    /// Which bale of hay is under the pointer, so it can be picked up and moved.
    private func bale(at point: CGPoint) -> HayBale? {
        guard bounds.contains(point) else { return nil }
        let hits = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
        for hit in hits {
            if let bale = petScene.hay.bale(with: hit.node) { return bale }
        }
        return nil
    }

    /// The bucket, when it is what the pointer is on, so it can be picked up and put down.
    private func bucket(at point: CGPoint) -> Bucket? {
        let bucket = petScene.bucket
        guard bucket.isOut, bounds.contains(point) else { return nil }
        let hits = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
        return hits.contains { owns($0.node, bucket.node) } ? bucket : nil
    }

    /// The ball, when it is what the pointer is on, so it can be picked up and put down.
    private func ball(at point: CGPoint) -> Ball? {
        let ball = petScene.ball
        guard ball.isOut, bounds.contains(point) else { return nil }
        let hits = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
        return hits.contains { owns($0.node, ball.node) } ? ball : nil
    }

    /// Where the pointer meets the desktop, worked out from the camera when the hit test finds
    /// nothing — a pointer outside the window, say — so a drag never stalls halfway.
    private func groundPointOrFallback(at point: CGPoint) -> SCNVector3? {
        if let ground = groundPoint(at: point) { return ground }

        let near = unprojectPoint(SCNVector3(point.x, point.y, 0))
        let far = unprojectPoint(SCNVector3(point.x, point.y, 1))
        let direction = SCNVector3(far.x - near.x, far.y - near.y, far.z - near.z)
        guard abs(direction.y) > 0.0001 else { return nil }
        let distance = -near.y / direction.y
        guard distance > 0 else { return nil }
        return SCNVector3(near.x + direction.x * distance, 0, near.z + direction.z * distance)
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
        let bottomInset: CGFloat = 90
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
        if !didPlaceHer {
            didPlaceHer = true
            placeHerForTheDay()
        }
        return true
    }

    // MARK: - Mouse

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// Control-click on her is a right-click, and both open her menu where she stands.
    override func rightMouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard isOverCow(point) else {
            super.rightMouseDown(with: event)
            return
        }
        openMenu(with: event)
    }

    /// Her menu, put up at the mouse rather than up in the menu bar.
    private func openMenu(with event: NSEvent) {
        guard let window, isCowVisible else { return }
        let onScreen = window.convertPoint(toScreen: event.locationInWindow)
        // The menu takes the mouse, so the window has to let the press through to it.
        window.ignoresMouseEvents = false
        onMenu?(onScreen)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)

        // Control-click is the other way of asking for her menu.
        if event.modifierFlags.contains(.control), isOverCow(point) {
            openMenu(with: event)
            return
        }

        // Any bale of hay can be picked up and put down somewhere else.
        if let bale = bale(at: point), let ground = groundPoint(at: point) {
            if targetBale === bale {
                targetBale = nil
                wanderer.foodGone()
            }
            draggedBale = bale
            bale.pickUp()
            bale.carry(to: (Float(ground.x), Float(ground.z)))
            window?.ignoresMouseEvents = false
            return
        }

        // The ball can be picked up too, and put down where it is dropped, where it bounces.
        if let ball = ball(at: point), let ground = groundPoint(at: point) {
            draggedBall = ball
            ball.pickUp()
            ball.carry(to: (Float(ground.x), Float(ground.z)))
            window?.ignoresMouseEvents = false
            return
        }

        // The bucket of water can be picked up too, so it is carried about the desktop.
        if let bucket = bucket(at: point), let ground = groundPoint(at: point) {
            draggedBucket = bucket
            bucket.pickUp()
            bucket.carry(to: (Float(ground.x), Float(ground.z)))
            window?.ignoresMouseEvents = false
            return
        }

        guard isOverCow(point), let ground = groundPoint(at: point) else {
            super.mouseDown(with: event)
            return
        }
        isDraggingCow = true
        wanderer.beginDrag(at: ground)
        window?.ignoresMouseEvents = false
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let ground = groundPointOrFallback(at: point) else { return }

        if let draggedBale {
            draggedBale.carry(to: (Float(ground.x), Float(ground.z)))
            return
        }
        if let draggedBall {
            draggedBall.carry(to: (Float(ground.x), Float(ground.z)))
            return
        }
        if let draggedBucket {
            draggedBucket.carry(to: (Float(ground.x), Float(ground.z)))
            return
        }

        guard isDraggingCow else { return }
        wanderer.startFlying()
        wanderer.drag(to: ground)
    }

    override func mouseUp(with event: NSEvent) {
        if let draggedBale {
            self.draggedBale = nil
            let point = convert(event.locationInWindow, from: nil)
            let ground = groundPoint(at: point)
                ?? SCNVector3(draggedBale.node.position.x, 0, draggedBale.node.position.z)
            let area = wanderer.area
            draggedBale.letGo(at: (min(max(Float(ground.x), area.minX), area.maxX),
                                      min(max(Float(ground.z), area.minZ), area.maxZ)))
            return
        }

        if let draggedBall {
            self.draggedBall = nil
            let point = convert(event.locationInWindow, from: nil)
            let ground = groundPoint(at: point)
                ?? SCNVector3(draggedBall.node.position.x, 0, draggedBall.node.position.z)
            // Put down within her reach, so she can still bring it back where it now lies.
            let area = wanderer.area
            draggedBall.letGo(at: (min(max(Float(ground.x), area.minX), area.maxX),
                                    min(max(Float(ground.z), area.minZ), area.maxZ)))
            return
        }

        if let draggedBucket {
            self.draggedBucket = nil
            let point = convert(event.locationInWindow, from: nil)
            let ground = groundPoint(at: point)
                ?? SCNVector3(draggedBucket.node.position.x, 0, draggedBucket.node.position.z)
            let area = wanderer.area
            draggedBucket.letGo(at: (min(max(Float(ground.x), area.minX), area.maxX),
                                       min(max(Float(ground.z), area.minZ), area.maxZ)))
            return
        }

        guard isDraggingCow else {
            super.mouseUp(with: event)
            return
        }
        let wasFlying = wanderer.isFlying
        isDraggingCow = false
        wanderer.endDrag()
        // A click that never turned into a drag pets her, and talks to her when that is allowed.
        if !wasFlying {
            wanderer.pet()
            wasPetted = true
            if talkingEnabled { onTalk?() }
        }
    }
}
