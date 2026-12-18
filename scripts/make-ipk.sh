#!/bin/bash
# make-ipk.sh <engine build dir> <openarena-0.8.8 dir> <webos meta dir> <sdk dir> <out dir> <ioq3 src dir>
# Stages the app folder and packs it with LG's own packager (ares-package),
# so the .ipk has the layout webOS' installer verifies
# (usr/palm/packages/<id>/packageinfo.json, webOS control fields, ar format).
set -euo pipefail
BUILD=$1; OA=$2; META=$3; SDK=$4; OUT=$5; SRC=$6
ROOT=$(cd "$(dirname "$0")/.." && pwd)
ARES_VERSION=${ARES_VERSION:-3.2.6}
ARES_DIR=${ARES_DIR:-${WORK:-$ROOT/work}/ares}

APPID=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["id"])' "$META/appinfo.json")
VER=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$META/appinfo.json")

if [ ! -x "$ARES_DIR/node_modules/.bin/ares-package" ]; then
  mkdir -p "$ARES_DIR"
  (cd "$ARES_DIR" && npm init -y >/dev/null && npm install --no-audit --no-fund "@webos-tools/cli@$ARES_VERSION" >/dev/null)
fi

STAGE=${STAGE_DIR:-$(mktemp -d)}
trap 'rm -rf "$STAGE"' EXIT
APPDIR=$STAGE/$APPID
rm -rf "$APPDIR"
mkdir -p "$APPDIR/baseoa" "$APPDIR/missionpack"

STRIP=$SDK/bin/arm-webos-linux-gnueabi-strip
"$STRIP" -o "$APPDIR/openarena" "$BUILD/ioquake3"
"$STRIP" -o "$APPDIR/renderer_opengl2.so" "$BUILD/renderer_opengl2.so"
chmod 755 "$APPDIR/openarena"
cp "$META/appinfo.json" "$META/icon.png" "$META/largeIcon.png" "$APPDIR/"

# OpenArena 0.8.8 game data, unchanged (pure servers check these files)
cp "$OA"/baseoa/*.pk3 "$APPDIR/baseoa/"
cp "$OA"/missionpack/*.pk3 "$APPDIR/missionpack/"
cp "$META/webos.cfg" "$APPDIR/baseoa/"

# licenses: engine (GPLv2), game data (GPLv2, sources at openarena.ws), this port
L=$APPDIR/licenses
mkdir -p "$L"
cp "$SRC/COPYING.txt" "$L/COPYING-ioquake3-GPL-2.0.txt"
cp "$OA/COPYING" "$L/COPYING-OpenArena-GPL-2.0.txt"
cp "$OA/README" "$L/README-OpenArena-0.8.8.txt"
cp "$OA/readme_088.txt" "$L/README-OpenArena-0.8.8-patch.txt"
cp "$ROOT/LICENSE" "$L/LICENSE-openarena-webos.txt"
cp "$ROOT/THIRD_PARTY.md" "$L/THIRD_PARTY.md"
for f in "$L"/*; do [ -s "$f" ] || { echo "ERROR: empty license file $f" >&2; exit 1; }; done

mkdir -p "$OUT"
IPK=$OUT/${APPID}_${VER}_arm.ipk
rm -f "$IPK"
"$ARES_DIR/node_modules/.bin/ares-package" --no-minify -o "$OUT" "$APPDIR"
test -f "$IPK"

# sanity checks on what the installer will see
python3 - "$IPK" "$APPID" <<'PY'
import sys, tarfile, io, os
ipk, appid = sys.argv[1], sys.argv[2]
with open(ipk, 'rb') as f:
    assert f.read(8) == b'!<arch>\n', 'not an ar archive'
    members = {}
    while True:
        h = f.read(60)
        if len(h) < 60:
            break
        name = h[:16].decode().strip().rstrip('/'); size = int(h[48:58])
        members[name] = (f.tell(), size)
        f.seek(size + (size & 1), 1)
    assert list(members) == ['debian-binary', 'control.tar.gz', 'data.tar.gz'], members.keys()
    def member(n):
        off, size = members[n]; f.seek(off); return f.read(size)
    ctrl = tarfile.open(fileobj=io.BytesIO(member('control.tar.gz'))).extractfile('control').read().decode()
    assert 'webOS-Package-Format-Version' in ctrl, ctrl
    names = tarfile.open(fileobj=io.BytesIO(member('data.tar.gz'))).getnames()
app = f'usr/palm/applications/{appid}/'
for need in (f'usr/palm/packages/{appid}/packageinfo.json', app + 'appinfo.json', app + 'openarena',
             app + 'renderer_opengl2.so', app + 'baseoa/pak0.pk3', app + 'baseoa/pak6-patch088.pk3',
             app + 'baseoa/webos.cfg', app + 'missionpack/mp-pak0.pk3',
             app + 'licenses/COPYING-ioquake3-GPL-2.0.txt', app + 'licenses/COPYING-OpenArena-GPL-2.0.txt'):
    assert need in names, need
print('ipk ok:', len(names), 'entries,', os.path.getsize(ipk) // (1024 * 1024), 'MB')
PY
ls -la "$IPK"
