//
//  DevicePriorityStore.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import Foundation

class DevicePriorityStore {
    static let shared = DevicePriorityStore()
    
    private let userDefaults: UserDefaults
    private let outputPrioritiesKey = "outputDevicePriorities"
    private let inputPrioritiesKey = "inputDevicePriorities"
    private let hiddenDevicesKey = "hiddenDeviceIDs"
    private let deviceHistoryKey = "deviceHistory"
    
    private init() {
        self.userDefaults = UserDefaults.standard
    }
    
    // MARK: - Priority Management
    
    func getPriorityOrder(for type: DeviceType) -> [String] {
        let key = type == .output ? outputPrioritiesKey : inputPrioritiesKey
        return userDefaults.stringArray(forKey: key) ?? []
    }
    
    func setPriorityOrder(_ order: [String], for type: DeviceType) {
        let key = type == .output ? outputPrioritiesKey : inputPrioritiesKey
        userDefaults.set(order, forKey: key)
    }
    
    func addDeviceToPriority(_ deviceID: String, for type: DeviceType, at index: Int? = nil) {
        var priorities = getPriorityOrder(for: type)
        
        // Remove if already exists
        priorities.removeAll { $0 == deviceID }
        
        // Insert at specified index or append
        if let index = index, index >= 0 && index <= priorities.count {
            priorities.insert(deviceID, at: index)
        } else {
            priorities.append(deviceID)
        }
        
        setPriorityOrder(priorities, for: type)
    }
    
    func removeDeviceFromPriority(_ deviceID: String, for type: DeviceType) {
        var priorities = getPriorityOrder(for: type)
        priorities.removeAll { $0 == deviceID }
        setPriorityOrder(priorities, for: type)
    }
    
    func moveDevice(from sourceIndex: Int, to destinationIndex: Int, for type: DeviceType) {
        var priorities = getPriorityOrder(for: type)
        
        guard sourceIndex >= 0 && sourceIndex < priorities.count,
              destinationIndex >= 0 && destinationIndex < priorities.count else {
            return
        }
        
        let deviceID = priorities.remove(at: sourceIndex)
        priorities.insert(deviceID, at: destinationIndex)
        
        setPriorityOrder(priorities, for: type)
    }
    
    // MARK: - Hidden Device Management
    
    func isHidden(deviceID: String) -> Bool {
        let hiddenDevices = getHiddenDevices()
        return hiddenDevices.contains(deviceID)
    }
    
    func hideDevice(_ deviceID: String) {
        var hiddenDevices = getHiddenDevices()
        hiddenDevices.insert(deviceID)
        userDefaults.set(Array(hiddenDevices), forKey: hiddenDevicesKey)
    }
    
    func unhideDevice(_ deviceID: String) {
        var hiddenDevices = getHiddenDevices()
        hiddenDevices.remove(deviceID)
        userDefaults.set(Array(hiddenDevices), forKey: hiddenDevicesKey)
    }
    
    func getHiddenDevices() -> Set<String> {
        let array = userDefaults.stringArray(forKey: hiddenDevicesKey) ?? []
        return Set(array)
    }

    // MARK: - Device Deletion

    func deleteDevice(_ deviceID: String, for type: DeviceType) {
        // Remove from priority list
        removeDeviceFromPriority(deviceID, for: type)

        // Remove from hidden devices
        var hiddenDevices = getHiddenDevices()
        hiddenDevices.remove(deviceID)
        userDefaults.set(Array(hiddenDevices), forKey: hiddenDevicesKey)

        // Remove from device history
        var history = getDeviceHistory()
        history.removeValue(forKey: deviceID)
        userDefaults.set(history, forKey: deviceHistoryKey)
    }

    // MARK: - Device History
    
    func updateDeviceHistory(_ device: AudioDevice) {
        var history = getDeviceHistory()
        let metadata = DeviceMetadata(device: device)
        
        // Encode metadata
        if let encoded = try? JSONEncoder().encode(metadata) {
            history[device.id] = encoded
            userDefaults.set(history, forKey: deviceHistoryKey)
        }
    }
    
    func getDeviceHistory() -> [String: Data] {
        return userDefaults.dictionary(forKey: deviceHistoryKey) as? [String: Data] ?? [:]
    }
    
