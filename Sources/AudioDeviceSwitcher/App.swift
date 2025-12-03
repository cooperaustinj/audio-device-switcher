//
//  App.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import SwiftUI
import AppKit

@main
struct AudioDeviceSwitcherApp: App {
    @StateObject private var audioManager = AudioDeviceManager()
    private let priorityStore = DevicePriorityStore.shared
    @State private var switchController: DeviceSwitchController?
    @State private var isInitialized = false

    init() {
        // Don't access NSApp here - it's not initialized yet
    }

    var body: some Scene {
        MenuBarExtra("Audio Device Switcher", systemImage: "speaker.wave.3") {
            MenuBarView(audioManager: audioManager)
                .onAppear {
                    // Only initialize once
                    guard !isInitialized else { return }
                    isInitialized = true

                    // Set activation policy for menu bar app (after app is initialized)
                    NSApp.setActivationPolicy(.accessory)

                    // Initialize and start monitoring immediately
                    Task { @MainActor in
                        // Start audio device monitoring
                        audioManager.startMonitoring()

                        // Create and start switch controller
                        let controller = DeviceSwitchController(
                            audioManager: audioManager,
                            priorityStore: priorityStore
                        )
                        self.switchController = controller  // CRITICAL: Retain controller!
                        controller.startMonitoring()

                        // Configure SettingsWindowManager with managers
                        SettingsWindowManager.shared.configure(
                            audioManager: audioManager,
                            priorityStore: priorityStore
                        )

                        print("✅ Audio Device Switcher initialized")
                        print("   Controller retained: \(self.switchController != nil)")
                    }
                }
        }
    }
}
