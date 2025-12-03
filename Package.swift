// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AudioDeviceSwitcher",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "AudioDeviceSwitcher",
            targets: ["AudioDeviceSwitcher"]
        )
    ],
    targets: [
        .executableTarget(
            name: "AudioDeviceSwitcher",
            dependencies: [],
            path: "Sources/AudioDeviceSwitcher",
            exclude: ["Resources/Info.plist"],
            resources: [
                .process("Resources/Assets.xcassets"),
                .copy("Resources/Audio_Device_Switcher.entitlements")
            ],
            linkerSettings: [
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreAudioKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        )
    ]
)

