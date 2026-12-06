#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
swift build "$@" -c release
binary_dir=$(swift build "$@" -c release --show-bin-path)
app="$binary_dir/Switch Default Apps.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Assets/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp "$binary_dir/SwitchDefaultApps" "$app/Contents/MacOS/SwitchDefaultApps"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>local.switchdefaultapps</string>
    <key>CFBundleName</key>
    <string>Switch Default Apps</string>
    <key>CFBundleExecutable</key>
    <string>SwitchDefaultApps</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
</dict>
</plist>
PLIST
helper="$app/Contents/Helpers/Do Nothing.app"
mkdir -p "$helper/Contents/MacOS"
cp "$binary_dir/DoNothing" "$helper/Contents/MacOS/DoNothing"
cat > "$helper/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>local.switchdefaultapps.do-nothing</string>
    <key>CFBundleName</key>
    <string>Do Nothing</string>
    <key>CFBundleExecutable</key>
    <string>DoNothing</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSBackgroundOnly</key>
    <true/>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>URLs</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSItemContentTypes</key>
            <array><string>public.url</string></array>
        </dict>
    </array>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>local.switchdefaultapps.do-nothing.urls</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>*</string>
                <string>switchdefaults-test</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
PLIST
codesign --force --sign - "$helper"
codesign --force --sign - "$app"
printf '%s\n' "$app"
