#!/bin/bash
# Builds NepalGold.app with the Command Line Tools alone (no Xcode needed).
#   ./build.sh            build into ./build
#   ./build.sh install    build, copy to /Applications, register the widget, launch
set -euo pipefail
cd "$(dirname "$0")"

SDK=$(xcrun --sdk macosx --show-sdk-path)
TARGET="$(uname -m)-apple-macos14.0"
APP=build/NepalGold.app
APPEX="$APP/Contents/PlugIns/NepalGoldWidget.appex"
FLAGS=(-sdk "$SDK" -target "$TARGET" -swift-version 5 -O -parse-as-library)

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APPEX/Contents/MacOS"

echo "Compiling app…"
xcrun swiftc "${FLAGS[@]}" -module-name NepalGold Shared/*.swift App/*.swift \
  -o "$APP/Contents/MacOS/NepalGold"

echo "Compiling widget…"
xcrun swiftc "${FLAGS[@]}" -module-name NepalGoldWidget -application-extension \
  -Xlinker -e -Xlinker _NSExtensionMain \
  Shared/*.swift Widget/*.swift -o "$APPEX/Contents/MacOS/NepalGoldWidget"

cp App/Info.plist "$APP/Contents/Info.plist"
cp Widget/Info.plist "$APPEX/Contents/Info.plist"

# Ad-hoc by default. With an Apple certificate, run:
#   SIGN_IDENTITY="Apple Development: …" TEAM_ID=XXXXXXXXXX ./build.sh install
IDENTITY="${SIGN_IDENTITY:--}"
echo "Signing with: $IDENTITY"
entitlements() {   # $1 source file, $2 output
  cp "$1" "$2"
  if [[ -n "${TEAM_ID:-}" ]]; then
    sed -i '' "s/\$(TeamIdentifierPrefix)/${TEAM_ID}./" "$2"
  else
    # macOS rejects App Groups without a team ID and prompts the user, so leave it out.
    /usr/libexec/PlistBuddy -c "Delete :com.apple.security.application-groups" "$2"
  fi
}
entitlements Widget/NepalGoldWidget.entitlements build/widget.entitlements
entitlements App/NepalGold.entitlements build/app.entitlements
codesign --force --sign "$IDENTITY" --entitlements build/widget.entitlements "$APPEX"
codesign --force --sign "$IDENTITY" --entitlements build/app.entitlements "$APP"
codesign --verify --deep --strict "$APP"

if [[ "${1:-}" == "install" ]]; then
  echo "Installing to /Applications…"
  pkill -x NepalGold 2>/dev/null || true
  pkill -x NepalGoldWidget 2>/dev/null || true
  rm -rf /Applications/NepalGold.app
  cp -R "$APP" /Applications/
  LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  # Drop the build copy from Launch Services so only one widget is registered.
  "$LSREGISTER" -u "$PWD/$APP" 2>/dev/null || true
  rm -rf "$APP"
  "$LSREGISTER" -f -R /Applications/NepalGold.app
  pluginkit -a /Applications/NepalGold.app/Contents/PlugIns/NepalGoldWidget.appex
  open /Applications/NepalGold.app
  echo "Done."
else
  echo "Built $APP"
fi
