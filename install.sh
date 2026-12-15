#!/bin/sh
# Builds Scroll, puts it in /Applications, and starts it.
set -e
cd "$(dirname "$0")"
./build.sh
pkill -x Scroll 2>/dev/null && sleep 0.5 || true
rm -rf /Applications/Scroll.app
cp -R build/Scroll.app /Applications/Scroll.app
open /Applications/Scroll.app
echo "Installed /Applications/Scroll.app"
