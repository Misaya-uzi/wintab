#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="WinTab"
BUNDLE_ID="com.sunshine.wintab"
CONFIGURATION="debug"
MODE="${1:-run}"
VERSION="0.1.0"

if [[ "$MODE" == "--package" || "$MODE" == "package" ]]; then
  CONFIGURATION="release"
fi

cd "$ROOT_DIR"

if [[ "$MODE" == "--help" ]]; then
  echo "Usage: ./script/build_and_run.sh [run|--debug|--verify|--logs|--telemetry|--package]"
  exit 0
fi

/usr/bin/pkill -x "$APP_NAME" >/dev/null 2>&1 || true

swift build -c "$CONFIGURATION"
BIN_DIR="$(swift build -c "$CONFIGURATION" --show-bin-path)"
EXECUTABLE="$BIN_DIR/$APP_NAME"

APP_BUNDLE="$ROOT_DIR/dist/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
BUILD_ASSETS="$ROOT_DIR/build-assets"
APP_ICON="$BUILD_ASSETS/AppIcon.icns"

/bin/rm -rf "$APP_BUNDLE"
/bin/mkdir -p "$MACOS" "$RESOURCES" "$BUILD_ASSETS"
/bin/cp "$EXECUTABLE" "$MACOS/$APP_NAME"
/bin/chmod +x "$MACOS/$APP_NAME"
swift "$ROOT_DIR/script/generate_app_icon.swift" "$APP_ICON"
/bin/cp "$APP_ICON" "$RESOURCES/AppIcon.icns"

/bin/cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

/usr/bin/codesign --force --sign - "$APP_BUNDLE" >/dev/null

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    /usr/bin/lldb -- "$MACOS/$APP_NAME"
    ;;
  --verify|verify)
    open_app
    /bin/sleep 1
    if /usr/bin/pgrep -x "$APP_NAME" >/dev/null; then
      echo "$APP_NAME is running from $APP_BUNDLE"
    else
      echo "$APP_NAME did not start" >&2
      exit 1
    fi
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate 'process == "WinTab"'
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate 'subsystem == "com.sunshine.wintab"'
    ;;
  --package|package)
    RELEASE_DIR="$ROOT_DIR/release"
    ZIP_PATH="$RELEASE_DIR/$APP_NAME-$VERSION-macOS.zip"
    /bin/mkdir -p "$RELEASE_DIR"
    /bin/rm -f "$ZIP_PATH"
    COPYFILE_DISABLE=1 /usr/bin/ditto -c -k --norsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"
    echo "Packaged $ZIP_PATH"
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify|--package]" >&2
    exit 2
    ;;
esac
