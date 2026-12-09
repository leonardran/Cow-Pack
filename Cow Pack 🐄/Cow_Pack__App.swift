//
//  Cow_Pack__App.swift
//  Cow Pack 🐄
//

import AppKit
import SwiftUI

@main
struct CowPackApp {
    /// `NSApplication.delegate` is a weak reference, so the delegate has to be kept alive here.
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

/// Owns the full-screen transparent panel the cow lives on, the menu bar item and the settings page.
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var petPanel: PetPanel?
    private var petView: PetSceneView?
    private var statusItem: NSStatusItem?
    private var hideItem: NSMenuItem?
    private var talkItem: NSMenuItem?
    private var doingItem: NSMenuItem?
    private var settingsWindow: NSWindow?
    private var settingsModel: SettingsModel?
    private var talkWindow: NSWindow?
    private var talkModel: TalkModel?

    private let settings = CowSettings()
    private let talk = CowTalk()
    private let helper = CowHelper()

    func applicationDidFinishLaunching(_ notification: Notification) {
        showPetPanel()
        installStatusItem()
        settings.onChange = { [weak self] in self?.applySettings() }
        applySettings()
        greetAfterAWhile()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    // MARK: - The cow's stage

    private func showPetPanel() {
        guard let screen = NSScreen.main else { return }

        let petScene = PetScene()
        let view = PetSceneView(frame: NSRect(origin: .zero, size: screen.frame.size), petScene: petScene)

        let panel = PetPanel(contentRect: screen.frame,
                             styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered,
                             defer: false)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // She stays off a full-screen app's desktop and comes back when it shrinks again, which
        // is what leaving out .fullScreenAuxiliary does: her panel joins every ordinary space but
        // not the one an app has taken over.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.contentView = view
        panel.orderFrontRegardless()
        petPanel = panel
        petView = view
        view.onTalk = { [weak self] in self?.openTalk() }
        view.onMenu = { [weak self] point in self?.openMenu(at: point) }
        view.onWoke = { [weak self] in self?.greet() }
    }

    // MARK: - Menu bar

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "🐄"

        let menu = NSMenu()
        menu.delegate = self
        // The items that can be greyed out are managed by hand, so autoenabling cannot undo it.
        menu.autoenablesItems = false

        // What she is doing, kept up to date every time the menu opens.
        let doing = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        doing.isEnabled = false
        menu.addItem(doing)
        doingItem = doing

        menu.addItem(.separator())

        let talkEntry = NSMenuItem(title: word(.menuTalk), action: #selector(openTalk), keyEquivalent: "t")
        talkEntry.target = self
        menu.addItem(talkEntry)
        talkItem = talkEntry

        let hay = NSMenuItem(title: word(.menuHay), action: #selector(dropHay), keyEquivalent: "h")
        hay.keyEquivalentModifierMask = [.option]
        hay.target = self
        hay.image = NSImage(systemSymbolName: "leaf.fill", accessibilityDescription: nil)
        menu.addItem(hay)

        let grain = NSMenuItem(title: word(.menuGrain), action: #selector(dropGrain), keyEquivalent: "")
        grain.target = self
        menu.addItem(grain)

        let ball = NSMenuItem(title: word(.menuBall), action: #selector(dropBall), keyEquivalent: "")
        ball.target = self
        menu.addItem(ball)

        let water = NSMenuItem(title: word(.menuWater), action: #selector(dropBucket), keyEquivalent: "")
        water.target = self
        menu.addItem(water)

        menu.addItem(.separator())

        let hide = NSMenuItem(title: word(.menuHide), action: #selector(toggleCow), keyEquivalent: "")
        hide.target = self
        menu.addItem(hide)
        hideItem = hide

        let settingsEntry = NSMenuItem(title: word(.menuSettings), action: #selector(openSettings), keyEquivalent: ",")
        settingsEntry.target = self
        menu.addItem(settingsEntry)

        let update = NSMenuItem(title: word(.menuUpdate), action: #selector(updateCow), keyEquivalent: "")
        update.target = self
        menu.addItem(update)

        menu.addItem(.separator())

        let version = NSMenuItem(title: "Cow Pack \(Self.versionText)", action: nil, keyEquivalent: "")
        version.isEnabled = false
        menu.addItem(version)

        let copyright = NSMenuItem(title: "© Léonard Rancourt", action: nil, keyEquivalent: "")
        copyright.isEnabled = false
        menu.addItem(copyright)

        let quit = NSMenuItem(title: word(.menuQuit), action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    /// Her menu where she stands, from a right-click or a control-click on her.
    private func openMenu(at point: NSPoint) {
        guard let menu = statusItem?.menu else { return }
        menu.popUp(positioning: nil, at: point, in: nil)
    }

    /// One piece of the interface, in the language chosen for her.
    private func word(_ key: CowStrings.Key) -> String {
        CowStrings.text(key, dutch: settings.speaksDutch)
    }

    /// Keeps the menu bar's own words in her language, so switching it changes the menu at once.
    private func refreshMenuWords() {
        guard let menu = statusItem?.menu else { return }
        let titles: [(CowStrings.Key, Selector)] = [
            (.menuTalk, #selector(openTalk)),
            (.menuHay, #selector(dropHay)),
            (.menuGrain, #selector(dropGrain)),
            (.menuBall, #selector(dropBall)),
            (.menuWater, #selector(dropBucket)),
            (.menuSettings, #selector(openSettings)),
            (.menuUpdate, #selector(updateCow)),
            (.menuQuit, #selector(quit))
        ]
        for item in menu.items {
            guard let action = item.action,
                  let match = titles.first(where: { $0.1 == action })
            else { continue }
            let wanted = word(match.0)
            if item.title != wanted { item.title = wanted }
        }
        updateHideTitle()
        if let window = settingsWindow { window.title = word(.settingsWindowTitle) }
        if let window = talkWindow { window.title = word(.chatWindowTitle) }
    }

    /// Her menu says what a press on it will do: hide her while she is on the desktop, and bring
    /// her back while she is not, in the language chosen for her.
    private func updateHideTitle() {
        guard let hideItem else { return }
        let shown = petView?.isCowVisible ?? true
        let wanted = word(shown ? .menuHide : .menuShow)
        if hideItem.title != wanted { hideItem.title = wanted }
    }

    private static var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (build \(build))"
    }

    // MARK: - Settings

    private func applySettings() {
        talk.language = settings.spokenLanguage
        helper.onReminder = { [weak self] text in
            guard let self, self.settings.talkingEnabled else { return }
            let dutch = self.settings.speaksDutch
            self.petView?.say(dutch ? "Herinnering: \(text)" : "Reminder: \(text)")
        }
        talkItem?.isEnabled = settings.talkingEnabled
        if !settings.talkingEnabled { talkWindow?.close() }
        petView?.apply(settings: settings)
        settingsModel?.refresh()
        talkModel?.refresh()
        refreshMenuWords()
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let model = SettingsModel(store: settings)
            settingsModel = model

            let hosting = NSHostingView(rootView: SettingsView(settings: model))
            hosting.frame = NSRect(x: 0, y: 0, width: 460, height: 400)

            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 400),
                                  styleMask: [.titled, .closable, .miniaturizable],
                                  backing: .buffered,
                                  defer: false)
            window.title = word(.settingsWindowTitle)
            window.contentView = hosting
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }

        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Commands

    /// Does what she was told to, and says a word about it, in the language chosen for her:
    /// every line of the answer is one of her own, so nothing comes back in English when she
    /// has been set to Dutch.
    private func run(_ command: CowCommand) -> String {
        // Whoever is typing a command is plainly there, so she is not asleep with the Mac.
        petView?.wakeIfAsleep()
        let dutch = settings.speaksDutch

        switch command {
        case .moo:
            guard petView?.mooNow() == true else {
                return CowChatter.line(for: .mooKeptDown, dutch: dutch)
            }
            return CowChatter.line(for: .moo, dutch: dutch)
        case .dance:
            petView?.dance()
            return CowChatter.line(for: .dance, dutch: dutch)
        case .sleep:
            petView?.rest(.sleep)
            return CowChatter.line(for: .sleep, dutch: dutch)
        case .sit:
            petView?.rest(.sit)
            return CowChatter.line(for: .sit, dutch: dutch)
        case .stand:
            petView?.standUp()
            return CowChatter.line(for: .stand, dutch: dutch)
        case .hay:
            petView?.dropHay()
            return CowChatter.line(for: .hay, dutch: dutch)
        case .grain:
            petView?.dropGrain()
            return CowChatter.line(for: .grain, dutch: dutch)
        case .ball:
            petView?.dropBall()
            return CowChatter.line(for: .ball, dutch: dutch)
        case .water:
            petView?.dropBucket()
            return CowChatter.line(for: .water, dutch: dutch)
        case .come:
            petView?.comeToPointer()
            return CowChatter.line(for: .come, dutch: dutch)
        case .hide:
            petView?.setCowVisible(false)
            updateHideTitle()
            return CowChatter.line(for: .hide, dutch: dutch)
        case .show:
            petView?.setCowVisible(true)
            updateHideTitle()
            return CowChatter.line(for: .show, dutch: dutch)
        case .quiet:
            settings.mooEnabled = false
            return CowChatter.line(for: .quiet, dutch: dutch)
        case .loud:
            settings.mooEnabled = true
            return CowChatter.line(for: .loud, dutch: dutch)
        case .settings:
            openSettings()
            return CowChatter.line(for: .settings, dutch: dutch)
        case .help:
            return CowCommand.helpText(dutch: dutch)
        case .time:
            return helper.timeNow(dutch: dutch)
        case .date:
            return helper.dateNow(dutch: dutch)
        case .calc(let sum):
            guard let value = CowHelper.calculate(sum) else {
                return dutch
                    ? "Geef me een som, zoals /calc 12 * (3 + 4)."
                    : "Give me a sum, like /calc 12 * (3 + 4)."
            }
            return CowHelper.describe(value, dutch: dutch)
        case .note(let text):
            return helper.addNote(text, dutch: dutch)
        case .notes:
            return helper.listNotes(dutch: dutch)
        case .forget(let number):
            return helper.removeNote(at: number, dutch: dutch)
        case .remind(let text):
            guard let reminder = CowHelper.parseReminder("remind me in " + text) else {
                return dutch
                    ? "Zeg erbij hoe lang, zoals /remind 10 min stretch."
                    : "Tell me how long, like /remind 10 min stretch."
            }
            return helper.remind(inMinutes: reminder.minutes, text: reminder.text, dutch: dutch)
        case .reminders:
            return helper.pendingReminders(dutch: dutch)
        case .quit:
            // A moment to read the answer before she goes.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { NSApp.terminate(nil) }
            return CowChatter.line(for: .quit, dutch: dutch)
        case .unknown(let name):
            return CowChatter.unknown(name, dutch: dutch)
        }
    }

    // MARK: - The menu

    /// Keeps the line at the top of the menu saying what she is doing.
    func menuWillOpen(_ menu: NSMenu) {
        guard menu === statusItem?.menu else { return }

        refreshMenuWords()
        let name = settings.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let doing = CowStrings.doing(petView?.doing ?? "out of sight", dutch: settings.speaksDutch)
        doingItem?.title = name.isEmpty
            ? String(format: word(.doingPrefix), doing)
            : String(format: word(.doingWithName), name, doing)
    }

    // MARK: - Good morning

    /// She says good morning when you come back to the Mac, and when the app opens again after a
    /// while — but not every time it starts.
    private func greetAfterAWhile() {
        let last = UserDefaults.standard.object(forKey: Self.greetingDate) as? Date
        if let last, Date().timeIntervalSince(last) < 2 * 60 * 60 { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self else { return }
            self.petView?.wakeUp()
            self.greet()
        }
    }

    private static let greetingDate = "lastGreeting"
    /// The day she arrived, and the last birthday she was given.
    private static let arrivedDate = "cowArrived"
    private static let birthdayDate = "cowLastBirthday"

    /// A greeting that fits the hour, from her brain when she has one and from her own lines when
    /// she has not.
    private func greet() {
        let now = Date()
        if let last = UserDefaults.standard.object(forKey: Self.greetingDate) as? Date,
           now.timeIntervalSince(last) < 30 {
            return
        }
        UserDefaults.standard.set(now, forKey: Self.greetingDate)

        guard settings.talkingEnabled else { return }
        let hour = Calendar.current.component(.hour, from: now)
        let dutch = settings.speaksDutch

        // Her birthday comes before the greeting: a bale, a moo, and a word about the day.
        if celebrateBirthdayIfDue(now: now, dutch: dutch) { return }

        let own = CowChatter.greeting(dutch: dutch, hour: hour, name: settings.name)
        petView?.say(own)
    }

    /// Once a year, on the day she first arrived: hay, a moo and a line of her own.
    private func celebrateBirthdayIfDue(now: Date, dutch: Bool) -> Bool {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.arrivedDate) == nil {
            defaults.set(now, forKey: Self.arrivedDate)
            return false
        }
        guard let arrived = defaults.object(forKey: Self.arrivedDate) as? Date else { return false }

        let calendar = Calendar.current
        guard let thisYear = calendar.date(bySettingHour: 12, minute: 0, second: 0,
                                           of: now) else { return false }
        let month = calendar.component(.month, from: arrived)
        let day = calendar.component(.day, from: arrived)
        guard calendar.component(.month, from: thisYear) == month,
              calendar.component(.day, from: thisYear) == day
        else { return false }

        // Only once a year: the last birthday is remembered, and the day it fell on is enough.
        if let last = defaults.object(forKey: Self.birthdayDate) as? Date,
           calendar.isDate(last, equalTo: now, toGranularity: .year) {
            return false
        }
        defaults.set(now, forKey: Self.birthdayDate)

        petView?.dropHay()
        petView?.mooNow()
        petView?.say(CowChatter.birthdayLine(dutch: dutch, name: settings.name,
                                            years: calendar.component(.year, from: now)
                                                - calendar.component(.year, from: arrived)))
        return true
    }

    // MARK: - Talking to her

    @objc private func dropGrain() {
        petView?.dropGrain()
    }

    @objc private func dropBall() {
        petView?.dropBall()
    }

    @objc private func dropBucket() {
        petView?.dropBucket()
    }

    @objc private func openTalk() {
        guard settings.talkingEnabled else { return }
        if talkWindow == nil {
            let model = TalkModel(brain: talk,
                                  name: { [weak self] in self?.settings.name ?? "" },
                                  dutch: { [weak self] in self?.settings.speaksDutch ?? false })
            model.onSay = { [weak self] text in self?.petView?.say(text) }
            model.onCalled = { [weak self] in self?.petView?.comeToPointer() }
            model.onCommand = { [weak self] command in self?.run(command) ?? "I can't do that just now." }
            model.onCommandSaid = { [weak self] text in self?.petView?.reply(text) }
            model.onReminder = { [weak self] minutes, text in
                guard let self else { return "" }
                return self.helper.remind(inMinutes: minutes, text: text, dutch: self.settings.speaksDutch)
            }
            talkModel = model

            let hosting = NSHostingView(rootView: TalkView(talk: model))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 440),
                                  styleMask: [.titled, .closable, .miniaturizable],
                                  backing: .buffered,
                                  defer: false)
            window.title = word(.chatWindowTitle)
            window.contentView = hosting
            window.isReleasedWhenClosed = false
            window.center()
            talkWindow = window
        }

        NSApp.activate(ignoringOtherApps: true)
        talkWindow?.makeKeyAndOrderFront(nil)
    }

    /// Drops a bale of hay for her, from the menu bar.
    @objc private func dropHay() {
        petView?.dropHay()
    }

    // MARK: - The cow itself

    /// Removes the cow from the desktop, and brings it back again on the next click.
    @objc private func toggleCow() {
        guard let petView else { return }
        petView.setCowVisible(!petView.isCowVisible)
        updateHideTitle()
    }

    /// Rebuilds this very copy of the app from its project folder and starts it again, so a new
    /// cow never means downloading anything. The app can't replace itself while it is running,
    /// so a small helper waits for it to quit and does the swap.
    @objc private func updateCow() {
        guard let project = Bundle.main.object(forInfoDictionaryKey: "CowProjectPath") as? String,
              FileManager.default.fileExists(atPath: project + "/build-app.sh")
        else {
            showAlert(word(.updateFolderTitle), word(.updateFolderDetail))
            return
        }

        let appPath = Bundle.main.bundlePath
        let stagedPath = project + "/build/Cow Pack.app"
        let helper = """
        while /bin/kill -0 "$COW_PID" 2>/dev/null; do /bin/sleep 0.2; done
        cd "$COW_PROJECT" || exit 1
        if ! COW_OUTPUT_PATH="$COW_STAGED" /bin/bash ./build-app.sh > /tmp/cow-pack-update.log 2>&1; then
            /usr/bin/open "$COW_APP"
            exit 1
        fi
        /bin/rm -rf "$COW_APP.previous"
        if /bin/mv "$COW_APP" "$COW_APP.previous" 2>/dev/null; then
            if ! /usr/bin/ditto "$COW_STAGED" "$COW_APP"; then
                /bin/rm -rf "$COW_APP"
                /bin/mv "$COW_APP.previous" "$COW_APP"
            fi
        else
            /usr/bin/ditto "$COW_STAGED" "$COW_APP" || exit 1
        fi
        /bin/rm -rf "$COW_APP.previous"
        /usr/bin/open "$COW_APP"
        """

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = ["-c", helper]

        var environment = ProcessInfo.processInfo.environment
        environment["COW_PID"] = String(ProcessInfo.processInfo.processIdentifier)
        environment["COW_PROJECT"] = project
        environment["COW_APP"] = appPath
        environment["COW_STAGED"] = stagedPath
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            showAlert(word(.updateStartFailed), error.localizedDescription)
            return
        }

        NSApp.terminate(nil)
    }

    private func showAlert(_ message: String, _ detail: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.alertStyle = .warning
        alert.runModal()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
