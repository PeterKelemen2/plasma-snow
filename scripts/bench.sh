#!/bin/bash
# Run the standard performance configurations (docs/PERFORMANCE.md) against one or
# more copies of dev/harness.qml, interleaved, and print median [min-max] per
# configuration. Each run is measured twice: GPU time per frame (frame-time.sh) and
# GPU busy / clock / CPU (measure.sh, without the timing log that costs CPU).
#
#   scripts/bench.sh [-r ROUNDS] [-s SECONDS] [-c "cfg1;cfg2;..."] HARNESS.qml...
#
# To compare with an older release:
#   git worktree add /tmp/snow-v0.1.1 v0.1.1
#   scripts/bench.sh /tmp/snow-v0.1.1/dev/harness.qml dev/harness.qml
# "idle" is measured once per round (no harness running).
set -eu
cd "$(dirname "$0")/.."
rounds=3; secs=8
cfgs="density=0 redraw=1;density=0;fps=20;fps=30;fps=60;fps=0;density=600 size=32;image=$PWD/docs/images/demo-background.svg;fullscreen=1"
while getopts "r:s:c:" o; do
    case $o in r) rounds=$OPTARG ;; s) secs=$OPTARG ;; c) cfgs=$OPTARG ;; *) exit 2 ;; esac
done
shift $((OPTIND - 1))
[ $# -ge 1 ] || { echo "usage: $0 [-r N] [-s S] [-c 'cfg;cfg'] harness.qml..." >&2; exit 2; }
IFS=';' read -r -a cfg <<< "$cfgs"
out=$(mktemp)

for r in $(seq "$rounds"); do
    m=$(scripts/measure.sh "$secs" idle)
    echo "idle|-|$r|-|-|$m" | tee -a "$out"
    for c in "${cfg[@]}"; do
        for h in "$@"; do
            # shellcheck disable=SC2086  # $c is a list of key=value arguments
            f=$(scripts/frame-time.sh "$secs" qml6 "$h" -- $c || true)
            # shellcheck disable=SC2086
            m=$(scripts/measure.sh "$secs" qml6 "$h" -- $c)
            echo "$h|$c|$r|$f|$m" | tee -a "$out"
        done
    done
done

echo
echo "== median [min-max] over $rounds rounds"
python3 - "$out" <<'EOF'
import re, statistics as st, sys
data = {}
order = []
for line in open(sys.argv[1]):
    h, c, r, ft, ms = line.rstrip("\n").split("|", 4)
    key = (c, h)
    if key not in data:
        data[key] = {}
        order.append(key)
    for name, val in re.findall(r"(\w+)=([0-9.]+)", ft):
        data[key].setdefault("ft_" + name, []).append(float(val))
    for name, val in re.findall(r"(\w+)=([0-9.]+)", ms):
        data[key].setdefault(name, []).append(float(val))
    m = re.search(r"\((\d+\.\d)/s\)", ft)
    if m:
        data[key].setdefault("fps", []).append(float(m.group(1)))

def f(xs, fmt):
    if not xs:
        return "-"
    return (fmt + " [" + fmt + "-" + fmt + "]") % (st.median(xs), min(xs), max(xs))

print("| config | harness | GPU ms/frame | GPU Mcycles/frame | fps | GPU busy % | GPU MHz | CPU % |")
print("|---|---|---|---|---|---|---|---|")
for c, h in order:
    d = data[(c, h)]
    print("| %s | %s | %s | %s | %s | %s | %s | %s |" % (
        c, h, f(d.get("ft_p50", []), "%.2f"), f(d.get("ft_gpu_mcyc", []), "%.2f"), f(d.get("fps", []), "%.1f"),
        f(d.get("gpu_busy", []), "%.1f"), f(d.get("gpu_freq_avg", []), "%.0f"), f(d.get("cpu", []), "%.1f")))
EOF
rm -f "$out"
