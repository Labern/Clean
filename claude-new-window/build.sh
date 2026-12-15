#!/bin/bash
# Builds, signs and installs "Claude New Window" (personal ⇧⌘N helper for
# the Claude desktop app), and loads it as a LaunchAgent.
#   ./build.sh              build + install + (re)load
#   ./build.sh --uninstall  unload, delete the LaunchAgent and the app
set -euo pipefail

NAME="Claude New Window"
BUNDLE_ID="com.labern.claude-new-window"
LABEL="$BUNDLE_ID"
DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_APP="$HOME/Applications/$NAME.app"
EXEC="$INSTALL_APP/Contents/MacOS/claude-new-window"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

if [ "${1:-}" = "--uninstall" ]; then
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  rm -f "$PLIST"
  rm -rf "$INSTALL_APP"
  echo "› uninstalled $NAME"
  exit 0
fi

# Build outside the Desktop: iCloud adds Finder attributes there that break codesign.
WORK="${TMPDIR:-/tmp}/claude-new-window-build"
APP="$WORK/$NAME.app"
rm -rf "$WORK"
mkdir -p "$APP/Contents/MacOS"

swiftc -O "$DIR/main.swift" -o "$APP/Contents/MacOS/claude-new-window"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleExecutable</key><string>claude-new-window</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
EOF

xattr -cr "$APP"
IDENTITIES="$(security find-identity -v -p codesigning 2>/dev/null)"
DEV_ID="$(echo "$IDENTITIES" | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)"
if [ -n "$DEV_ID" ]; then codesign --force --options runtime --timestamp --sign "$DEV_ID" --identifier "$BUNDLE_ID" "$APP"; else codesign --force --sign - "$APP"; fi

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$INSTALL_APP"
cp -R "$APP" "$INSTALL_APP"

mkdir -p "$(dirname "$PLIST")"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$EXEC</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><false/>
  <key>ProcessType</key><string>Interactive</string>
</dict>
</plist>
EOF

launchctl bootstrap "$DOMAIN" "$PLIST"
echo "› installed $INSTALL_APP and loaded $LABEL"
