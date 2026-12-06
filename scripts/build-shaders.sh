#!/bin/sh
# Compile GLSL sources in shaders/ to .qsb files in package/contents/shaders/.
# Release builds must use the oldest supported Qt's qsb (see docs/RELEASE.md §2).
set -eu
cd "$(dirname "$0")/.."

QSB="${QSB:-$(command -v qsb || echo /usr/lib/qt6/bin/qsb)}"
OUT=package/contents/shaders
mkdir -p "$OUT"

for src in shaders/*.frag shaders/*.vert; do
    [ -e "$src" ] || continue
    name=$(basename "$src")
    "$QSB" --glsl "300 es,150,330" -o "$OUT/$name.qsb" "$src"
    echo "built $OUT/$name.qsb"
done
