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

    private func compositeKey(deviceID: String, type: DeviceType) -> String {
        return "\(deviceID):\(type.rawValue)"
    }

    private func normalizeDeviceName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        ).lowercased()
    }

    private func duplicateGroupKey(name: String, type: DeviceType) -> String {
        return "\(type.rawValue)|\(normalizeDeviceName(name))"
    }

    private func duplicateGroupKey(for device: AudioDevice) -> String {
        return duplicateGroupKey(
            name: device.name,
            type: device.type
        )
    }

    private func duplicateGroupKey(for metadata: DeviceMetadata) -> String {
        return duplicateGroupKey(
            name: metadata.name,
            type: metadata.type
        )
    }

    private func relatedDeviceIDs(deviceID: String, type: DeviceType) -> [String] {
        let allMetadata = getAllKnownDevices()
        guard let target = allMetadata.first(where: { $0.deviceID == deviceID && $0.type == type }) else {
            return [deviceID]
        }

        let targetKey = duplicateGroupKey(for: target)
        let related = allMetadata.compactMap { metadata -> String? in
            guard metadata.type == type,
                  duplicateGroupKey(for: metadata) == targetKey else {
                return nil
            }
            return metadata.deviceID
        }

        var allIDs = Set(related)
        allIDs.insert(deviceID)
        return Array(allIDs)
    }

    private func deduplicateDevices(_ devices: [AudioDevice], for type: DeviceType, priorities: [String]) -> [AudioDevice] {
        var groupedDevices: [String: [AudioDevice]] = [:]
        var groupOrder: [String] = []
        let priorityIndices = Dictionary(uniqueKeysWithValues: priorities.enumerated().map { ($1, $0) })

        for device in devices where device.type == type {
            let key = duplicateGroupKey(for: device)
            if groupedDevices[key] == nil {
                groupOrder.append(key)
            }
            groupedDevices[key, default: []].append(device)
        }

        return groupOrder.compactMap { key in
            guard let group = groupedDevices[key], !group.isEmpty else {
                return nil
            }

            let canonical = group.min { lhs, rhs in
                let lhsPriority = priorityIndices[lhs.id] ?? Int.max
                let rhsPriority = priorityIndices[rhs.id] ?? Int.max
                if lhsPriority != rhsPriority {
                    return lhsPriority < rhsPriority
                }

                if lhs.isConnected != rhs.isConnected {
                    return lhs.isConnected && !rhs.isConnected
                }

                return lhs.id < rhs.id
            }

            guard var merged = canonical else {
                return nil
            }

            merged.isConnected = group.contains(where: { $0.isConnected })
            merged.isHidden = group.contains(where: { isHidden(deviceID: $0.id, type: type) || $0.isHidden })
            return merged
        }
    }
    
    func isHidden(deviceID: String, type: DeviceType) -> Bool {
        let hiddenDevices = getHiddenDevices()
        let key = compositeKey(deviceID: deviceID, type: type)
        return hiddenDevices.contains(key)
    }
    
    func hideDevice(_ deviceID: String, type: DeviceType) {
        var hiddenDevices = getHiddenDevices()
        for id in relatedDeviceIDs(deviceID: deviceID, type: type) {
            let key = compositeKey(deviceID: id, type: type)
            hiddenDevices.insert(key)
        }
        userDefaults.set(Array(hiddenDevices), forKey: hiddenDevicesKey)
    }

    func unhideDevice(_ deviceID: String, type: DeviceType) {
        var hiddenDevices = getHiddenDevices()
        for id in relatedDeviceIDs(deviceID: deviceID, type: type) {
            let key = compositeKey(deviceID: id, type: type)
            hiddenDevices.remove(key)
        }
        userDefaults.set(Array(hiddenDevices), forKey: hiddenDevicesKey)
    }
    
    func getHiddenDevices() -> Set<String> {
        let array = userDefaults.stringArray(forKey: hiddenDevicesKey) ?? []
        return Set(array)
    }

    // MARK: - Device Deletion

    func deleteDevice(_ deviceID: String, for type: DeviceType) {
        let relatedIDs = relatedDeviceIDs(deviceID: deviceID, type: type)

        // Remove all related IDs from priority list
        var priorities = getPriorityOrder(for: type)
        priorities.removeAll { relatedIDs.contains($0) }
        setPriorityOrder(priorities, for: type)

        // Remove all related IDs from hidden devices (for this specific type)
        var hiddenDevices = getHiddenDevices()
        for id in relatedIDs {
            let key = compositeKey(deviceID: id, type: type)
            hiddenDevices.remove(key)
        }
        userDefaults.set(Array(hiddenDevices), forKey: hiddenDevicesKey)

        // Remove all related IDs from device history
        var history = getDeviceHistory()
        for id in relatedIDs {
            history.removeValue(forKey: id)
        }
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
        let deduplicatedDevices = deduplicateDevices(
            availableDevices,
            for: type,
            priorities: priorities
        )

        // Filter out hidden devices (checking with device type)
        let visibleDevices = deduplicatedDevices.filter {
            !$0.isHidden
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
        let allMetadata = getAllKnownDevices()

        // Create lookup dictionary for connected devices
        var connectedDict: [String: AudioDevice] = [:]
        for device in connectedDevices {
            var updatedDevice = device
            updatedDevice.isHidden = isHidden(deviceID: device.id, type: device.type)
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
                    isHidden: isHidden(deviceID: metadata.deviceID, type: metadata.type),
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

        // Add any new connected devices not in priority list
        for device in connectedDevices {
            if !seenIDs.contains(device.id) {
                var newDevice = device
                newDevice.isHidden = isHidden(deviceID: device.id, type: device.type)
                orderedDevices.append(newDevice)
                seenIDs.insert(device.id)
            }
        }

        // Add any historical disconnected devices not yet seen
        for (deviceID, device) in deviceDict {
            if !seenIDs.contains(deviceID) {
                orderedDevices.append(device)
            }
        }

        let deduplicatedOrderedDevices = deduplicateDevices(
            orderedDevices,
            for: type,
            priorities: priorities
        )
        let enabledDevices = deduplicatedOrderedDevices.filter { !$0.isHidden }
        let disabledDevices = deduplicatedOrderedDevices.filter { $0.isHidden }

        // Return enabled devices first, then disabled devices
        return enabledDevices + disabledDevices
    }

    func mergeDevicesWithPriorities(devices: [AudioDevice], for type: DeviceType) -> [AudioDevice] {
        // Legacy method - kept for backward compatibility
        // Delegates to the new unified getAllDevices method
        return getAllDevices(connectedDevices: devices, for: type)
    }
}
