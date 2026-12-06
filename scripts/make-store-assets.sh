#!/bin/sh
# Regenerate the KDE Store / README images in docs/images/store/:
#   hero.png, storm.png, bigflakes.png (1600x900), preview.gif (960x540, 6 s),
#   icon.png (512x512). All use the CC0 demo background, no third-party art.
# Needs qml6 (or qml), ffmpeg and ImageMagick (magick).
set -eu
cd "$(dirname "$0")/.."

QML="${QML:-$(command -v qml6 || command -v qml)}"
OUT=docs/images/store
BG="$PWD/docs/images/demo-background.svg"
TMP=build/store-frames
mkdir -p "$OUT"

shot() {  # name, extra harness args...
    name=$1; shift
    "$QML" dev/harness.qml -- image="$BG" w=1600 h=900 seconds=4 shot="$PWD/$OUT/$name.png" "$@" >/dev/null 2>&1
    echo "$OUT/$name.png"
}
shot hero
shot storm density=500 size=22 wind=-70 gust=60
shot bigflakes density=90 size=40 spread=85 sway=45

rm -rf "$TMP"; mkdir -p "$TMP"
"$QML" dev/harness.qml -- image="$BG" w=960 h=540 record="$PWD/$TMP" frames=120 rate=30 size=16 density=180 >/dev/null 2>&1
ffmpeg -v error -y -framerate 30 -i "$TMP/frame_%04d.png" \
    -vf "fps=20,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
    -loop 0 "$OUT/preview.gif"
echo "$OUT/preview.gif"

# Icon: flake1 on a rounded night-blue tile
magick -size 512x512 xc:none -fill '#14284a' -draw 'roundrectangle 16,16 495,495 96,96' \
    \( -background none -density 600 package/contents/images/flake1.svg -resize 340x340 \) \
    -gravity center -composite "$OUT/icon.png"
echo "$OUT/icon.png"
