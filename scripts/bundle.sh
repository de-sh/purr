#!/bin/sh
# Builds dist/Purr.app (universal: Apple silicon + Intel) and the installer, dist/Purr.dmg.
# Usage: scripts/bundle.sh [version, default 1.0.0]
# Env:   BUNDLE_ID       default dev.shenoi.purr
#        SIGN_IDENTITY   a "Developer ID Application: …" identity; default "-" (ad hoc, not notarizable)
#        NOTARY_PROFILE  a notarytool keychain profile; when set, notarizes and staples the DMG
set -eu
cd "$(dirname "$0")/.."
VERSION=${1:-1.0.0}
BUNDLE_ID=${BUNDLE_ID:-dev.shenoi.purr}
SIGN_IDENTITY=${SIGN_IDENTITY:--}

for arch in arm64 x86_64; do
  swift build -c release --triple "$arch-apple-macosx13.0" --scratch-path ".build/$arch"
done

APP=dist/Purr.app
rm -rf dist && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp assets/AppIcon.icns assets/MenuBar.pdf assets/MenuBarPurring.pdf "$APP/Contents/Resources/"
lipo -create .build/arm64/release/Purr .build/x86_64/release/Purr -output "$APP/Contents/MacOS/Purr"
sed -e "s/@VERSION@/$VERSION/g" -e "s/@BUNDLE_ID@/$BUNDLE_ID/g" Info.plist > "$APP/Contents/Info.plist"

if [ "$SIGN_IDENTITY" = "-" ]; then
  codesign --force --sign - "$APP"
else
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
fi

# The installer: a disk image with Purr next to a link to Applications, to drag it across.
STAGE=$(mktemp -d)/Purr
mkdir -p "$STAGE" && cp -R "$APP" "$STAGE/" && ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname Purr -srcfolder "$STAGE" -fs HFS+ -format ULFO -ov dist/Purr.dmg
[ "$SIGN_IDENTITY" = "-" ] || codesign --sign "$SIGN_IDENTITY" --timestamp dist/Purr.dmg

if [ -n "${NOTARY_PROFILE:-}" ]; then
  xcrun notarytool submit dist/Purr.dmg --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple dist/Purr.dmg
fi
echo "built $APP and dist/Purr.dmg ($VERSION)"
