#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d outputs/.disk.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/stage"
ditto outputs/gom.app "$tmp/stage/gom.app"
ln -s /Applications "$tmp/stage/Applications"
hdiutil makehybrid -hfs -hfs-volume-name "gom" -o "$tmp/base.dmg" "$tmp/stage"
python3 -I - "$tmp" <<'PY'
import sys
from pathlib import Path
p=Path(sys.argv[1])/"base.dmg"
b=bytearray(p.read_bytes())
root=p.parent/"stage"/"gom.app"
offsets={}
for file in [root,*root.rglob("*")]:
 name=file.name.encode("utf-16-be")
 key=(len(name)//2).to_bytes(2,"big")+name
 i=b.index(key,offsets.get(key,0))+len(key)
 offsets[key]=i
 assert int.from_bytes(b[i:i+2],"big") in (1,2),file
 # Clear the default Finder icon coordinates of each item inside the bundle.
 pos=i+58
 assert b[pos:pos+4] in (bytes(4),b'\xff'*4),file
 b[pos:pos+4]=bytes(4)
p.write_bytes(b)
PY
hdiutil convert "$tmp/base.dmg" -format UDZO -o outputs/gom.dmg
hdiutil verify outputs/gom.dmg
