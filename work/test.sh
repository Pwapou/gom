#!/bin/sh
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
clang -Wall -Werror -DGOM_TEST -fobjc-arc -framework UniformTypeIdentifiers -framework QuartzCore -framework ServiceManagement -framework Carbon -framework UserNotifications -framework Cocoa -framework IOKit gom.m -o "$tmp/test"
GOM_TEMP="$tmp" "$tmp/test"
echo "Power tests passed"
clang --analyze -fobjc-arc gom.m -o "$tmp/report.plist"
export HOME="$tmp"
../bin/gom-run --init >/dev/null
../bin/gom-run /usr/bin/true
test -f "$(find "$tmp/gom-jobs" -name true.gom -print -quit)"
echo "Job marker passed"
for file in *.lproj/Localizable.strings;do plutil -lint "$file";done
python3 -I - <<'PY'
import re,pathlib,collections
def formats(lang):
    s=pathlib.Path(lang+'.lproj/Localizable.strings').read_text()
    pairs=re.findall(r'^"(.+)" = "(.+)";$',s,re.M)
    assert len(pairs)==len(s.splitlines())==len(dict(pairs))
    return {k:re.findall(r'%(?:[0-9]*l?d|@)',v) for k,v in pairs}
assert formats("fr")==formats("ko")==formats("en")
PY
