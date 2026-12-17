# Shared by frame-time.sh and measure.sh (source it, don't run it): find the GPU and
# sample its clock (and, on NVIDIA, its utilization) every 100 ms in the background.
# No root needed.
#
#   . scripts/gpu-sample.sh
#   gpu_sample_start      # sets GPU_KIND = intel | nvidia | none
#   ...                   # the work to measure
#   gpu_sample_stop       # sets GPU_FREQ (MHz, average) and GPU_UTIL (%, NVIDIA only)
#
# Intel: the i915 sysfs (rps_act_freq_mhz). NVIDIA: nvidia-smi, which needs the
# proprietary driver.

GPU_GT=$(ls -d /sys/class/drm/card*/gt/gt0 2>/dev/null | head -1)
if [ -n "$GPU_GT" ]; then
    GPU_KIND=intel
elif command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then
    GPU_KIND=nvidia
else
    GPU_KIND=none
fi

GPU_SAMPLES=$(mktemp)
GPU_SAMPLER_PID=""

gpu_sample_start() {
    : > "$GPU_SAMPLES"
    case $GPU_KIND in
    intel)
        ( while :; do echo "$(cat "$GPU_GT/rps_act_freq_mhz"), 0"; sleep 0.1; done ) >> "$GPU_SAMPLES" &
        GPU_SAMPLER_PID=$! ;;
    nvidia)
        nvidia-smi -i 0 --query-gpu=clocks.gr,utilization.gpu --format=csv,noheader,nounits \
            -lms 100 >> "$GPU_SAMPLES" 2>/dev/null &
        GPU_SAMPLER_PID=$! ;;
    esac
}

gpu_sample_stop() {
    if [ -n "$GPU_SAMPLER_PID" ]; then
        kill "$GPU_SAMPLER_PID" 2>/dev/null && wait "$GPU_SAMPLER_PID" 2>/dev/null || true
        GPU_SAMPLER_PID=""
    fi
    set -- $(awk -F', *' '$1 ~ /^[0-9]+$/ { f += $1; u += $2; n++ }
        END { if (n) printf "%d %.1f", f / n, u / n; else print "0 0" }' "$GPU_SAMPLES")
    GPU_FREQ=$1; GPU_UTIL=$2
    rm -f "$GPU_SAMPLES"
}
