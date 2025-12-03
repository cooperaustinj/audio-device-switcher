//
//  SettingsView.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import SwiftUI
import Combine

@MainActor
class SettingsViewModel: ObservableObject {
    @Published var outputDevices: [AudioDevice] = []
    @Published var inputDevices: [AudioDevice] = []
    @Published var showHiddenDevices = false
    @Published var showDeletedDevices = false

    private let audioManager: AudioDeviceManager
    private let priorityStore: DevicePriorityStore
    
    init(audioManager: AudioDeviceManager, priorityStore: DevicePriorityStore) {
        self.audioManager = audioManager
        self.priorityStore = priorityStore
        refreshDevices()
        
        // Subscribe to device changes
        NotificationCenter.default.publisher(for: .audioDevicesChanged)
            .sink { [weak self] _ in
                self?.refreshDevices()
            }
            .store(in: &cancellables)
    }
    
    private var cancellables = Set<AnyCancellable>()
    
    func refreshDevices() {
        // Get currently connected devices from CoreAudio
        let connectedOutputDevices = audioManager.getAllDevices(type: .output)
        let connectedInputDevices = audioManager.getAllDevices(type: .input)

        // Merge with historical devices to show ALL known devices
        let allOutputDevices = priorityStore.getAllDevices(
            connectedDevices: connectedOutputDevices,
            for: .output
        )
        let allInputDevices = priorityStore.getAllDevices(
            connectedDevices: connectedInputDevices,
            for: .input
        )

        // Apply filters based on user preferences
        outputDevices = allOutputDevices.filter { device in
            // Show if: (not hidden OR showHidden) AND (not deleted OR showDeleted)
            let passesHiddenFilter = !device.isHidden || showHiddenDevices
            let passesDeletedFilter = !device.isDeleted || showDeletedDevices
            return passesHiddenFilter && passesDeletedFilter
        }

        inputDevices = allInputDevices.filter { device in
            let passesHiddenFilter = !device.isHidden || showHiddenDevices
            let passesDeletedFilter = !device.isDeleted || showDeletedDevices
            return passesHiddenFilter && passesDeletedFilter
        }
    }
    
    func moveDevice(from source: IndexSet, to destination: Int, type: DeviceType) {
        if type == .output {
            outputDevices.move(fromOffsets: source, toOffset: destination)
            let deviceIDs = outputDevices.map { $0.id }
            priorityStore.setPriorityOrder(deviceIDs, for: .output)
        } else {
            inputDevices.move(fromOffsets: source, toOffset: destination)
            let deviceIDs = inputDevices.map { $0.id }
            priorityStore.setPriorityOrder(deviceIDs, for: .input)
        }
    }
    
    func hideDevice(_ device: AudioDevice) {
        priorityStore.hideDevice(device.id)
        refreshDevices()
    }
    
    func unhideDevice(_ device: AudioDevice) {
        priorityStore.unhideDevice(device.id)
        refreshDevices()
    }

    func deleteDevice(_ device: AudioDevice) {
        priorityStore.deleteDevice(device.id, for: device.type)
        refreshDevices()
    }

    func undeleteDevice(_ device: AudioDevice) {
        priorityStore.undeleteDevice(device.id)
        refreshDevices()
    }
}

struct SettingsView: View {
    @StateObject private var viewModel: SettingsViewModel

    init(audioManager: AudioDeviceManager, priorityStore: DevicePriorityStore) {
        _viewModel = StateObject(wrappedValue: SettingsViewModel(
            audioManager: audioManager,
            priorityStore: priorityStore
        ))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Audio Device Switcher")
                    .font(.system(size: 20, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)

            // Output Devices Section
            VStack(alignment: .leading, spacing: 0) {
                // Section header
                HStack {
                    Text("Output Devices")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)

                    Spacer()

                    Text("\(viewModel.outputDevices.count)")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.gray.opacity(0.15))
                        .cornerRadius(10)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)

                // Device list with modern styling
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(viewModel.outputDevices) { device in
                            DeviceRowView(
                                device: device,
                                onHide: {
                                    if device.isHidden {
                                        viewModel.unhideDevice(device)
                                    } else {
                                        viewModel.hideDevice(device)
                                    }
                                },
                                onDelete: {
                                    viewModel.deleteDevice(device)
                                },
                                onUndelete: {
                                    viewModel.undeleteDevice(device)
                                }
                            )
                        }
                        .onMove { source, destination in
                            viewModel.moveDevice(from: source, to: destination, type: .output)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .frame(height: 260)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)
                .padding(.horizontal, 24)
            }

            Divider()
                .padding(.vertical, 20)

            // Input Devices Section
            VStack(alignment: .leading, spacing: 0) {
                // Section header
                HStack {
                    Text("Input Devices")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)

                    Spacer()

                    Text("\(viewModel.inputDevices.count)")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.gray.opacity(0.15))
                        .cornerRadius(10)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)

                // Device list with modern styling
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(viewModel.inputDevices) { device in
                            DeviceRowView(
                                device: device,
                                onHide: {
                                    if device.isHidden {
                                        viewModel.unhideDevice(device)
                                    } else {
                                        viewModel.hideDevice(device)
                                    }
                                },
                                onDelete: {
                                    viewModel.deleteDevice(device)
                                },
                                onUndelete: {
                                    viewModel.undeleteDevice(device)
                                }
                            )
                        }
                        .onMove { source, destination in
                            viewModel.moveDevice(from: source, to: destination, type: .input)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .frame(height: 260)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)
                .padding(.horizontal, 24)
            }

            Spacer()

            // Footer with toggles
            VStack(spacing: 12) {
                Divider()

                HStack(spacing: 20) {
                    Toggle("Show Hidden Devices", isOn: $viewModel.showHiddenDevices)
                        .toggleStyle(.checkbox)
                        .onChange(of: viewModel.showHiddenDevices) { _ in
                            viewModel.refreshDevices()
                        }

                    Toggle("Show Deleted Devices", isOn: $viewModel.showDeletedDevices)
                        .toggleStyle(.checkbox)
                        .onChange(of: viewModel.showDeletedDevices) { _ in
                            viewModel.refreshDevices()
                        }

                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 700, height: 750)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// Extension to make IndexSet work with move
extension IndexSet {
    func toArray() -> [Int] {
        var result: [Int] = []
        for index in self {
            result.append(index)
        }
        return result
    }
}

