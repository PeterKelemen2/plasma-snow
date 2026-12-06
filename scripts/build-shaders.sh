#!/bin/sh
# Compile GLSL sources in shaders/ to .qsb files in package/contents/shaders/.
#
# --qsbversion 65 writes the Qt 6.5 file format, which every Qt >= 6.5 can read
# (our minimum is Qt 6.6). A newer qsb would otherwise write a format that older
# Qt versions refuse to load.
#
# Also writes package/contents/shaders/SOURCES.sha256; CI uses it to check that
# the committed .qsb files were rebuilt after the last shader source change.
#
# If qsb is not installed, the committed .qsb files are kept (so install.sh still
# works on systems without qt6-shadertools).
set -eu
cd "$(dirname "$0")/.."

QSB="${QSB:-$(command -v qsb || echo /usr/lib/qt6/bin/qsb)}"
OUT=package/contents/shaders

if [ ! -x "$QSB" ]; then
    echo "qsb not found (install qt6-shadertools); keeping the committed shaders in $OUT" >&2
    exit 0
fi

mkdir -p "$OUT"
for src in shaders/*.frag shaders/*.vert; do
    [ -e "$src" ] || continue
    name=$(basename "$src")
    "$QSB" --qsbversion 65 --glsl "300 es,150,330" -o "$OUT/$name.qsb" "$src"
    echo "built $OUT/$name.qsb"
done

scripts/shader-sources-hash.sh > "$OUT/SOURCES.sha256"
