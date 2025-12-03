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
    
    init() {
        // Don't access NSApp here - it's not initialized yet
    }
    
    var body: some Scene {
        MenuBarExtra("Audio Device Switcher", systemImage: "speaker.wave.3") {
            MenuBarView(audioManager: audioManager)
                .onAppear {
                    // Set activation policy for menu bar app (after app is initialized)
                    NSApp.setActivationPolicy(.accessory)
                    
                    // Initialize switch controller
                    let controller = DeviceSwitchController(
                        audioManager: audioManager,
                        priorityStore: priorityStore
                    )
                    self.switchController = controller
                    
                    // Start monitoring
                    audioManager.startMonitoring()
                    controller.startMonitoring()
                    
                    // Configure SettingsWindowManager with managers
                    SettingsWindowManager.shared.configure(
                        audioManager: audioManager,
                        priorityStore: priorityStore
                    )
                }
        }
    }
}
