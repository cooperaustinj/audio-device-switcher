//
//  AudioDeviceManager.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import Foundation
import CoreAudio
import Combine

@MainActor
class AudioDeviceManager: ObservableObject {
    @Published var currentOutputDevice: AudioDevice?
    @Published var currentInputDevice: AudioDevice?
    @Published var devicesChanged = false
    
    private var deviceChangeSubject = PassthroughSubject<Void, Never>()
    var deviceChangePublisher: AnyPublisher<Void, Never> {
        deviceChangeSubject.eraseToAnyPublisher()
    }
    
    private var propertyListeners: [AudioObjectPropertyListenerProc] = []
    
    init() {
        updateCurrentDevices()
    }
    
    // MARK: - Device Enumeration
    
    func getAllDevices(type: DeviceType) -> [AudioDevice] {
        let deviceIDs = getDeviceIDs()
        var devices: [AudioDevice] = []
        
        for deviceID in deviceIDs {
            if let device = getDeviceInfo(deviceID: deviceID, type: type) {
                devices.append(device)
            }
        }
        
        return devices
    }
    
    private func getDeviceIDs() -> [AudioDeviceID] {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var dataSize: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &dataSize
        )
        
        guard status == noErr else {
            return []
        }
        
        let deviceCount = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: deviceCount)
        
        status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &deviceIDs
        )
        
        guard status == noErr else {
            return []
        }
        
        return deviceIDs
    }
    
    private func getDeviceInfo(deviceID: AudioDeviceID, type: DeviceType) -> AudioDevice? {
        guard let uid = getDeviceUID(deviceID: deviceID),
              let name = getDeviceName(deviceID: deviceID) else {
            return nil
        }
        
        let hasInput = hasInputChannels(deviceID: deviceID)
        let hasOutput = hasOutputChannels(deviceID: deviceID)
        
        // Filter by type
        if type == .input && !hasInput {
            return nil
        }
        if type == .output && !hasOutput {
            return nil
        }
        
        let transportType = getTransportType(deviceID: deviceID)
        let isConnected = isDeviceConnected(deviceID: deviceID)
        
        return AudioDevice(
            id: uid,
            name: name,
            type: type,
            isConnected: isConnected,
            transportType: transportType
        )
    }
    
    private func getDeviceUID(deviceID: AudioDeviceID) -> String? {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var uid: Unmanaged<CFString>?
        var dataSize: UInt32 = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        
        let status = AudioObjectGetPropertyData(
            deviceID,
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &uid
        )
        
        guard status == noErr, let uid = uid?.takeRetainedValue() else {
            return nil
        }
        
        return uid as String
    }
    
    private func getDeviceName(deviceID: AudioDeviceID) -> String? {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceNameCFString,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var name: Unmanaged<CFString>?
        var dataSize: UInt32 = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        
        let status = AudioObjectGetPropertyData(
            deviceID,
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &name
        )
        
        guard status == noErr, let name = name?.takeRetainedValue() else {
            return nil
        }
        
        return name as String
    }
    
    private func hasInputChannels(deviceID: AudioDeviceID) -> Bool {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var dataSize: UInt32 = 0
        let status = AudioObjectGetPropertyDataSize(
            deviceID,
            &propertyAddress,
            0,
            nil,
            &dataSize
        )
        
        return status == noErr && dataSize > 0
    }
    
    private func hasOutputChannels(deviceID: AudioDeviceID) -> Bool {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var dataSize: UInt32 = 0
        let status = AudioObjectGetPropertyDataSize(
            deviceID,
            &propertyAddress,
            0,
            nil,
            &dataSize
        )
        
        return status == noErr && dataSize > 0
    }
    
    private func getTransportType(deviceID: AudioDeviceID) -> TransportType {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var transportType: UInt32 = 0
        var dataSize: UInt32 = UInt32(MemoryLayout<UInt32>.size)
        
        let status = AudioObjectGetPropertyData(
            deviceID,
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &transportType
        )
        
        guard status == noErr else {
            return .unknown
        }
        
        switch transportType {
        case kAudioDeviceTransportTypeBluetooth:
            return .bluetooth
        case kAudioDeviceTransportTypeUSB:
            return .usb
        case kAudioDeviceTransportTypeBuiltIn:
            return .builtIn
        case kAudioDeviceTransportTypeAirPlay:
            return .airPlay
        case kAudioDeviceTransportTypeVirtual:
            return .virtual
        default:
            return .unknown
        }
    }
    
    private func isDeviceConnected(deviceID: AudioDeviceID) -> Bool {
        // Check if device is actually available
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsAlive,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var isAlive: UInt32 = 0
        var dataSize: UInt32 = UInt32(MemoryLayout<UInt32>.size)
        
        let status = AudioObjectGetPropertyData(
            deviceID,
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &isAlive
        )
        
        return status == noErr && isAlive != 0
    }
    
    // MARK: - Device Switching
    
    func setOutputDevice(deviceID: String) -> Bool {
        guard let audioDeviceID = getAudioDeviceID(uid: deviceID) else {
            return false
        }

        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var deviceID = audioDeviceID
        let dataSize: UInt32 = UInt32(MemoryLayout<AudioDeviceID>.size)

        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            dataSize,
            &deviceID
        )

        if status == noErr {
            updateCurrentDevices()
            return true
        } else {
            print("❌ Failed to set output device. Error code: \(status)")
            print("   Common causes: Permission denied, sandboxed app, invalid device")
            return false
        }
    }
    
    func setInputDevice(deviceID: String) -> Bool {
        guard let audioDeviceID = getAudioDeviceID(uid: deviceID) else {
            return false
        }

        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var deviceID = audioDeviceID
        let dataSize: UInt32 = UInt32(MemoryLayout<AudioDeviceID>.size)

        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            dataSize,
            &deviceID
        )

        if status == noErr {
            updateCurrentDevices()
            return true
        } else {
            print("❌ Failed to set input device. Error code: \(status)")
            print("   Common causes: Permission denied, sandboxed app, invalid device")
            return false
        }
    }
    
    private func getAudioDeviceID(uid: String) -> AudioDeviceID? {
        let deviceIDs = getDeviceIDs()
        
        for deviceID in deviceIDs {
            if let deviceUID = getDeviceUID(deviceID: deviceID), deviceUID == uid {
                return deviceID
            }
        }
        
        return nil
    }
    
    // MARK: - Current Device Queries
    
    func getCurrentOutputDevice() -> AudioDevice? {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var deviceID: AudioDeviceID = 0
        var dataSize: UInt32 = UInt32(MemoryLayout<AudioDeviceID>.size)
        
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &deviceID
        )
        
        guard status == noErr else {
            return nil
        }
        
        return getDeviceInfo(deviceID: deviceID, type: .output)
    }
    
    func getCurrentInputDevice() -> AudioDevice? {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var deviceID: AudioDeviceID = 0
        var dataSize: UInt32 = UInt32(MemoryLayout<AudioDeviceID>.size)
        
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &deviceID
        )
        
        guard status == noErr else {
            return nil
        }
        
        return getDeviceInfo(deviceID: deviceID, type: .input)
    }
    
    func updateCurrentDevices() {
        currentOutputDevice = getCurrentOutputDevice()
        currentInputDevice = getCurrentInputDevice()
    }
    
    // MARK: - Device Monitoring
    
    func startMonitoring() {
        let systemObject = AudioObjectID(kAudioObjectSystemObject)
        
        // Monitor device list changes
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let listener: AudioObjectPropertyListenerProc = { (_, _, _, _) in
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .audioDevicesChanged, object: nil)
            }
            return noErr
        }

        let status = AudioObjectAddPropertyListener(
            systemObject,
            &propertyAddress,
            listener,
            nil
        )

        if status != noErr {
            print("⚠️  Failed to add device list listener. Error: \(status)")
        }

        propertyListeners.append(listener)
        
        // Monitor default output device changes
        propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let outputListener: AudioObjectPropertyListenerProc = { (_, _, _, _) in
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .defaultOutputDeviceChanged, object: nil)
            }
            return noErr
        }

        let outputStatus = AudioObjectAddPropertyListener(
            systemObject,
            &propertyAddress,
            outputListener,
            nil
        )

        if outputStatus != noErr {
            print("⚠️  Failed to add output device listener. Error: \(outputStatus)")
        }

        propertyListeners.append(outputListener)
        
        // Monitor default input device changes
        propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let inputListener: AudioObjectPropertyListenerProc = { (_, _, _, _) in
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .defaultInputDeviceChanged, object: nil)
            }
            return noErr
        }

        let inputStatus = AudioObjectAddPropertyListener(
            systemObject,
            &propertyAddress,
            inputListener,
            nil
        )

        if inputStatus != noErr {
            print("⚠️  Failed to add input device listener. Error: \(inputStatus)")
        }

        propertyListeners.append(inputListener)
        
        // Subscribe to notifications
        NotificationCenter.default.addObserver(
            forName: .audioDevicesChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateCurrentDevices()
                self?.deviceChangeSubject.send()
            }
        }
        
        NotificationCenter.default.addObserver(
            forName: .defaultOutputDeviceChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateCurrentDevices()
                self?.deviceChangeSubject.send()
            }
        }
        
        NotificationCenter.default.addObserver(
            forName: .defaultInputDeviceChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateCurrentDevices()
                self?.deviceChangeSubject.send()
            }
        }
    }
    
    func stopMonitoring() {
        // Note: AudioObjectRemovePropertyListener would be called here
        // but we're keeping listeners for simplicity
        NotificationCenter.default.removeObserver(self)
    }
}

extension Notification.Name {
    static let audioDevicesChanged = Notification.Name("audioDevicesChanged")
    static let defaultOutputDeviceChanged = Notification.Name("defaultOutputDeviceChanged")
    static let defaultInputDeviceChanged = Notification.Name("defaultInputDeviceChanged")
    static let devicePriorityChanged = Notification.Name("devicePriorityChanged")
}

