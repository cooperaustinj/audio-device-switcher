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
    private let deletedDevicesKey = "deletedDeviceIDs"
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

    // MARK: - Deleted Device Management

    func isDeleted(deviceID: String) -> Bool {
        let deletedDevices = getDeletedDevices()
        return deletedDevices.contains(deviceID)
    }

    func deleteDevice(_ deviceID: String, for type: DeviceType) {
        var deletedDevices = getDeletedDevices()
        deletedDevices.insert(deviceID)
        userDefaults.set(Array(deletedDevices), forKey: deletedDevicesKey)

        // Also hide the device
        hideDevice(deviceID)

        // Remove from priority list and add at bottom
        removeDeviceFromPriority(deviceID, for: type)
        var priorities = getPriorityOrder(for: type)
        priorities.append(deviceID)
        setPriorityOrder(priorities, for: type)

        // Update metadata to mark as deleted
        if var metadata = getDeviceMetadata(deviceID: deviceID) {
            metadata.isDeleted = true
            if let encoded = try? JSONEncoder().encode(metadata) {
                var history = getDeviceHistory()
                history[deviceID] = encoded
                userDefaults.set(history, forKey: deviceHistoryKey)
            }
        }
    }

    func undeleteDevice(_ deviceID: String) {
        var deletedDevices = getDeletedDevices()
        deletedDevices.remove(deviceID)
        userDefaults.set(Array(deletedDevices), forKey: deletedDevicesKey)

        // Update metadata
        if var metadata = getDeviceMetadata(deviceID: deviceID) {
            metadata.isDeleted = false
            if let encoded = try? JSONEncoder().encode(metadata) {
                var history = getDeviceHistory()
                history[deviceID] = encoded
                userDefaults.set(history, forKey: deviceHistoryKey)
            }
        }
    }

    func getDeletedDevices() -> Set<String> {
        let array = userDefaults.stringArray(forKey: deletedDevicesKey) ?? []
        return Set(array)
    }

    func handleReconnectedDevice(_ device: AudioDevice) {
        let wasDeleted = isDeleted(deviceID: device.id)

        if wasDeleted {
            // Device was previously deleted - auto-hide and place at bottom
            hideDevice(device.id)

            // Ensure it's at the bottom of priority list
            removeDeviceFromPriority(device.id, for: device.type)
            var priorities = getPriorityOrder(for: device.type)
            priorities.append(device.id)
            setPriorityOrder(priorities, for: device.type)
        }

        // Always update history regardless of deletion status
        updateDeviceHistory(device)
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
        let deletedDevices = getDeletedDevices()

        // Filter out hidden AND deleted devices
        let visibleDevices = availableDevices.filter {
            !hiddenDevices.contains($0.id) && !deletedDevices.contains($0.id)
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
        let deletedDevices = getDeletedDevices()
        let allMetadata = getAllKnownDevices()

        // Create lookup dictionary for connected devices
        var connectedDict: [String: AudioDevice] = [:]
        for device in connectedDevices {
            var updatedDevice = device
            updatedDevice.isHidden = hiddenDevices.contains(device.id)
            updatedDevice.isDeleted = deletedDevices.contains(device.id)
            connectedDict[device.id] = updatedDevice

            // Handle reconnected deleted devices
            if deletedDevices.contains(device.id) {
                handleReconnectedDevice(updatedDevice)
            }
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
                    isDeleted: deletedDevices.contains(metadata.deviceID) || metadata.isDeleted,
                    transportType: metadata.transportType
                )
                deviceDict[metadata.deviceID] = disconnectedDevice
            }
        }

        // Build ordered list based on priorities
        var orderedDevices: [AudioDevice] = []
        var seenIDs = Set<String>()

        // Add devices in priority order
        for deviceID in priorities {
            if let device = deviceDict[deviceID] {
                orderedDevices.append(device)
                seenIDs.insert(deviceID)
            }
        }

        // Add any new devices not in priority list (new connected devices)
        for device in connectedDevices {
            if !seenIDs.contains(device.id) {
                var newDevice = device
                newDevice.isHidden = hiddenDevices.contains(device.id)
                newDevice.isDeleted = deletedDevices.contains(device.id)
                orderedDevices.append(newDevice)
            }
        }

        return orderedDevices
    }

    func mergeDevicesWithPriorities(devices: [AudioDevice], for type: DeviceType) -> [AudioDevice] {
        // Legacy method - kept for backward compatibility
        // Delegates to the new unified getAllDevices method
        return getAllDevices(connectedDevices: devices, for: type)
    }
}

