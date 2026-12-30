#!/bin/sh
# Builds build/Statbar.app: a release build, stripped and signed ad hoc. Safe to run again.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
app="$root/build/Statbar.app"

swift build --package-path "$root" --configuration release --product Statbar
binary="$(swift build --package-path "$root" --configuration release --show-bin-path)/Statbar"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
strip -rSTx -o "$app/Contents/MacOS/Statbar" "$binary"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleExecutable</key><string>Statbar</string>
	<key>CFBundleIdentifier</key><string>local.statbar.Statbar</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>Statbar</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>26.0</string>
	<key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
