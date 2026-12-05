#!/bin/sh
set -eu

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="AntigravityMonitor"
APP_BUNDLE="$PROJECT_DIR/${APP_NAME}.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"

echo "==> Building ${APP_NAME}.app ..."

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

swiftc \
    -O \
    -parse-as-library \
    -framework SwiftUI \
    -framework AppKit \
    -framework Combine \
    "$PROJECT_DIR/Sources/Models.swift" \
    "$PROJECT_DIR/Sources/LucideIcon.swift" \
    "$PROJECT_DIR/Sources/CLIQuotaSyncer.swift" \
    "$PROJECT_DIR/Sources/UsageStore.swift" \
    "$PROJECT_DIR/Sources/PopoverView.swift" \
    "$PROJECT_DIR/Sources/AntigravityMonitorApp.swift" \
    -o "$MACOS_DIR/$APP_NAME"

if [ -f "$PROJECT_DIR/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ko</string>
    <key>CFBundleExecutable</key>
    <string>AntigravityMonitor</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.antigravity.monitor</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Antigravity Monitor</string>
    <key>CFBundleDisplayName</key>
    <string>Antigravity Monitor</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# Ad-hoc code sign for clean local execution on Apple Silicon
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "==> Built successfully: $APP_BUNDLE"
