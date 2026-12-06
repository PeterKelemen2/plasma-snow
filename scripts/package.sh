#!/bin/sh
# Build the installable package archive: build/plasmasnow-<version>.tar.gz
#   scripts/package.sh [version]     (default: Version from package/metadata.json)
# The archive contains one top-level folder named after the plugin ID, which is
# what kpackagetool6 and the KDE Store "Get New…" dialog expect.
set -eu
cd "$(dirname "$0")/.."

ID=$(python3 -I -c 'import json; print(json.load(open("package/metadata.json"))["KPlugin"]["Id"])')
VERSION="${1:-$(python3 -I -c 'import json; print(json.load(open("package/metadata.json"))["KPlugin"]["Version"])')}"

STAGE=build/stage
rm -rf "$STAGE"
mkdir -p "$STAGE/$ID"
cp -r package/. "$STAGE/$ID/"
cp -r LICENSES "$STAGE/$ID/"

python3 -I - "$STAGE/$ID/metadata.json" "$VERSION" <<'EOF'
import json, sys
path, version = sys.argv[1], sys.argv[2]
meta = json.load(open(path))
meta["KPlugin"]["Version"] = version
with open(path, "w") as f:
    json.dump(meta, f, indent=4, ensure_ascii=False)
    f.write("\n")
EOF

ARCHIVE="build/plasmasnow-$VERSION.tar.gz"
# Reproducible archive: fixed owner, mtime and file order.
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime='2020-01-01 00:00Z' \
    -C "$STAGE" -cf - "$ID" | gzip -n -9 > "$ARCHIVE"
(cd build && sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256")
echo "$ARCHIVE"
