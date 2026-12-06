#!/bin/sh
# Print one sha256 over the shader sources and scripts/build-shaders.sh (so a
# change of qsb flags counts too). build-shaders.sh stores it in
# package/contents/shaders/SOURCES.sha256; CI recomputes it to catch shaders
# that were edited but not rebuilt.
set -eu
cd "$(dirname "$0")/.."
for f in scripts/build-shaders.sh shaders/*.frag shaders/*.vert; do
    [ -e "$f" ] || continue
    printf '%s\n' "$f"
    cat "$f"
done | sha256sum | cut -d' ' -f1
