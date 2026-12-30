#!/bin/sh
set -eu
cd "$(dirname "$0")/../outputs"

codesign --verify --deep --strict gom.app
codesign -dv --verbose=2 gom.app 2>&1 | grep runtime
codesign -d --entitlements :- gom.app 2>/dev/null | python3 -I -c '
import plistlib, sys
e = plistlib.loads(sys.stdin.buffer.read())
assert e == {"com.apple.security." + x: True for x in ("app-sandbox", "files.user-selected.read-only", "files.bookmarks.app-scope")}, e'

archs=$(lipo -archs gom.app/Contents/MacOS/gom)
echo "Architectures: $archs"

hdiutil verify gom.dmg

if [ "${GOM_NOTARIZED:-0}" = "1" ]; then
    spctl -a -vvv -t exec gom.app
    xcrun stapler validate gom.app
    xcrun stapler validate gom.dmg
fi

shasum -a 256 gom.dmg > SHA256SUMS
shasum -a 256 -c SHA256SUMS
