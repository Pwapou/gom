#!/bin/sh
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")"

mkdir -p ../outputs
tmp=$(mktemp -d ../outputs/.build.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT

app="$tmp/gom.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"

# Build a universal binary (arm64 + x86_64) by default.
archs=${GOM_ARCHS:-"arm64 x86_64"}
arch_flags=""
for a in $archs; do
    arch_flags="$arch_flags -arch $a"
done

# shellcheck disable=SC2086
clang $arch_flags -Wall -Werror -fstack-protector-strong -O2 -mmacosx-version-min=13.0 -fobjc-arc \
    -framework UniformTypeIdentifiers -framework QuartzCore -framework ServiceManagement \
    -framework Carbon -framework UserNotifications -framework Cocoa -framework IOKit \
    gom.m GomEngine.m GomPowerBackend.m GomRules.m GomPanelView.m GomSettingsWindowController.m PowerSwitch.m \
    -o "$app/Contents/MacOS/gom"

cp ../bin/gom-run "$app/Contents/Resources/gom-run"
chmod 755 "$app/Contents/Resources/gom-run"
cp -R fr.lproj en.lproj ko.lproj "$app/Contents/Resources/"

icons="$tmp/gom.iconset"
mkdir "$icons"
clang -framework Foundation -framework CoreGraphics -framework ImageIO Icon.m -o "$tmp/icon"
for n in 16 32 128 256 512; do
    "$tmp/icon" "$n" "$icons/icon_${n}x${n}.png"
    "$tmp/icon" "$((2*n))" "$icons/icon_${n}x${n}@2x.png"
done
python3 -I icns.py "$icons" "$app/Contents/Resources/gom.icns"
chmod -R u+rwX,go+rX,go-w "$app"

identity=${GOM_SIGN_IDENTITY:-"-"}
if [ "$identity" = "-" ]; then
    codesign --force --options runtime --entitlements gom.entitlements --sign - "$app"
else
    codesign --force --timestamp --options runtime --sign "$identity" "$app/Contents/Resources/gom-run"
    codesign --force --timestamp --options runtime --entitlements gom.entitlements --sign "$identity" "$app"
fi
codesign --verify --deep --strict "$app"

if [ -e ../outputs/gom.app ]; then
    if [ "${GOM_OVERWRITE:-0}" = "1" ]; then
        rm -rf ../outputs/gom.app
    else
        echo "gom existe déjà (utilisez GOM_OVERWRITE=1 pour remplacer)"
        exit 1
    fi
fi
mv "$app" ../outputs/
