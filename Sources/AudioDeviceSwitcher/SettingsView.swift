//
//  SettingsView.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import Combine
import SwiftUI

@MainActor
class SettingsViewModel: ObservableObject {
    @Published var enabledOutputDevices: [AudioDevice] = []
    @Published var disabledOutputDevices: [AudioDevice] = []
    @Published var enabledInputDevices: [AudioDevice] = []
    @Published var disabledInputDevices: [AudioDevice] = []
    @Published var scrollToTop = false
    @AppStorage("showIgnoredDevices") var showIgnoredDevices: Bool = true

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

        // Separate enabled and disabled devices
        enabledOutputDevices = allOutputDevices.filter { !$0.isHidden }
        disabledOutputDevices = allOutputDevices.filter { $0.isHidden }
        enabledInputDevices = allInputDevices.filter { !$0.isHidden }
        disabledInputDevices = allInputDevices.filter { $0.isHidden }

        // Trigger scroll to top
        scrollToTop.toggle()
    }

    func allDevicesForDisplay(type: DeviceType) -> [AudioDevice] {
        let enabledDevices = type == .output ? enabledOutputDevices : enabledInputDevices
        let disabledDevices = type == .output ? disabledOutputDevices : disabledInputDevices

        if showIgnoredDevices {
            return enabledDevices + disabledDevices
        } else {
            return enabledDevices
        }
    }

    func dividerIndex(type: DeviceType) -> Int {
        return type == .output ? enabledOutputDevices.count : enabledInputDevices.count
    }

    func toggleDeviceEnabled(_ device: AudioDevice) {
        if device.isHidden {
            priorityStore.unhideDevice(device.id, type: device.type)
        } else {
            priorityStore.hideDevice(device.id, type: device.type)
        }
        refreshDevices()
        // Notify that priority changed to trigger automatic switching
        NotificationCenter.default.post(name: .devicePriorityChanged, object: device.type)
    }

    func enableDevice(_ device: AudioDevice) {
        priorityStore.unhideDevice(device.id, type: device.type)
        refreshDevices()
        // Notify that priority changed to trigger automatic switching
        NotificationCenter.default.post(name: .devicePriorityChanged, object: device.type)
    }

    func disableDevice(_ device: AudioDevice) {
        priorityStore.hideDevice(device.id, type: device.type)
        refreshDevices()
        // Notify that priority changed to trigger automatic switching
        NotificationCenter.default.post(name: .devicePriorityChanged, object: device.type)
    }

    func deleteDevice(_ device: AudioDevice) {
        priorityStore.deleteDevice(device.id, for: device.type)
        refreshDevices()
    }

    func updatePriorities(for type: DeviceType) {
        // Combine enabled + disabled to maintain full priority order
        let allDevices =
            type == .output
            ? enabledOutputDevices + disabledOutputDevices
            : enabledInputDevices + disabledInputDevices

        let deviceIDs = allDevices.map { $0.id }
        priorityStore.setPriorityOrder(deviceIDs, for: type)

        // Notify that priority changed to trigger automatic switching
        NotificationCenter.default.post(name: .devicePriorityChanged, object: type)
    }

    func moveDevices(from source: IndexSet, to destination: Int, type: DeviceType) {
        if type == .output {
            // Move within enabled devices
            if source.allSatisfy({ $0 < enabledOutputDevices.count })
                && destination <= enabledOutputDevices.count
            {
                enabledOutputDevices.move(fromOffsets: source, toOffset: destination)
            }
        } else {
            // Move within enabled devices
            if source.allSatisfy({ $0 < enabledInputDevices.count })
                && destination <= enabledInputDevices.count
            {
                enabledInputDevices.move(fromOffsets: source, toOffset: destination)
            }
        }
        updatePriorities(for: type)
    }
}

struct SettingsView: View {
    @StateObject private var viewModel: SettingsViewModel

    init(audioManager: AudioDeviceManager, priorityStore: DevicePriorityStore) {
        _viewModel = StateObject(
            wrappedValue: SettingsViewModel(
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
            .padding(.top, 20)
            .padding(.bottom, 16)

            // Output Devices Section
            deviceSection(
                title: "Output Devices",
                enabledDevices: viewModel.enabledOutputDevices,
                disabledDevices: viewModel.disabledOutputDevices,
                type: .output
            )

            Divider()
                .padding(.vertical, 16)

            // Input Devices Section
            deviceSection(
                title: "Input Devices",
                enabledDevices: viewModel.enabledInputDevices,
                disabledDevices: viewModel.disabledInputDevices,
                type: .input
            )

            Spacer()

            // Footer with toggle and refresh button
            VStack(spacing: 0) {
                Divider()

                HStack {
                    Toggle("Show ignored devices", isOn: $viewModel.showIgnoredDevices)
                        .font(.system(size: 13))
                        .toggleStyle(.checkbox)

                    Spacer()

                    Button(action: {
                        viewModel.refreshDevices()
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12))
                            Text("Refresh Devices")
                                .font(.system(size: 13))
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 650, height: 650)
        .background(Color(NSColor.windowBackgroundColor))
    }

    @ViewBuilder
    private func deviceSection(
        title: String,
        enabledDevices: [AudioDevice],
        disabledDevices: [AudioDevice],
        type: DeviceType
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: type == .output ? "speaker.wave.2.fill" : "mic.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)

                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                }

                Spacer()

                Text("\(enabledDevices.count)/\(enabledDevices.count + disabledDevices.count)")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.gray.opacity(0.15))
                    .cornerRadius(10)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)

            // Device list with divider
            List {
                // Enabled devices section (draggable)
                ForEach(enabledDevices, id: \.id) { device in
                    DeviceRowView(
                        device: device,
                        onHide: {
                            viewModel.toggleDeviceEnabled(device)
                        },
                        onDelete: {
                            viewModel.deleteDevice(device)
                        }
                    )
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets())
                }
                .onMove { source, destination in
                    viewModel.moveDevices(from: source, to: destination, type: type)
                }

                // Divider before ignored devices
                if !disabledDevices.isEmpty && viewModel.showIgnoredDevices {
                    HStack {
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(height: 1)
                        Text("IGNORED")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 12)
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(height: 1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets())
                }

                // Disabled devices section (not draggable)
                if viewModel.showIgnoredDevices {
                    ForEach(disabledDevices, id: \.id) { device in
                        DeviceRowView(
                            device: device,
                            onHide: {
                                viewModel.toggleDeviceEnabled(device)
                            },
                            onDelete: {
                                viewModel.deleteDevice(device)
                            }
                        )
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets())
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.never)
            .safeAreaInset(edge: .top) { Color.clear.frame(height: 2) }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 4) }
            .frame(height: 200)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(10)
            .padding(.horizontal, 24)
        }
    }
}
