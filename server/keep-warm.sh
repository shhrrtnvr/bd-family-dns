#!/usr/bin/env bash
# Run by keep-warm.service (installed by deploy.sh when KEEP_WARM_LOAD is set).
# Each hour: 10 minutes of prime-number work at $1 percent, then 50 minutes
# off. Oracle calls an Always Free server idle when its CPU stays under 20% at
# the 95th percentile for 7 days; the burst keeps that percentile up.
#
# It stops itself once real use is enough: if the resolver and web server
# used at least 3 bursts' worth of CPU in the last hour, the burst is skipped.
# (A burst shows as ~43% in Oracle's metric for 10 minutes; spread evenly over
# an hour, 20% needs about 2.8 times that.) Skips and runs are logged.
set -uo pipefail
LOAD=${1:-40}
STATE=/var/lib/keep-warm; mkdir -p "$STATE"
self=/sys/fs/cgroup/system.slice/keep-warm.service/cpu.stat

usec() { awk '/^usage_usec/{print $2}' "$1" 2>/dev/null || echo 0; }
# CPU used so far by our containers; changes when they are recreated.
ours() {
  local t=0 id
  for id in $(docker ps -q --no-trunc --filter label=com.docker.compose.project=server); do
    t=$(( t + $(usec "/sys/fs/cgroup/system.slice/docker-$id.scope/cpu.stat") ))
  done
  echo "$t $(docker ps -q --no-trunc --filter label=com.docker.compose.project=server | sort | tr -d '\n' | md5sum | cut -c1-8)"
}

while :; do
  read -r used0 ids0 <<<"$(ours)"
  burst=$(cat "$STATE/burst_usec" 2>/dev/null || echo 0)
  prev=$(cat "$STATE/hour_usec" 2>/dev/null || echo -1)
  if (( burst > 0 && prev >= 3 * burst )); then
    echo "skipped: real use last hour $((prev / 1000000)) CPU-s >= 3 x burst $((burst / 1000000)) CPU-s"
    sleep 10m
  else
    b0=$(usec "$self")
    /usr/bin/stress-ng --cpu 2 --cpu-method prime --cpu-load "$LOAD" --timeout 10m --quiet
    echo $(( $(usec "$self") - b0 )) > "$STATE/burst_usec"
    echo "burst done: $(( $(cat "$STATE/burst_usec") / 1000000 )) CPU-s; real use last hour $(( prev < 0 ? 0 : prev / 1000000 )) CPU-s"
  fi
  sleep 50m
  read -r used1 ids1 <<<"$(ours)"
  # Unknown if the containers were recreated during the hour: burst to be safe.
  if [[ $ids0 == "$ids1" ]]; then echo $(( used1 - used0 )) > "$STATE/hour_usec"; else echo -1 > "$STATE/hour_usec"; fi
done
