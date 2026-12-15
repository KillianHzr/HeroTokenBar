#!/bin/bash
# Builds HeroTokenBar.app into build/. With --install, puts it in /Applications in place of the one there.
#   DELVE_NATIVE_ONLY=1   this Mac's architecture only, twice as fast
#   CODESIGN_IDENTITY=... signs with this identity instead of ad hoc
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="HeroTokenBar"
IDENTIFIER="io.github.killianhzr.herotokenbar"
VERSION="$(cat VERSION)"
APP="build/$NAME.app"

ARCHS=(arm64 x86_64)
[[ "${DELVE_NATIVE_ONLY:-0}" == "1" ]] && ARCHS=("$(uname -m)")
SLICES=()
for arch in "${ARCHS[@]}"; do
    echo "==> swift build, $arch"
    swift build -c release --arch "$arch"
    BIN="$(swift build -c release --arch "$arch" --show-bin-path)"
    SLICES+=("$BIN/$NAME")
done

echo "==> $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${SLICES[@]}" -output "$APP/Contents/MacOS/$NAME"
strip -rSTx "$APP/Contents/MacOS/$NAME" 2>/dev/null || strip -rSx "$APP/Contents/MacOS/$NAME"
cp -R "$BIN/${NAME}_${NAME}.bundle" "$APP/Contents/Resources/"
cp -R "$BIN/${NAME}_HeroRules.bundle" "$APP/Contents/Resources/"
cp assets/AppIcon.icns "$APP/Contents/Resources/"
cp LICENSE "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>$IDENTIFIER</string>
    <key>CFBundleName</key><string>$NAME</string>
    <key>CFBundleDisplayName</key><string>$NAME</string>
    <key>CFBundleExecutable</key><string>$NAME</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array><string>en</string><string>fr</string></array>
    <key>LSApplicationCategoryType</key><string>public.app-category.role-playing-games</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$APP"
codesign --verify "$APP"

[[ "${1:-}" == "--install" ]] || { echo "Done: open $APP"; exit 0; }

echo "==> /Applications/$NAME.app"
# Copied and checked beside the old one before anything is closed: a full disk must not leave the player without a game.
STAGED="/Applications/.$NAME.new" OLD="/Applications/.$NAME.old" DEST="/Applications/$NAME.app"
rm -rf "$STAGED" "$OLD"
cp -R "$APP" "$STAGED"
codesign --verify "$STAGED"
pkill -x "$NAME" 2>/dev/null || true
for _ in $(seq 1 20); do pgrep -x "$NAME" >/dev/null || break; sleep 0.5; done
[[ -d "$DEST" ]] && mv "$DEST" "$OLD"
if ! mv "$STAGED" "$DEST"; then
    [[ -d "$OLD" ]] && mv "$OLD" "$DEST"
    echo "Install failed, the previous app is back." >&2
    exit 1
fi
rm -rf "$OLD"
echo "Done: open $DEST"