    func getDeviceMetadata(deviceID: String) -> DeviceMetadata? {
        let history = getDeviceHistory()
        guard let data = history[deviceID],
              let metadata = try? JSONDecoder().decode(DeviceMetadata.self, from: data) else {
            return nil
        }
        return metadata
    }
    
    func getAllKnownDevices() -> [DeviceMetadata] {
        let history = getDeviceHistory()
        return history.compactMap { (_, data) in
            try? JSONDecoder().decode(DeviceMetadata.self, from: data)
        }
    }
    
    // MARK: - Device Priority Helpers
    
    func getHighestPriorityDevice(availableDevices: [AudioDevice], for type: DeviceType) -> AudioDevice? {
        let priorities = getPriorityOrder(for: type)
        let hiddenDevices = getHiddenDevices()

        // Filter out hidden devices
        let visibleDevices = availableDevices.filter {
            !hiddenDevices.contains($0.id)
        }

        // Find first device in priority order that is available and connected
        for deviceID in priorities {
            if let device = visibleDevices.first(where: { $0.id == deviceID && $0.isConnected }) {
                return device
            }
        }

        // If no priority device found, return first available connected device
        return visibleDevices.first(where: { $0.isConnected })
    }
    
    // MARK: - Unified Device List

    func getAllDevices(connectedDevices: [AudioDevice], for type: DeviceType) -> [AudioDevice] {
        let priorities = getPriorityOrder(for: type)
        let hiddenDevices = getHiddenDevices()
        let allMetadata = getAllKnownDevices()

        // Create lookup dictionary for connected devices
        var connectedDict: [String: AudioDevice] = [:]
        for device in connectedDevices {
            var updatedDevice = device
            updatedDevice.isHidden = hiddenDevices.contains(device.id)
            connectedDict[device.id] = updatedDevice

            // Update device history
            updateDeviceHistory(updatedDevice)
        }

        // Build complete device list from metadata
        var deviceDict: [String: AudioDevice] = [:]
        for metadata in allMetadata where metadata.type == type {
            if let connectedDevice = connectedDict[metadata.deviceID] {
                // Device is currently connected
                deviceDict[metadata.deviceID] = connectedDevice
            } else {
                // Device is disconnected - create from metadata
                let disconnectedDevice = AudioDevice(
                    id: metadata.deviceID,
                    name: metadata.name,
                    type: metadata.type,
                    isConnected: false,
                    isHidden: hiddenDevices.contains(metadata.deviceID),
                    transportType: metadata.transportType
                )
                deviceDict[metadata.deviceID] = disconnectedDevice
            }
        }

        // Build ordered list based on priorities
        // IMPORTANT: Enabled devices come first, then disabled devices
        var enabledDevices: [AudioDevice] = []
        var disabledDevices: [AudioDevice] = []
        var seenIDs = Set<String>()

        // Add devices in priority order, separating enabled and disabled
        for deviceID in priorities {
            if let device = deviceDict[deviceID] {
                if device.isHidden {
                    disabledDevices.append(device)
                } else {
                    enabledDevices.append(device)
                }
                seenIDs.insert(deviceID)
            }
        }

        // Add any new connected devices not in priority list
        for device in connectedDevices {
            if !seenIDs.contains(device.id) {
                var newDevice = device
                newDevice.isHidden = hiddenDevices.contains(device.id)
                if newDevice.isHidden {
                    disabledDevices.append(newDevice)
                } else {
                    enabledDevices.append(newDevice)
                }
                seenIDs.insert(device.id)
            }
        }

        // Add any historical disconnected devices not yet seen
        for (deviceID, device) in deviceDict {
            if !seenIDs.contains(deviceID) {
                if device.isHidden {
                    disabledDevices.append(device)
                } else {
                    enabledDevices.append(device)
                }
            }
        }

        // Return enabled devices first, then disabled devices
        return enabledDevices + disabledDevices
    }

    func mergeDevicesWithPriorities(devices: [AudioDevice], for type: DeviceType) -> [AudioDevice] {
        // Legacy method - kept for backward compatibility
        // Delegates to the new unified getAllDevices method
        return getAllDevices(connectedDevices: devices, for: type)
    }
}

