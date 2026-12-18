#!/bin/bash
# Builds OpenArena for LG webOS TVs (ioquake3 engine + OpenArena 0.8.8 data)
# and packages it as an .ipk.
#
# Usage: scripts/build.sh            (work dir: ./work, output: ./dist)
# Needs: git, curl, cmake, make, python3, unzip, node + npm (for ares-package).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$ROOT/work}
DIST=${DIST:-$ROOT/dist}
JOBS=${JOBS:-$(nproc)}

# ---- pinned versions ------------------------------------------------------
IOQ3_REPO=https://github.com/ioquake/ioq3
IOQ3_REF=2d3151f65e23f5959020ba030d68db546b6729f5      # main, 2026-12-15
OA_URL=https://downloads.sourceforge.net/project/oarena/openarena-0.8.8.zip
OA_MD5=9f353d96d7889c377349d692c3905e5b
SDK_TAG=2026.11-webos
SDK_URL=https://github.com/openlgtv/buildroot-nc4/releases/download/$SDK_TAG/arm-webos-linux-gnueabi_sdk-buildroot-x86_64.tar.gz
# ---------------------------------------------------------------------------

mkdir -p "$WORK/src" "$DIST"
fetch() { # repo ref dir
  if [ ! -d "$3/.git" ]; then
    git init -q "$3"
    git -C "$3" remote add origin "$1"
  fi
  git -C "$3" fetch -q --depth 1 origin "$2"
  git -C "$3" checkout -q -f FETCH_HEAD
  git -C "$3" clean -fdq
}

echo "==> webOS SDK ($SDK_TAG)"
SDK=$WORK/arm-webos-linux-gnueabi_sdk-buildroot
if [ ! -x "$SDK/bin/arm-webos-linux-gnueabi-gcc" ]; then
  curl -fL -o "$WORK/sdk.tar.gz" "$SDK_URL"
  tar xzf "$WORK/sdk.tar.gz" -C "$WORK"
  rm -f "$WORK/sdk.tar.gz"
  "$SDK/relocate-sdk.sh"
fi

echo "==> OpenArena 0.8.8 data"
OA=$WORK/openarena-0.8.8
if [ ! -f "$OA/baseoa/pak0.pk3" ]; then
  [ -f "$WORK/openarena-0.8.8.zip" ] || curl -fL -o "$WORK/openarena-0.8.8.zip" "$OA_URL"
  echo "$OA_MD5  $WORK/openarena-0.8.8.zip" | md5sum -c -
  rm -rf "$OA" && mkdir -p "$WORK/oa-unpack"
  unzip -q -o "$WORK/openarena-0.8.8.zip" -d "$WORK/oa-unpack"
  mv "$WORK/oa-unpack/openarena-0.8.8" "$OA"
  rm -rf "$WORK/oa-unpack"
fi

echo "==> ioquake3 sources"
fetch "$IOQ3_REPO" "$IOQ3_REF" "$WORK/src/ioq3"
git -C "$WORK/src/ioq3" apply "$ROOT/patches/ioq3-webos.patch"

echo "==> build for armv7 (softfp)"
BUILD=$WORK/build-arm
cmake -S "$WORK/src/ioq3" -B "$BUILD" \
  -DCMAKE_TOOLCHAIN_FILE="$ROOT/cmake/webos-toolchain.cmake" -DWEBOS_SDK="$SDK" \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_FLAGS="-DWEBOS_TV" \
  -DBUILD_SERVER=OFF -DBUILD_RENDERER_GL1=OFF \
  -DBUILD_GAME_LIBRARIES=OFF -DBUILD_GAME_QVMS=OFF \
  -DUSE_OPENAL=OFF -DUSE_VOIP=OFF -DUSE_MUMBLE=OFF -DUSE_CODEC_OPUS=OFF >/dev/null
cmake --build "$BUILD" -j"$JOBS"

echo "==> package"
"$ROOT/scripts/make-ipk.sh" "$BUILD/Release" "$OA" "$ROOT/webos" "$SDK" "$DIST" "$WORK/src/ioq3"
