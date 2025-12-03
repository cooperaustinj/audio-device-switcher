//
//  AudioDevice.swift
//  Audio Device Switcher
//
//  Created by Austin Cooper on 12/2/25.
//

import Foundation

enum DeviceType: String, Codable {
    case input
    case output
}

enum TransportType: String, Codable {
    case bluetooth
    case usb
    case builtIn
    case airPlay
    case virtual
    case unknown
}

struct AudioDevice: Identifiable, Equatable, Codable {
    let id: String              // CoreAudio UID
    let name: String            // Display name
    let type: DeviceType        // .input or .output
    var isConnected: Bool       // Current connection status
    var isHidden: Bool          // User-hidden flag
    var isDeleted: Bool         // User-deleted flag
    let transportType: TransportType

    init(id: String, name: String, type: DeviceType, isConnected: Bool = true, isHidden: Bool = false, isDeleted: Bool = false, transportType: TransportType = .unknown) {
        self.id = id
        self.name = name
        self.type = type
        self.isConnected = isConnected
        self.isHidden = isHidden
        self.isDeleted = isDeleted
        self.transportType = transportType
    }
}

struct DeviceMetadata: Codable {
    let deviceID: String
    let name: String
    let type: DeviceType
    let transportType: TransportType
    let lastSeen: Date
    var isDeleted: Bool

    init(device: AudioDevice) {
        self.deviceID = device.id
        self.name = device.name
        self.type = device.type
        self.transportType = device.transportType
        self.lastSeen = Date()
        self.isDeleted = device.isDeleted
    }
}

