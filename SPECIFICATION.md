# Audio Device Switcher - Application Specification

## Overview

A macOS menu bar application that automatically manages audio device priorities and switches to the highest priority available device for both input and output.

## Core Functionality

### Automatic Device Switching

-   Monitor audio device connections in real-time
-   Automatically switch to the highest priority available device
-   Enforce priority rules even when manually changed by other applications
-   Separate priority management for input and output devices
-   Maintain active switching while running in background

### Device Priority Management

-   User-defined priority order for all audio devices
-   Drag-and-drop interface with visual handles for reordering
-   Persistent storage of device priorities using UserDefaults
-   Independent priority lists for input vs output devices

### Device Detection

-   Detect all audio devices including:
    -   Built-in audio (speakers, microphone)
    -   USB audio devices
    -   Bluetooth devices (even when disconnected)
    -   AirPlay devices
    -   Virtual audio devices
-   Maintain history of all previously connected devices
-   Track connection status for each device

### Device Visibility Management

-   Hide devices from priority list (soft delete)
-   View and unhide previously hidden devices
-   Allow hiding both connected and disconnected devices
-   Hidden devices excluded from automatic switching

## User Interface

### Menu Bar

-   System tray icon showing app status
-   Dropdown menu displaying:
    -   Current output device name
    -   Current input device name
    -   Button to open Settings window
    -   Quit button

### Settings Window

-   Clean, modern macOS design aesthetic
-   Two separate sections:
    -   **Output Devices** list with priorities
    -   **Input Devices** list with priorities

### Device List Display

For each device show:

-   Connection status indicator (green dot = connected, gray = disconnected)
-   Device name
-   Drag handle (⋮⋮) for reordering
-   Hide/Delete button for disconnected devices
-   Visual feedback during drag operations

### Hidden Devices View

-   Toggle to show/unhide hidden devices
-   List of hidden devices with unhide buttons
-   Clear indication of hidden status

## Technical Requirements

### Performance

-   Lightweight background process
-   Minimal CPU usage when idle
-   Efficient event-driven architecture
-   No polling - use CoreAudio notifications

### macOS Integration

-   **CoreAudio Framework**: Device enumeration, control, and monitoring
    -   `AudioObjectGetPropertyData` for device queries
    -   `AudioObjectSetPropertyData` for device switching
    -   `AudioObjectAddPropertyListener` for change notifications
-   **UserDefaults**: Persistent storage for device priorities and settings
-   **SwiftUI**: Modern, native UI components
-   **MenuBarExtra**: Native menu bar integration

### Data Persistence

Store in UserDefaults:

-   Device priority order (separate for input/output)
-   Hidden device list
-   Previously seen devices with metadata:
    -   Device UID (unique identifier)
    -   Device name
    -   Device type (input/output)
    -   Last seen timestamp

### Device Identification

-   Use CoreAudio device UID for stable identification
-   Track device properties:
    -   Name
    -   Transport type (Bluetooth, USB, Built-in, AirPlay)
    -   Input/Output capabilities
    -   Connection status

## Application Architecture

### Components

1. **App Entry Point** (`App.swift`)

    - MenuBarExtra setup
    - Settings window management
    - Activation policy handling

2. **Menu Bar View** (`MenuBarView.swift`)

    - Display current devices
    - Settings and Quit buttons

3. **Settings View** (`SettingsView.swift`)

    - Device priority lists with drag-drop
    - Hidden device management
    - Visual feedback for connected/disconnected states

4. **Audio Device Manager** (`AudioDeviceManager.swift`)

    - CoreAudio interface wrapper
    - Device enumeration and detection
    - Device switching logic
    - Connection status monitoring

5. **Priority Store** (`DevicePriorityStore.swift`)

    - UserDefaults persistence
    - Priority order management
    - Hidden device tracking
    - Device history

6. **Switch Controller** (`DeviceSwitchController.swift`)
    - Automatic switching logic
    - Priority enforcement
    - Device change event handling
    - Debouncing for rapid changes

### Data Models

**AudioDevice**

```swift
struct AudioDevice {
    let id: String              // CoreAudio UID
    let name: String            // Display name
    let type: DeviceType        // .input or .output
    var isConnected: Bool       // Current connection status
    var isHidden: Bool          // User-hidden flag
}
```

## User Workflows

### Initial Setup

1. Launch app - appears in menu bar
2. Open Settings window
3. See all detected devices (connected and previously seen)
4. Drag to reorder devices by priority (top = highest)
5. Changes auto-save

### Normal Operation

1. App runs silently in menu bar
2. When device disconnects: auto-switch to next priority
3. When higher priority device connects: auto-switch to it
4. Manual switches by other apps: revert to priority device

### Managing Devices

1. Hide unwanted devices: click hide button
2. View hidden: toggle "Show Hidden" option
3. Unhide device: click unhide button in hidden list
4. Device returns to appropriate priority position

### Drag and Drop Reordering

1. Hover over device row - drag handle appears
2. Click and hold drag handle
3. Drag up/down to reorder
4. Release to set new priority
5. Changes apply immediately

## Edge Cases

-   **Device removed from system**: Remains in list as disconnected, can be hidden
-   **Bluetooth device out of range**: Marked disconnected, next priority selected
-   **Multiple devices connect simultaneously**: Switch to highest priority
-   **All devices disconnected**: No automatic switching occurs
-   **App restart**: Restore last known state and priorities
-   **Device renamed**: Update name in list, maintain priority by UID

## Success Criteria

-   Zero crashes during device connect/disconnect cycles
-   Switching happens within 500ms of device change
-   UI remains responsive during all operations
-   Priorities persist across app restarts
-   Works with all macOS audio device types
-   Clean, intuitive user interface
