//
//  DeviceSwitchController.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import Foundation
import Combine

@MainActor
class DeviceSwitchController: ObservableObject {
    private let audioManager: AudioDeviceManager
    private let priorityStore: DevicePriorityStore
    private var cancellables = Set<AnyCancellable>()
    
    private var outputSwitchWorkItem: DispatchWorkItem?
    private var inputSwitchWorkItem: DispatchWorkItem?
    
    private let debounceDelay: TimeInterval = 0.5
    
    init(audioManager: AudioDeviceManager, priorityStore: DevicePriorityStore) {
        self.audioManager = audioManager
        self.priorityStore = priorityStore
    }
    
    func startMonitoring() {
        // Subscribe to device change notifications
        audioManager.deviceChangePublisher
            .sink { [weak self] _ in
                self?.handleDeviceChange()
            }
            .store(in: &cancellables)
        
        // Also listen to notification center for immediate updates
        NotificationCenter.default.publisher(for: .audioDevicesChanged)
            .sink { [weak self] _ in
                self?.handleDeviceChange()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: .defaultOutputDeviceChanged)
            .sink { [weak self] _ in
                self?.handleOutputDeviceChange()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: .defaultInputDeviceChanged)
            .sink { [weak self] _ in
                self?.handleInputDeviceChange()
            }
            .store(in: &cancellables)
        
        // Initial switch check
        handleDeviceChange()
    }
    
    func stopMonitoring() {
        cancellables.removeAll()
        outputSwitchWorkItem?.cancel()
        inputSwitchWorkItem?.cancel()
    }
    
    // MARK: - Device Change Handling
    
    private func handleDeviceChange() {
        // Debounce rapid changes
        outputSwitchWorkItem?.cancel()
        inputSwitchWorkItem?.cancel()
        
        let outputWorkItem = DispatchWorkItem { [weak self] in
            self?.switchToHighestPriorityDevice(type: .output)
        }
        
        let inputWorkItem = DispatchWorkItem { [weak self] in
            self?.switchToHighestPriorityDevice(type: .input)
        }
        
        outputSwitchWorkItem = outputWorkItem
        inputSwitchWorkItem = inputWorkItem
        
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceDelay, execute: outputWorkItem)
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceDelay, execute: inputWorkItem)
    }
    
    private func handleOutputDeviceChange() {
        // Check if current device matches priority
        enforcePriority(for: .output)
    }
    
    private func handleInputDeviceChange() {
        // Check if current device matches priority
        enforcePriority(for: .input)
    }
    
    // MARK: - Automatic Switching
    
    func switchToHighestPriorityDevice(type: DeviceType) {
        let allDevices = audioManager.getAllDevices(type: type)

        // Update device history and handle reconnected deleted devices
        for device in allDevices {
            priorityStore.handleReconnectedDevice(device)
        }

        // Get highest priority available device
        guard let targetDevice = priorityStore.getHighestPriorityDevice(
            availableDevices: allDevices,
            for: type
        ) else {
            // No available device found
            return
        }

        // Check current device
        let currentDevice = type == .output
            ? audioManager.currentOutputDevice
            : audioManager.currentInputDevice

        // Only switch if different
        if currentDevice?.id != targetDevice.id {
            let success = type == .output
                ? audioManager.setOutputDevice(deviceID: targetDevice.id)
                : audioManager.setInputDevice(deviceID: targetDevice.id)

            if !success {
                print("Failed to switch \(type) device to \(targetDevice.name)")
            }
        }
    }
    
    // MARK: - Priority Enforcement
    
    private func enforcePriority(for type: DeviceType) {
        // Debounce to avoid rapid switching
        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            
            let allDevices = self.audioManager.getAllDevices(type: type)
            let currentDevice = type == .output
                ? self.audioManager.currentOutputDevice
                : self.audioManager.currentInputDevice
            
            // If current device is hidden, deleted, or not highest priority, switch
            if let current = currentDevice {
                let hiddenDevices = self.priorityStore.getHiddenDevices()
                let deletedDevices = self.priorityStore.getDeletedDevices()

                if hiddenDevices.contains(current.id) || deletedDevices.contains(current.id) {
                    // Current device is hidden or deleted, switch away
                    self.switchToHighestPriorityDevice(type: type)
                    return
                }

                // Check if there's a higher priority device available
                if let higherPriorityDevice = self.priorityStore.getHighestPriorityDevice(
                    availableDevices: allDevices,
                    for: type
                ), higherPriorityDevice.id != current.id {
                    // Switch to higher priority device
                    self.switchToHighestPriorityDevice(type: type)
                }
            } else {
                // No current device, try to switch
                self.switchToHighestPriorityDevice(type: type)
            }
        }
        
        if type == .output {
            outputSwitchWorkItem?.cancel()
            outputSwitchWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + debounceDelay, execute: workItem)
        } else {
            inputSwitchWorkItem?.cancel()
            inputSwitchWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + debounceDelay, execute: workItem)
        }
    }
    
    // MARK: - Manual Control
    
    func manuallySwitchDevice(_ device: AudioDevice) {
        // Cancel any pending automatic switches
        if device.type == .output {
            outputSwitchWorkItem?.cancel()
        } else {
            inputSwitchWorkItem?.cancel()
        }
        
        // Perform the switch
        let success = device.type == .output
            ? audioManager.setOutputDevice(deviceID: device.id)
            : audioManager.setInputDevice(deviceID: device.id)
        
        if success {
            // Update priority to make this device highest priority
            priorityStore.addDeviceToPriority(device.id, for: device.type, at: 0)
        }
    }
}

