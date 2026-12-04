//
//  PetPanel.swift
//  Cow Pack 🐄
//

import AppKit

/// A borderless, transparent panel that floats above normal windows without ever activating
/// the app or taking keyboard focus. Mouse events only reach it over the cow.
final class PetPanel: NSPanel {

    override var canBecomeKey: Bool { false }

    override var canBecomeMain: Bool { false }
}
