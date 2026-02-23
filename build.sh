#!/bin/bash

set -e  # Exit on error

APP_NAME="Audio Device Switcher"
APP_BUNDLE="${APP_NAME}.app"
BUILD_DIR=".build/release"
EXECUTABLE_NAME="AudioDeviceSwitcher"

echo "🔨 Building ${APP_NAME}..."

# Clean previous build
if [ -d "${APP_BUNDLE}" ]; then
    echo "🧹 Cleaning previous build..."
    rm -rf "${APP_BUNDLE}"
fi

# Build with Swift Package Manager
echo "📦 Building executable..."
swift build -c release

# Create .app bundle structure
echo "📁 Creating .app bundle structure..."
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

# Copy executable
echo "📋 Copying executable..."
cp "${BUILD_DIR}/${EXECUTABLE_NAME}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Copy Info.plist (use the one from Xcode build or create a minimal one)
if [ -f "build/Build/Products/Release/${APP_BUNDLE}/Contents/Info.plist" ]; then
    echo "📄 Copying Info.plist..."
    cp "build/Build/Products/Release/${APP_BUNDLE}/Contents/Info.plist" "${APP_BUNDLE}/Contents/"
else
    echo "⚠️  Info.plist not found, creating minimal one..."
    cat > "${APP_BUNDLE}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>dev.austincooper.Audio-Device-Switcher</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
</dict>
</plist>
EOF
fi

# Copy resources
echo "🎨 Copying resources..."
if [ -d "Sources/AudioDeviceSwitcher/Resources/Assets.xcassets" ]; then
    cp -R "Sources/AudioDeviceSwitcher/Resources/Assets.xcassets" "${APP_BUNDLE}/Contents/Resources/"
fi

# Copy entitlements
echo "🔐 Copying entitlements..."
if [ -f "Sources/AudioDeviceSwitcher/Resources/Audio_Device_Switcher.entitlements" ]; then
    cp "Sources/AudioDeviceSwitcher/Resources/Audio_Device_Switcher.entitlements" "${APP_BUNDLE}/Contents/"
fi

echo ""
echo "✅ Build complete!"
echo "📦 .app bundle created at: $(pwd)/${APP_BUNDLE}"
echo "📊 Size: $(du -sh "${APP_BUNDLE}" | cut -f1)"

