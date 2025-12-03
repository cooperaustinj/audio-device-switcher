//
//  DeviceRowView.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import SwiftUI

struct DeviceRowView: View {
    let device: AudioDevice
    let onHide: (() -> Void)?
    let onDelete: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 14) {
            // Connection status indicator with subtle animation
            ZStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)

                if device.isConnected {
                    Circle()
                        .stroke(statusColor.opacity(0.4), lineWidth: 2)
                        .frame(width: 16, height: 16)
                        .scaleEffect(isHovering ? 1.2 : 1.0)
                        .animation(.easeInOut(duration: 0.3), value: isHovering)
                }
            }
            .frame(width: 20, height: 20)

            // Device name with transport type icon
            HStack(spacing: 8) {
                Image(systemName: transportIcon)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)

                Text(device.name)
                    .font(.system(size: 13))
                    .foregroundColor(textColor)
                    .strikethrough(device.isHidden)
            }

            Spacer()

            // Status badges
            HStack(spacing: 6) {
                if device.isHidden {
                    Text("Ignored")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.2))
                        .foregroundColor(.orange)
                        .cornerRadius(4)
                }

                if !device.isConnected {
                    Text("Disconnected")
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.gray.opacity(0.15))
                        .foregroundColor(.secondary)
                        .cornerRadius(4)
                }
            }

            // Action buttons (shown on hover)
            if isHovering {
                HStack(spacing: 8) {
                    // Hide/Unhide button (only if onHide is provided)
                    if let onHide = onHide {
                        Button(action: onHide) {
                            Image(systemName: device.isHidden ? "eye" : "eye.slash")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(device.isHidden ? "Enable device" : "Disable device")
                    }

                    // Delete button
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 14))
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Remove device from list")
                }
                .transition(.opacity)
            }

            // Drag handle (always shown on right side for enabled devices)
            if !device.isHidden {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary.opacity(0.5))
                    .frame(width: 16)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovering ? Color.gray.opacity(0.05) : Color.clear)
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isHovering ? Color.gray.opacity(0.2) : Color.clear, lineWidth: 1)
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
        )
        .opacity(opacityValue)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.2)) {
                isHovering = hovering
            }
        }
    }

    // MARK: - Computed Properties

    private var statusColor: Color {
        if !device.isConnected {
            return .gray
        } else if device.isHidden {
            return .orange
        } else {
            return .green
        }
    }

    private var textColor: Color {
        if !device.isConnected {
            return .secondary
        } else if device.isHidden {
            return .secondary
        } else {
            return .primary
        }
    }

    private var opacityValue: Double {
        if device.isHidden {
            return 0.5
        } else {
            return 1.0
        }
    }

    private var transportIcon: String {
        switch device.transportType {
        case .bluetooth:
            return "antenna.radiowaves.left.and.right"
        case .usb:
            return "cable.connector"
        case .builtIn:
            return "laptopcomputer"
        case .airPlay:
            return "airplayaudio"
        case .virtual:
            return "waveform"
        case .unknown:
            return "speaker.wave.2"
        }
    }
}
