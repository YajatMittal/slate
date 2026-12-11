#!/bin/zsh
# Builds Slate.app into ./build. Works with just the Command Line Tools.
set -e
cd "$(dirname "$0")/.."

# The newest SDK in the Command Line Tools needs Xcode for SwiftUI's macros,
# so build against the 26.5 SDK when it's there.
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
if [[ -d "$SDK" ]] && ! xcode-select -p | grep -q Xcode.app; then
  export SDKROOT="$SDK"
fi

swift build -c release

APP=build/Slate.app
# Update the bundle in place rather than deleting it, so the Dock and Finder
# keep their link to it and don't lose the icon.
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Slate" "$APP/Contents/MacOS/Slate"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# App icon: turn the 1024px PNG into an .icns with every size macOS wants.
ICONSET=build/AppIcon.iconset
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

# Tell macOS the app changed so it picks up the current icon.
touch "$APP"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" >/dev/null 2>&1 || true

echo "Built $APP"
