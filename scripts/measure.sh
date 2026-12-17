#!/bin/sh
# Measure GPU busy %, average GPU clock and CPU % of a command. No root needed.
#   scripts/measure.sh SECONDS command [args...]
# Use SECONDS of idle with command "idle" for a baseline.
#
# GPU busy % is Intel i915 RC6 residency (not linear in load), or on NVIDIA the
# nvidia-smi utilization (share of time the GPU ran any work). The two don't
# compare with each other; compare runs on the same machine.
set -eu
secs=$1; shift
. "$(dirname "$0")/gpu-sample.sh"
trap 'rm -f "$GPU_SAMPLES"; [ -z "$GPU_SAMPLER_PID" ] || kill "$GPU_SAMPLER_PID" 2>/dev/null' EXIT
[ "$GPU_KIND" != none ] || { echo "no Intel (i915) or NVIDIA GPU found" >&2; exit 1; }
tck=$(getconf CLK_TCK)

pid=""
if [ "$1" != "idle" ]; then
    "$@" >/dev/null 2>&1 &
    pid=$!
fi
sleep 2   # warm-up

rc0=0; rc1=0
[ "$GPU_KIND" = intel ] && rc0=$(cat "$GPU_GT/rc6_residency_ms")
t0=$(date +%s%3N)
[ -n "$pid" ] && c0=$(awk '{print $14+$15}' /proc/$pid/stat)
gpu_sample_start
sleep "$secs"
gpu_sample_stop
[ "$GPU_KIND" = intel ] && rc1=$(cat "$GPU_GT/rc6_residency_ms")
t1=$(date +%s%3N)
[ -n "$pid" ] && c1=$(awk '{print $14+$15}' /proc/$pid/stat)

[ -n "$pid" ] && kill "$pid" 2>/dev/null && wait "$pid" 2>/dev/null || true

dt=$((t1 - t0))
if [ "$GPU_KIND" = intel ]; then
    gpu=$(awk "BEGIN{printf \"%.1f\", 100 - 100*($rc1-$rc0)/$dt}")
else
    gpu=$GPU_UTIL
fi
if [ -n "$pid" ]; then
    cpu=$(awk "BEGIN{printf \"%.1f\", 100*($c1-$c0)/$tck/($dt/1000)}")
else
    cpu="-"
fi
echo "gpu_busy=${gpu}% gpu_freq_avg=${GPU_FREQ}MHz cpu=${cpu}%"
