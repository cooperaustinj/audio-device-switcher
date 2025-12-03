//
//  MenuBarView.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var audioManager: AudioDeviceManager
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Current Output Device
            VStack(alignment: .leading, spacing: 4) {
                Text("Output:")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                Text(audioManager.currentOutputDevice?.name ?? "No device")
                    .font(.system(size: 13))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            // Current Input Device
            VStack(alignment: .leading, spacing: 4) {
                Text("Input:")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                Text(audioManager.currentInputDevice?.name ?? "No device")
                    .font(.system(size: 13))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            Button("Settings...") {
                SettingsWindowManager.shared.showWindow()
            }
            .font(.system(size: 13))

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .font(.system(size: 13))
        }
        .padding(8)
        .frame(width: 220)
    }
}
