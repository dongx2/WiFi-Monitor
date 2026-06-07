#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="WiFi Monitor"
BUILD_DIR="$PROJECT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
SWIFT_FILES=(
    "$PROJECT_DIR/App/Models/WiFiModels.swift"
    "$PROJECT_DIR/App/Services/WiFiScanner.swift"
    "$PROJECT_DIR/App/Views/ChannelChartView.swift"
    "$PROJECT_DIR/App/Views/RecommendationView.swift"
    "$PROJECT_DIR/App/Views/NetworkListView.swift"
    "$PROJECT_DIR/App/Views/AdviceCardView.swift"
    "$PROJECT_DIR/App/Views/RSSITrendChartView.swift"
    "$PROJECT_DIR/App/ContentView.swift"
    "$PROJECT_DIR/App/WiFiMonitorApp.swift"
)

echo "🔨 编译 WiFi Monitor..."
rm -rf "$BUILD_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Compile
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/swift_cache \
TMPDIR=/tmp \
swiftc \
    -o "$APP_BUNDLE/Contents/MacOS/WiFiMonitor" \
    -framework SwiftUI \
    -framework AppKit \
    -framework CoreWLAN \
    -framework Foundation \
    -sdk $(xcrun --show-sdk-path --sdk macosx) \
    -target arm64-apple-macosx15.0 \
    -module-cache-path /tmp/swift_modules \
    -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
    "${SWIFT_FILES[@]}" \
    2>&1

# Generate app icon
python3 -c "
from PIL import Image
import struct, os

ICON_SRC = '/tmp/wifi_icon_1024.png'
ICONSET_DIR = '/tmp/WiFiMonitor.iconset'
os.makedirs(ICONSET_DIR, exist_ok=True)

sizes = {
    'icon_16x16.png': 16, 'icon_16x16@2x.png': 32,
    'icon_32x32.png': 32, 'icon_32x32@2x.png': 64,
    'icon_128x128.png': 128, 'icon_128x128@2x.png': 256,
    'icon_256x256.png': 256, 'icon_256x256@2x.png': 512,
    'icon_512x512.png': 512, 'icon_512x512@2x.png': 1024,
}

img = Image.open(ICON_SRC)
for name, size in sizes.items():
    r = img.resize((size, size), Image.LANCZOS)
    r.save(os.path.join(ICONSET_DIR, name), 'PNG')

# Build ICNS manually
entries = []
icns_codes = {
    'icp4': 16, 'icp5': 32, 'ic11': 32, 'icp6': 64,
    'ic07': 128, 'ic08': 256, 'ic09': 512, 'ic10': 1024, 'ic14': 512,
}
for code, size in icns_codes.items():
    r = img.resize((size, size), Image.LANCZOS)
    import io
    buf = io.BytesIO()
    r.save(buf, format='PNG')
    entries.append((code, buf.getvalue()))

total = 8 + sum(8 + len(d) for _, d in entries)
with open('$BUILD_DIR/$APP_NAME.app/Contents/Resources/AppIcon.icns', 'wb') as f:
    f.write(b'icns')
    f.write(struct.pack('>I', total))
    for code, data in entries:
        f.write(code.encode('ascii'))
        f.write(struct.pack('>I', 8 + len(data)))
        f.write(data)
print('App icon generated')
" 2>&1 || echo "Icon generation skipped (Pillow not available)"

echo "✅ 编译完成"

# Create Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>WiFi Monitor</string>
    <key>CFBundleDisplayName</key>
    <string>WiFi Monitor</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.wifimonitor</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleExecutable</key>
    <string>WiFiMonitor</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
</dict>
</plist>
PLIST

# Create PkgInfo
echo -n 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

echo ""
echo "==================================="
echo "  ✅ 构建完成"
echo "  📦 $APP_BUNDLE"
echo "==================================="
echo ""
echo "  启动命令:"
echo "  open '$APP_BUNDLE'"
echo ""

# ========================================
# 打包 DMG
# ========================================
DMG_NAME="WiFi-Monitor"
DMG_FILE="$BUILD_DIR/$DMG_NAME.dmg"
DMG_TMP="$BUILD_DIR/dmg_temp"

echo ""
echo "📦 打包 DMG..."
rm -rf "$DMG_TMP" "$DMG_FILE"
mkdir -p "$DMG_TMP"
cp -R "$APP_BUNDLE" "$DMG_TMP/"
ln -s /Applications "$DMG_TMP/Applications"

hdiutil create \
    -volname "$DMG_NAME" \
    -srcfolder "$DMG_TMP" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_FILE"

rm -rf "$DMG_TMP"

echo ""
echo "==================================="
echo "  ✅ DMG 打包完成"
echo "  📀 $DMG_FILE"
echo "==================================="
echo ""
echo "  打开 DMG:"
echo "  open '$DMG_FILE'"
