#!/bin/sh
# Builds build/Scroll.app (release) and signs it.
# Uses the local identity from scripts/make-signing-cert.sh so macOS permissions survive rebuilds.
set -e
cd "$(dirname "$0")"
ROOT="$(pwd)"
swift build -c release
APP=build/Scroll.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Scroll "$APP/Contents/MacOS/Scroll"
cp Resources/Info.plist "$APP/Contents/Info.plist"

KC="$ROOT/.signing/scroll-signing.keychain-db"
[ -f "$KC" ] || ./scripts/make-signing-cert.sh
security unlock-keychain -p scroll-signing "$KC"
HASH="$(security find-certificate -c "Scroll Local Signing" -Z "$KC" | awk '/SHA-1/ {print $3}')"
codesign --force --keychain "$KC" --sign "$HASH" --identifier local.scroll.Scroll "$APP"
echo "Built $APP"
