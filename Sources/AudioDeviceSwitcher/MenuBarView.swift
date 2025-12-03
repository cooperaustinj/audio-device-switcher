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

    private static let menuTextColor = Color(#colorLiteral(red: 1, green: 1, blue: 1, alpha: 0.8))

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Current Output Device
            HStack(spacing: 8) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Self.menuTextColor)

                Text(audioManager.currentOutputDevice?.name ?? "No device")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(Self.menuTextColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)

            // Current Input Device
            HStack(spacing: 8) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Self.menuTextColor)

                Text(audioManager.currentInputDevice?.name ?? "No device")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(Self.menuTextColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, 16)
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
        .padding(.vertical, 8)
        .frame(width: 280)
    }
}
