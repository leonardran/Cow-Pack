#!/bin/bash
#
# Builds Cow Pack.app with the Swift toolchain alone, for Macs that have the Xcode command
# line tools but not Xcode itself.
#
#   ./build-app.sh                                  builds "Cow Pack.app" beside this script
#   COW_OUTPUT_PATH="/somewhere/Cow Pack.app" ./build-app.sh
#
# Every build bumps the bundle's build number, so the version in the cow's menu bar tells you
# whether you are looking at the newest one. The folder this script lives in is written into
# the app, which is how "Update Cow…" finds its way back here.
#
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Cow Pack"
EXECUTABLE="CowPack"
SOURCES_DIR="$APP_NAME 🐄"
BUNDLE_ID="com.organizationName.Cow-Pack--"
VERSION="${COW_VERSION:-1.0}"
PROJECT_DIR="$PWD"

OUTPUT="${COW_OUTPUT_PATH:-$APP_NAME.app}"
case "$OUTPUT" in
    /*) ;;
    *) OUTPUT="$PROJECT_DIR/$OUTPUT" ;;
esac

SDK="$(xcrun --show-sdk-path --sdk macosx)"
TARGET="$(uname -m)-apple-macos14.0"

PREVIOUS_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$OUTPUT/Contents/Info.plist" 2>/dev/null || echo 0)"
case "$PREVIOUS_BUILD" in
    ''|*[!0-9]*) PREVIOUS_BUILD=0 ;;
esac
BUILD=$((PREVIOUS_BUILD + 1))

SOURCES=()
while IFS= read -r -d '' file; do
    SOURCES+=("$file")
done < <(find "$SOURCES_DIR" -name '*.swift' -print0)

rm -rf "$OUTPUT"
mkdir -p "$OUTPUT/Contents/MacOS" "$OUTPUT/Contents/Resources"

xcrun swiftc -O \
    -swift-version 5 \
    -sdk "$SDK" \
    -target "$TARGET" \
    -o "$OUTPUT/Contents/MacOS/$EXECUTABLE" \
    "${SOURCES[@]}"

# Turn the app's icon (drawn into the asset catalog) into the .icns a built bundle needs.
ICON_KEY=""
ICON_SOURCE=""
ICON_DIR="$SOURCES_DIR/Assets.xcassets/AppIcon.appiconset"
if [ -d "$ICON_DIR" ]; then
    ICON_SOURCE="$(find "$ICON_DIR" -name '*.png' -exec stat -f '%z %N' {} \; 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
fi
if [ -n "$ICON_SOURCE" ] && [ -f "$ICON_SOURCE" ] && [ -x /usr/bin/python3 ]; then
    if /usr/bin/python3 - "$ICON_SOURCE" "$OUTPUT/Contents/Resources/AppIcon.icns" <<'PYICON'
import pathlib, struct, subprocess, sys, tempfile

source, destination = sys.argv[1], sys.argv[2]
# An .icns file is a header, then one chunk per size: type, length, PNG data.
sizes = [("icp4", 16), ("icp5", 32), ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024)]
with tempfile.TemporaryDirectory() as work:
    chunks = []
    for kind, pixels in sizes:
        png = pathlib.Path(work) / f"{pixels}.png"
        subprocess.run(["/usr/bin/sips", "-z", str(pixels), str(pixels), source, "--out", str(png)],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        data = png.read_bytes()
        chunks.append(kind.encode("ascii") + struct.pack(">I", len(data) + 8) + data)
    body = b"".join(chunks)
    pathlib.Path(destination).write_bytes(b"icns" + struct.pack(">I", len(body) + 8) + body)
PYICON
    then
        ICON_KEY="<key>CFBundleIconFile</key>
	<string>AppIcon</string>"
    fi
fi

# The USDZ models travel inside the bundle, next to the icon.
if [ -d "$SOURCES_DIR/Resources/models" ]; then
    ditto "$SOURCES_DIR/Resources/models" "$OUTPUT/Contents/Resources/models"
fi
if [ -d "$SOURCES_DIR/Resources/Sounds" ]; then
    ditto "$SOURCES_DIR/Resources/Sounds" "$OUTPUT/Contents/Resources/Sounds"
fi

cat > "$OUTPUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key>
	<string>$EXECUTABLE</string>
$ICON_KEY
	<key>CFBundleIdentifier</key>
	<string>$BUNDLE_ID</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$APP_NAME</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>$VERSION</string>
	<key>CFBundleVersion</key>
	<string>$BUILD</string>
	<key>CowProjectPath</key>
	<string>$PROJECT_DIR</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
</dict>
</plist>
PLIST

printf 'APPL????' > "$OUTPUT/Contents/PkgInfo"
codesign --force --sign - "$OUTPUT" >/dev/null 2>&1 || true

echo "Built $OUTPUT (version $VERSION, build $BUILD)"
