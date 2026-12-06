#!/bin/sh
# Render the snow scene for a few seconds with the committed shaders, then check
# the screenshot and the log. Used by CI (under xvfb-run); also works locally.
#   scripts/smoke-test.sh [qml binary]
set -eu
cd "$(dirname "$0")/.."

QML="${1:-$(command -v qml || command -v qml6 || echo /usr/lib/qt6/bin/qml)}"
OUT="${SMOKE_OUT:-build/smoke}"
mkdir -p "$OUT"

echo "Qt: $("$QML" --version 2>&1 | head -1)"
QT_FORCE_STDERR_LOGGING=1 timeout 60 "$QML" dev/harness.qml -- seconds=5 shot="$PWD/$OUT/shot.png" \
    > "$OUT/log.txt" 2>&1 || { echo "harness failed:"; cat "$OUT/log.txt"; exit 1; }
cat "$OUT/log.txt"

# Shader, image and QML errors that don't stop the harness but break the wallpaper.
if grep -iE "QShader|shader.*(fail|error|invalid)|Failed to (de)?serialize|Error decoding|Cannot open|is not a type|ReferenceError|TypeError" "$OUT/log.txt"; then
    echo "FAIL: errors in the log (see above)" >&2
    exit 1
fi
grep -q "RESULT avg_fps" "$OUT/log.txt" || { echo "FAIL: harness did not finish" >&2; exit 1; }

python3 -I scripts/check-render.py "$OUT/shot.png"
