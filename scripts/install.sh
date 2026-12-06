#!/bin/sh
# Build shaders and install (or upgrade) the wallpaper package for the current user.
#   scripts/install.sh            install/upgrade only
#   scripts/install.sh --restart  also restart plasmashell to reload the QML
set -eu
cd "$(dirname "$0")/.."

ID=$(python3 -I -c 'import json,sys; print(json.load(open("package/metadata.json"))["KPlugin"]["Id"])')

scripts/build-shaders.sh
if kpackagetool6 -t Plasma/Wallpaper -l 2>/dev/null | grep -qx "$ID"; then
    kpackagetool6 -t Plasma/Wallpaper -u package
else
    kpackagetool6 -t Plasma/Wallpaper -i package
fi

if [ "${1:-}" = "--restart" ]; then
    systemctl --user restart plasma-plasmashell
fi
