#!/bin/sh
# Measure GPU busy % (Intel i915 RC6 residency), average GPU clock and CPU % of a command.
# No root needed. RC6 busy % is not linear in load; compare runs against each other.
#   scripts/measure.sh SECONDS command [args...]
# Use SECONDS of idle with command "idle" for a baseline.
set -eu
secs=$1; shift
gt=$(ls -d /sys/class/drm/card*/gt/gt0 2>/dev/null | head -1)
[ -n "$gt" ] || { echo "no i915 gt sysfs found" >&2; exit 1; }
tck=$(getconf CLK_TCK)

pid=""
if [ "$1" != "idle" ]; then
    "$@" >/dev/null 2>&1 &
    pid=$!
fi
sleep 2   # warm-up

rc0=$(cat "$gt/rc6_residency_ms"); t0=$(date +%s%3N)
[ -n "$pid" ] && c0=$(awk '{print $14+$15}' /proc/$pid/stat)
# sample the GPU's actual frequency every 100 ms while waiting
fsum=0; n=0
end=$(( $(date +%s%3N) + secs * 1000 ))
while [ "$(date +%s%3N)" -lt "$end" ]; do
    fsum=$((fsum + $(cat "$gt/rps_act_freq_mhz"))); n=$((n + 1))
    sleep 0.1
done
rc1=$(cat "$gt/rc6_residency_ms"); t1=$(date +%s%3N)
[ -n "$pid" ] && c1=$(awk '{print $14+$15}' /proc/$pid/stat)

[ -n "$pid" ] && kill "$pid" 2>/dev/null && wait "$pid" 2>/dev/null || true

dt=$((t1 - t0))
gpu=$(awk "BEGIN{printf \"%.1f\", 100 - 100*($rc1-$rc0)/$dt}")
if [ -n "$pid" ]; then
    cpu=$(awk "BEGIN{printf \"%.1f\", 100*($c1-$c0)/$tck/($dt/1000)}")
else
    cpu="-"
fi
echo "gpu_busy=${gpu}% gpu_freq_avg=$((fsum / n))MHz cpu=${cpu}%"
