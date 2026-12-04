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
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var petPanel: PetPanel?
    private var petView: PetSceneView?
    private var statusItem: NSStatusItem?
    private var hideItem: NSMenuItem?
    private var modelMenu: NSMenu?
    private var sizeMenu: NSMenu?
    private var settingsWindow: NSWindow?
    private var settingsModel: SettingsModel?

    private let settings = CowSettings()

    func applicationDidFinishLaunching(_ notification: Notification) {
        showPetPanel()
        installStatusItem()
        settings.onChange = { [weak self] in self?.applySettings() }
        applySettings()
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
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.contentView = view
        panel.orderFrontRegardless()
        petPanel = panel
        petView = view
    }

    // MARK: - Menu bar

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "🐄"

        let menu = NSMenu()

        let version = NSMenuItem(title: "Cow Pack \(Self.versionText)", action: nil, keyEquivalent: "")
        version.isEnabled = false
        menu.addItem(version)
        menu.addItem(.separator())

        let models = NSMenu()
        for variant in CowVariant.all {
            let entry = NSMenuItem(title: variant.title, action: #selector(selectVariant(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = variant.id
            models.addItem(entry)
        }
        let modelItem = NSMenuItem(title: "Model", action: nil, keyEquivalent: "")
        modelItem.submenu = models
        menu.addItem(modelItem)
        modelMenu = models

        let sizes = NSMenu()
        for size in CowSize.all {
            let entry = NSMenuItem(title: size.title, action: #selector(selectSize(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = size.id
            sizes.addItem(entry)
        }
        let sizeItem = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizes
        menu.addItem(sizeItem)
        sizeMenu = sizes

        menu.addItem(.separator())

        let settingsEntry = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsEntry.target = self
        menu.addItem(settingsEntry)

        let hide = NSMenuItem(title: "Remove Cow", action: #selector(toggleCow), keyEquivalent: "")
        hide.target = self
        menu.addItem(hide)
        hideItem = hide

        let update = NSMenuItem(title: "Update Cow…", action: #selector(updateCow), keyEquivalent: "")
        update.target = self
        menu.addItem(update)

        let quit = NSMenuItem(title: "Quit Cow Pack", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    private static var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (build \(build))"
    }

    // MARK: - Settings

    private func applySettings() {
        petView?.apply(settings: settings)
        settingsModel?.refresh()

        for entry in modelMenu?.items ?? [] {
            entry.state = (entry.representedObject as? String) == settings.variantID ? .on : .off
        }
        for entry in sizeMenu?.items ?? [] {
            entry.state = (entry.representedObject as? String) == settings.sizeID ? .on : .off
        }
    }

    @objc private func selectVariant(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        settings.variantID = id
    }

    @objc private func selectSize(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        settings.sizeID = id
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
            window.title = "Cow Pack Settings"
            window.contentView = hosting
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }

        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: - The cow itself

    /// Removes the cow from the desktop, and brings it back again on the next click.
    @objc private func toggleCow() {
        guard let petView else { return }
        let show = !petView.isCowVisible
        petView.setCowVisible(show)
        hideItem?.title = show ? "Remove Cow" : "Bring Cow Back"
    }

    /// Rebuilds this very copy of the app from its project folder and starts it again, so a new
    /// cow never means downloading anything. The app can't replace itself while it is running,
    /// so a small helper waits for it to quit and does the swap.
    @objc private func updateCow() {
        guard let project = Bundle.main.object(forInfoDictionaryKey: "CowProjectPath") as? String,
              FileManager.default.fileExists(atPath: project + "/build-app.sh")
        else {
            showAlert("Cow Pack can't find its project folder",
                      "The folder holding build-app.sh has moved. Build again from there, or start Cow Pack from a fresh copy.")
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
            showAlert("The update couldn't start", error.localizedDescription)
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
