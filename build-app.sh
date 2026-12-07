#!/bin/bash
#
# Builds Cow Pack.app with the Swift toolchain alone, for Macs that have the Xcode command
# line tools but not Xcode itself.
#
#   ./build-app.sh                                  builds "Cow Pack.app" beside this script
#   COW_OUTPUT_PATH="/somewhere/Cow Pack.app" ./build-app.sh
#   COW_ARCHS="arm64 x86_64" ./build-app.sh          builds one app for both Macs
#
# Every build bumps the bundle's build number, so the version in the cow's menu bar tells you
# whether you are looking at the newest one. The folder this script lives in is written into
# the app, which is how "Update Cow…" finds its way back here. GitHub Actions builds with
# COW_ARCHS, and sets the version and the build number from the tag it was pushed for.
#
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Cow Pack"
EXECUTABLE="CowPack"
SOURCES_DIR="$APP_NAME 🐄"
BUNDLE_ID="com.organizationName.Cow-Pack--"
VERSION="${COW_VERSION:-1.0}"
ARCHS="${COW_ARCHS:-$(uname -m)}"
PROJECT_DIR="$PWD"
# An empty path is kept empty: a copy downloaded from a release has no project folder to go back
# to, so "Update Cow…" has nothing to build from and says so.
PROJECT_PATH="${COW_PROJECT_PATH-$PROJECT_DIR}"

OUTPUT="${COW_OUTPUT_PATH:-$APP_NAME.app}"
case "$OUTPUT" in
    /*) ;;
    *) OUTPUT="$PROJECT_DIR/$OUTPUT" ;;
esac

SDK="$(xcrun --show-sdk-path --sdk macosx)"

PREVIOUS_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$OUTPUT/Contents/Info.plist" 2>/dev/null || echo 0)"
case "$PREVIOUS_BUILD" in
    ''|*[!0-9]*) PREVIOUS_BUILD=0 ;;
esac
BUILD="${COW_BUILD:-$((PREVIOUS_BUILD + 1))}"

SOURCES=()
while IFS= read -r -d '' file; do
    SOURCES+=("$file")
done < <(find "$SOURCES_DIR" -name '*.swift' -print0)

# A fresh bundle is built beside the live one and swapped in at the end: deleting the app in
# place would leave the copy in the Dock pointing at a bundle that is gone, which breaks it.
STAGING="$OUTPUT.building"
PREVIOUS="$OUTPUT.previous"
rm -rf "$STAGING"
mkdir -p "$STAGING/Contents/MacOS" "$STAGING/Contents/Resources"

# One binary per architecture, then one fat binary holding them all: a Mac with an Intel chip
# runs the same app as one with Apple's, so a release needs neither to build the other's half.
BINARIES=()
for ARCH in $ARCHS; do
    BINARY="$STAGING/Contents/MacOS/$EXECUTABLE-$ARCH"
    xcrun swiftc -O \
        -swift-version 5 \
        -sdk "$SDK" \
        -target "$ARCH-apple-macos14.0" \
        -o "$BINARY" \
        "${SOURCES[@]}"
    BINARIES+=("$BINARY")
done
if [ "${#BINARIES[@]}" -eq 1 ]; then
    mv "${BINARIES[0]}" "$STAGING/Contents/MacOS/$EXECUTABLE"
else
    xcrun lipo -create "${BINARIES[@]}" -output "$STAGING/Contents/MacOS/$EXECUTABLE"
    rm -f "${BINARIES[@]}"
fi

# Turn the app's icon (drawn into the asset catalog) into the .icns a built bundle needs.
ICON_KEY=""
ICON_SOURCE=""
ICON_DIR="$SOURCES_DIR/Assets.xcassets/AppIcon.appiconset"
if [ -d "$ICON_DIR" ]; then
    ICON_SOURCE="$(find "$ICON_DIR" -name '*.png' -exec stat -f '%z %N' {} \; 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
fi
if [ -n "$ICON_SOURCE" ] && [ -f "$ICON_SOURCE" ] && [ -x /usr/bin/python3 ]; then
    if /usr/bin/python3 - "$ICON_SOURCE" "$STAGING/Contents/Resources/AppIcon.icns" <<'PYICON'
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
    ditto "$SOURCES_DIR/Resources/models" "$STAGING/Contents/Resources/models"
fi
if [ -d "$SOURCES_DIR/Resources/Sounds" ]; then
    ditto "$SOURCES_DIR/Resources/Sounds" "$STAGING/Contents/Resources/Sounds"
fi

cat > "$STAGING/Contents/Info.plist" <<PLIST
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
	<string>$PROJECT_PATH</string>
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

printf 'APPL????' > "$STAGING/Contents/PkgInfo"

# Swap the new build in for the old one, then sign what is now on disk.
rm -rf "$PREVIOUS"
if [ -e "$OUTPUT" ]; then
    mv "$OUTPUT" "$PREVIOUS" 2>/dev/null || true
fi
mv "$STAGING" "$OUTPUT"
rm -rf "$PREVIOUS"
codesign --force --sign - "$OUTPUT" >/dev/null 2>&1 || true

echo "Built $OUTPUT (version $VERSION, build $BUILD)"
