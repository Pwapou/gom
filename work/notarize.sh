#!/bin/sh
# Notarize and staple outputs/gom.app (packaged into gom.zip) and outputs/gom.dmg.
# Requires a Developer ID signed build and either:
#   - GOM_NOTARY_PROFILE (xcrun notarytool keychain profile), or
#   - APPLE_ID, APPLE_TEAM_ID, APPLE_APP_PASSWORD, or
#   - NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER_ID.
set -eu
cd "$(dirname "$0")/.."

submit_notary() {
    target="$1"
    if [ -n "${GOM_NOTARY_PROFILE:-}" ]; then
        xcrun notarytool submit "$target" --keychain-profile "$GOM_NOTARY_PROFILE" --wait
    elif [ -n "${NOTARY_KEY_PATH:-}" ] && [ -n "${NOTARY_KEY_ID:-}" ] && [ -n "${NOTARY_ISSUER_ID:-}" ]; then
        xcrun notarytool submit "$target" --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID" --wait
    elif [ -n "${APPLE_ID:-}" ] && [ -n "${APPLE_TEAM_ID:-}" ] && [ -n "${APPLE_APP_PASSWORD:-}" ]; then
        xcrun notarytool submit "$target" --apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" --password "$APPLE_APP_PASSWORD" --wait
    else
        echo "Identifiants notarytool manquants (GOM_NOTARY_PROFILE, NOTARY_KEY_*, ou APPLE_ID/APPLE_TEAM_ID/APPLE_APP_PASSWORD)." >&2
        exit 2
    fi
}

tmp=$(mktemp -d outputs/.notary.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT

# 1. Notarize & staple gom.app, then rebuild gom.zip from the stapled app.
ditto -c -k --keepParent --norsrc outputs/gom.app "$tmp/gom-app.zip"
submit_notary "$tmp/gom-app.zip"
xcrun stapler staple outputs/gom.app
rm -f outputs/gom.zip
ditto -c -k --keepParent --norsrc outputs/gom.app outputs/gom.zip

# 2. Notarize & staple gom.dmg if present.
if [ -f outputs/gom.dmg ]; then
    submit_notary outputs/gom.dmg
    xcrun stapler staple outputs/gom.dmg
fi
