//
//  SettingsWindowManager.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import AppKit
import SwiftUI

class SettingsWindowDelegate: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        // Hide app from dock when window closes
        NSApp.setActivationPolicy(.accessory)
    }
}

class SettingsWindowManager {
    static let shared = SettingsWindowManager()

    private var windowController: NSWindowController?
    private var windowDelegate: SettingsWindowDelegate?
    private weak var audioManager: AudioDeviceManager?
    private var priorityStore: DevicePriorityStore?

    private init() {}

    func configure(audioManager: AudioDeviceManager, priorityStore: DevicePriorityStore) {
        self.audioManager = audioManager
        self.priorityStore = priorityStore
    }

    func showWindow() {
        guard let audioManager = audioManager,
            let priorityStore = priorityStore
        else {
            print("SettingsWindowManager not configured. Call configure() first.")
            return
        }

        // Recreate window if it doesn't exist or was closed
        if windowController == nil || windowController?.window == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 600, height: 700),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.center()
            window.title = "Audio Device Switcher Settings"
            window.contentView = NSHostingView(
                rootView: SettingsView(
                    audioManager: audioManager,
                    priorityStore: priorityStore
                ))

            // Set up delegate to detect window close
            let delegate = SettingsWindowDelegate()
            window.delegate = delegate
            self.windowDelegate = delegate

            let controller = NSWindowController(window: window)
            windowController = controller
        } else {
            // Update content view with current managers
            if let window = windowController?.window {
                window.contentView = NSHostingView(
                    rootView: SettingsView(
                        audioManager: audioManager,
                        priorityStore: priorityStore
                    ))
            }
        }

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        windowController?.showWindow(nil)
    }

    func closeWindow() {
        windowController?.close()
        // Hide app from dock when window is closed programmatically
        NSApp.setActivationPolicy(.accessory)
    }
}
