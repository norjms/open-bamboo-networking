#!/bin/sh
# Builds the OpenPrintHQ engine camera bundle: the networking plugin and
# libBambuSource, plus plugin_runner (mints the cloud camera URL) and
# tutk_probe (reads the video), into OUT/{lib,bin}. Run inside a Debian
# container that matches the engine image (python:3.13-slim-trixie).
#   packaging/engine/build-bundle.sh OUT
set -eu
OUT=$1
SRC=$(cd "$(dirname "$0")/../.." && pwd)
VER=${OBN_VERSION:-02.08.04.99}
ABI=0x$(echo "$VER" | cut -d. -f1-3 | tr -d .)
JOBS=$(nproc)
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
  build-essential cmake pkg-config git ca-certificates \
  uthash-dev libcurl4-openssl-dev libssl-dev zlib1g-dev libminizip-dev nlohmann-json3-dev >/dev/null
git config --global --add safe.directory "$SRC" 2>/dev/null || true
B=$(mktemp -d)
cmake -S "$SRC" -B "$B/obn" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$B/stage" \
  -DOBN_VERSION="$VER" -DOBN_CLIENT_TYPE=bambu_studio -DOBN_BUILD_TESTS=OFF -DOBN_PATCH_CLIENT_CONF=OFF >/dev/null
cmake --build "$B/obn" -j"$JOBS" >/dev/null
cmake --install "$B/obn" >/dev/null
cmake -S "$SRC/tools/plugin_runner" -B "$B/pr" -DCMAKE_BUILD_TYPE=Release -DOBN_ABI_VERSION_HEX="$ABI" >/dev/null
cmake --build "$B/pr" -j"$JOBS" >/dev/null
cmake -S "$SRC/tools/tutk_probe" -B "$B/tp" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$B/tp" -j"$JOBS" >/dev/null
mkdir -p "$OUT/lib" "$OUT/bin"
find "$B/stage" -name '*.so' | sed "s#$B/stage/##"
cp "$(find "$B/stage" -name 'libBambuSource.so' | head -1)" "$OUT/lib/"
cp "$(find "$B/stage" -name 'libbambu_networking*.so' | head -1)" "$OUT/lib/libbambu_networking.so"
L=$(find "$B/stage" -name 'liblive555.so' | head -1); [ -n "$L" ] && cp "$L" "$OUT/lib/"
cp "$B/pr/plugin_runner" "$B/tp/tutk_probe" "$OUT/bin/"
strip "$OUT"/bin/* "$OUT"/lib/*.so
echo "$VER $(git -C "$SRC" rev-parse --short HEAD 2>/dev/null || echo unknown)" > "$OUT/VERSION"
ls -la "$OUT/lib" "$OUT/bin"
