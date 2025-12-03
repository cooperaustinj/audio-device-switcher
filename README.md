# Audio Device Switcher

A macOS menu bar application that automatically switches audio devices based on user-configured priority order. It ensures the highest priority available device is always selected for both input and output.

## Features

- **Automatic Device Switching**: Monitors device connections and automatically selects the highest priority available device
- **Priority Management**: Drag-and-drop interface to set device priority order
- **Disconnected Device Support**: Shows all devices including disconnected Bluetooth and other devices
- **Real-time Monitoring**: Responds immediately to device changes
- **Persistent Storage**: Remembers your device preferences across restarts

## Requirements

- macOS 13.0 or later
- Swift 5.9 or later

## Building

This project uses Swift Package Manager. You can build and run it from the command line or Xcode.

### Command Line

**Build:**
```bash
swift build -c release
```

**Run:**
```bash
swift run
```

The executable will be at `.build/release/AudioDeviceSwitcher` after building.

### Xcode (for Debugging)

**Open the project in Xcode:**
```bash
open Package.swift
```

Or in Xcode: **File → Open → Select `Package.swift`**

Xcode will automatically generate a project from the Swift Package. You can then:
- Set breakpoints
- Use the debugger
- Run with ⌘R
- Build with ⌘B

**Note:** Since this is a menu bar app (`LSUIElement`), it runs in the background. Look for the speaker icon in your menu bar when debugging.

### Create App Bundle

To create a proper macOS app bundle, use Xcode:
1. Open `Package.swift` in Xcode
2. Product → Archive
3. Export the app from the Organizer

## Usage

1. Launch the application - it will appear in your menu bar
2. Click the menu bar icon to see current input/output devices
3. Click "Preferences..." (or "Settings..." on macOS 14+) to open settings
4. Drag devices to reorder them by priority (top = highest priority)
5. Remove disconnected devices you no longer need
6. The app will automatically switch to the highest priority available device

## Project Structure

```
Sources/AudioDeviceSwitcher/
├── App.swift                    # Main app entry point
├── AudioDeviceManager.swift     # CoreAudio wrapper
├── DevicePriorityStore.swift    # UserDefaults storage
├── DeviceSwitchController.swift # Auto-switching logic
├── ContentView.swift            # Settings UI
├── MenuBarView.swift            # Menu bar content
├── Models/
│   └── AudioDevice.swift        # Data model
└── Resources/
    ├── Assets.xcassets/         # App icons and assets
    ├── Audio_Device_Switcher.entitlements
    └── Info.plist               # App configuration
```

## Development

The project is structured as a Swift Package Manager executable. All source files are in `Sources/AudioDeviceSwitcher/`.

### Key Components

- **AudioDeviceManager**: Handles CoreAudio device enumeration and control
- **DevicePriorityStore**: Manages device priorities and seen devices using UserDefaults
- **DeviceSwitchController**: Monitors device changes and automatically switches devices
- **ContentView**: Settings window with drag-and-drop priority lists
- **MenuBarView**: Menu bar menu showing current devices

## License

Copyright © 2025. All rights reserved.

