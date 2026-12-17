#!/bin/sh
# Measure the GPU time of each frame of a Qt Quick program (QRhi GPU timestamps),
# plus the average GPU clock while it runs. No root needed.
#   scripts/frame-time.sh SECONDS command [args...]
# Example:
#   scripts/frame-time.sh 10 qml6 dev/harness.qml -- fps=30
#
# Qt measures each frame with GPU timestamp queries (QSG_RHI_PROFILE=1) and logs it
# (QSG_RENDER_TIMING=1). The GPU time is measured at whatever clock the GPU runs at,
# so the script also reports the average clock and "gpu_mcyc" = time x clock, which
# compares runs even when the clock differs. The logging costs CPU, so measure CPU %
# with scripts/measure.sh instead.
#
# On NVIDIA, Qt logs GPU frame times only with its Vulkan backend (with OpenGL the
# log has none), so the script uses Vulkan there unless QSG_RHI_BACKEND is set.
set -eu
secs=$1; shift
. "$(dirname "$0")/gpu-sample.sh"
log=$(mktemp)
trap 'rm -f "$log" "$GPU_SAMPLES"; [ -z "$GPU_SAMPLER_PID" ] || kill "$GPU_SAMPLER_PID" 2>/dev/null' EXIT
if [ "$GPU_KIND" = nvidia ] && [ -z "${QSG_RHI_BACKEND:-}" ]; then
    export QSG_RHI_BACKEND=vulkan
fi

QT_FORCE_STDERR_LOGGING=1 QSG_RHI_PROFILE=1 QSG_RENDER_TIMING=1 "$@" >"$log" 2>&1 &
pid=$!
sleep 2   # warm-up
skip=$(grep -c "GPU frame time" "$log" || true)
gpu_sample_start
sleep "$secs"
gpu_sample_stop
kill "$pid" 2>/dev/null && wait "$pid" 2>/dev/null || true
freq=$GPU_FREQ

grep -o "GPU frame time was [0-9.]*" "$log" | tail -n +"$((skip + 1))" | awk '{print $5}' | sort -n |
awk -v f="$freq" -v s="$secs" '
    { a[NR] = $1 }
    END {
        if (NR == 0) { print "no GPU frame times in the log (Qt < 6.6 or no timestamp support?)"; exit 1 }
        p50 = a[int((NR + 1) * 0.5)]; p10 = a[int((NR - 1) * 0.1) + 1]; p90 = a[int((NR - 1) * 0.9) + 1]
        printf "frames=%d (%.1f/s) gpu_ms p50=%.3f p10=%.3f p90=%.3f gpu_freq_avg=%dMHz gpu_mcyc=%.2f\n",
               NR, NR / s, p50, p10, p90, f, p50 * f / 1000
    }'
