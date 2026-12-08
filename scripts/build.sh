#!/bin/bash
# Builds Luma and packages it as a DMG.
#
#   scripts/build.sh                 test, build a universal Release app, make the DMG
#   scripts/build.sh --skip-tests    same, without running the test suite
#
# Optional signing for distribution to other Macs (all three must be set):
#   DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)"
#   NOTARY_PROFILE=<name created with: xcrun notarytool store-credentials>
# Without them the app is ad-hoc signed, which runs on the Mac that built it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Luma"
BUILD_DIR="$ROOT/build"
DERIVED="$BUILD_DIR/DerivedData"
APP="$DERIVED/Build/Products/Release/$APP_NAME.app"
DIST="$ROOT/dist"
VERSION="$(sed -n 's/.*MARKETING_VERSION = \(.*\);/\1/p' "$ROOT/Luma.xcodeproj/project.pbxproj" | head -1)"
# A fixed name, so ".../releases/latest/download/Luma.dmg" always serves the newest release.
DMG="$DIST/Luma.dmg"

step() { printf '\n\033[1m==> %s\033[0m\n' "$1"; }

if [[ "${1:-}" != "--skip-tests" ]]; then
  step "Running tests"
  (cd "$ROOT/Packages/LumaKit" && swift test 2>&1 | tee "$BUILD_DIR.test.log" | grep -E "Test run with|recorded an issue|error:")
  grep -q "Test run with .* passed" "$BUILD_DIR.test.log" || { echo "Tests failed. See $BUILD_DIR.test.log"; exit 1; }
  rm -f "$BUILD_DIR.test.log"
fi

step "Building universal Release (arm64 + x86_64)"
rm -rf "$BUILD_DIR"
xcodebuild -project "$ROOT/Luma.xcodeproj" -scheme Luma \
  -configuration Release -derivedDataPath "$DERIVED" -destination "generic/platform=macOS" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build -quiet
[[ -d "$APP" ]] || { echo "Build produced no app"; exit 1; }

step "Checking architectures"
ARCHS_FOUND="$(lipo -archs "$APP/Contents/MacOS/$APP_NAME")"
echo "Executable architectures: $ARCHS_FOUND"
[[ "$ARCHS_FOUND" == *arm64* && "$ARCHS_FOUND" == *x86_64* ]] || { echo "Not a universal binary"; exit 1; }

if [[ -n "${DEVELOPER_ID:-}" ]]; then
  step "Signing with $DEVELOPER_ID"
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$APP"
else
  step "Ad-hoc signing (no Developer ID configured)"
  codesign --force --options runtime --sign - "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"

step "Creating DMG"
STAGE="$BUILD_DIR/dmg"
rm -rf "$STAGE" && mkdir -p "$STAGE" "$DIST"
ditto "$APP" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
cp "$ROOT/scripts/dmg/Read Me.txt" "$STAGE/Read Me.txt"
cp "$ROOT/scripts/dmg/Uninstall.command" "$STAGE/Uninstall.command"
chmod +x "$STAGE/Uninstall.command"
rm -f "$DMG"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -fs HFS+ -format UDZO -imagekey zlib-level=9 -ov "$DMG" >/dev/null

if [[ -n "${DEVELOPER_ID:-}" ]]; then
  codesign --force --timestamp --sign "$DEVELOPER_ID" "$DMG"
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    step "Notarizing"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
  fi
fi

hdiutil verify "$DMG" >/dev/null && echo "DMG verified."
step "Done"
echo "App: $APP"
echo "DMG: $DMG ($(du -h "$DMG" | cut -f1))"
