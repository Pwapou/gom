#!/bin/sh
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")"
mkdir -p ../outputs
tmp=$(mktemp -d ../outputs/.build.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/gom.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
clang -Wall -Werror -fstack-protector-strong -O2 -mmacosx-version-min=13.0 -fobjc-arc -framework UniformTypeIdentifiers -framework QuartzCore -framework ServiceManagement -framework Carbon -framework UserNotifications -framework Cocoa -framework IOKit gom.m -o "$app/Contents/MacOS/gom"
mkdir -p "$app/Contents/Resources"

cp ../bin/gom-run "$app/Contents/Resources/gom-run"
cp -R fr.lproj en.lproj ko.lproj "$app/Contents/Resources/"
icons="$tmp/gom.iconset"
mkdir "$icons"
clang -framework Foundation -framework CoreGraphics -framework ImageIO Icon.m -o "$tmp/icon"
for n in 16 32 128 256 512; do
 "$tmp/icon" "$n" "$icons/icon_${n}x${n}.png"
 "$tmp/icon" "$((2*n))" "$icons/icon_${n}x${n}@2x.png"
done
python3 -I icns.py "$icons" "$app/Contents/Resources/gom.icns"
codesign --force --options runtime --entitlements gom.entitlements --sign - "$app"
codesign --verify --strict "$app"
if [ -e ../outputs/gom.app ]; then echo "gom existe déjà"; exit 1; fi
mv "$app" ../outputs/
