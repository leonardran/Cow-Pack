//
//  CowTalk.swift
//  Cow Pack 🐄
//

import AppKit
import Foundation

/// Her voice: what you say to her is answered from her own lines, and she knows enough of what you
/// are doing to talk about it. Nothing leaves the Mac to make her answer.
final class CowTalk {

    /// One line of the conversation shown in her window.
    struct Line: Identifiable {
        let id = UUID()
        let fromHer: Bool
        let text: String
    }

    /// The language she must answer in, when one has been chosen; automatic follows the person.
    var language: CowSettings.Language = .automatic

    /// The last app you were in that wasn't this one, and its window when macOS lets us see it.
    private var context = ""
    private var watcher: NSObjectProtocol?

    init() {
        context = Self.describeFrontmost()
        watcher = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            let described = Self.describeFrontmost()
            guard let self, !described.isEmpty else { return }
            self.context = described
        }
    }

    deinit {
        if let watcher {
            NSWorkspace.shared.notificationCenter.removeObserver(watcher)
        }
    }

    /// What she says back, from her own lines.
    func reply(to message: String, name: String) -> String {
        CowChatter.answer(to: message, where: context, name: name, dutch: language.isDutch)
    }

    // MARK: - Where you are

    /// The frontmost app, unless it is this one, with its window title where macOS allows it.
    private static func describeFrontmost() -> String {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier,
              let name = app.localizedName
        else { return "" }
        if let title = windowTitle(of: app.processIdentifier) {
            return "\(name), in a window called “\(title)”"
        }
        return name
    }

    /// Titles of other apps' windows only come through with screen recording allowed; without it
    /// this simply finds nothing, and she talks about the app alone.
    private static func windowTitle(of pid: pid_t) -> String? {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                       kCGNullWindowID) as? [[String: Any]]
        else { return nil }

        for window in windows
            where (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid {
            if let layer = window[kCGWindowLayer as String] as? Int, layer != 0 { continue }
            if let title = window[kCGWindowName as String] as? String, !title.isEmpty {
                return title
            }
        }
        return nil
    }
}
