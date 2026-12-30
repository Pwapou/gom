#!/bin/sh
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sources="GomEngine.m GomPowerBackend.m GomRules.m GomPanelView.m GomSettingsWindowController.m PowerSwitch.m"

# shellcheck disable=SC2086
clang -Wall -Werror -fobjc-arc \
    -framework UniformTypeIdentifiers -framework QuartzCore -framework ServiceManagement \
    -framework Carbon -framework UserNotifications -framework Cocoa -framework IOKit \
    GomTests.m $sources -o "$tmp/test"
GOM_TEMP="$tmp" "$tmp/test"
echo "Engine & UI tests passed"

for src in gom.m $sources; do
    clang --analyze -Xanalyzer -analyzer-werror -Wall -Werror -fobjc-arc "$src" -o "$tmp/$(basename "$src").plist"
done
echo "Static analysis passed"

export HOME="$tmp"
../bin/gom-run --init >/dev/null
../bin/gom-run /usr/bin/true
test -f "$(find "$tmp/gom-jobs" -name true.gom -print -quit)"

# Verify stale orphan pruning while preserving fresh jobs.
stale_dir="$tmp/gom-jobs/job.stale001"
mkdir "$stale_dir"
touch -t 202001010000 "$stale_dir/old.gom"
touch -t 202001010000 "$stale_dir"
fresh_dir="$tmp/gom-jobs/job.fresh001"
mkdir "$fresh_dir"
touch "$fresh_dir/active.gom"
../bin/gom-run --init >/dev/null
test ! -e "$stale_dir"
test -f "$fresh_dir/active.gom"
echo "Job marker & orphan pruning passed"

for file in *.lproj/Localizable.strings; do
    plutil -lint "$file"
done

python3 -I - <<'PY'
import re, pathlib

def formats(lang):
    s = pathlib.Path(lang + '.lproj/Localizable.strings').read_text()
    pairs = re.findall(r'^"(.+)" = "(.+)";$', s, re.M)
    assert len(pairs) == len(s.splitlines()) == len(dict(pairs)), lang
    return {k: re.findall(r'%(?:[0-9]*l?d|@)', v) for k, v in pairs}

assert formats("fr") == formats("ko") == formats("en")
PY
echo "Localization checks passed"
