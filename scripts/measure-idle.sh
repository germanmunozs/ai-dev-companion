#!/bin/sh
# Measures NEO's idle CPU and memory on macOS (ANP-10). Developer tool; NEO itself never runs it.
#
# Start NEO first and leave it alone. The script finds the single running NEO process and its
# child processes (the live `ai-dev watch`), waits WARMUP seconds, then samples every INTERVAL
# seconds for DURATION seconds and writes:
#   OUT/samples.csv   one row per sample and process
#   OUT/summary.txt   averages and maxima, and whether they meet the goal (CPU < 1 %, memory < 150 MB)
#
# CPU % is CPU time used over wall time, where 100 % is one full core (Activity Monitor's scale).
# The average over the whole window is the figure compared with the goal. Memory is the physical
# footprint from `footprint` (Activity Monitor's "Memory" column), with RSS from `ps` alongside.
# Limitation: a child that starts and exits between two samples (a 30 s poll while live updates are
# off) is not counted; while live, the only child is the long-running `ai-dev watch`.
#
# Usage:
#   scripts/measure-idle.sh OUT [DURATION] [WARMUP] [INTERVAL]
# Defaults: DURATION 600, WARMUP 120, INTERVAL 10 (seconds). OUT must not exist yet.

set -eu

usage() {
	echo "usage: scripts/measure-idle.sh OUT [DURATION] [WARMUP] [INTERVAL]" >&2
	exit 2
}

die() {
	echo "measure-idle: $*" >&2
	exit 1
}

[ $# -ge 1 ] && [ $# -le 4 ] || usage
out="$1"
duration="${2:-600}"
warmup="${3:-120}"
interval="${4:-10}"
for n in "$duration" "$warmup" "$interval"; do
	case "$n" in '' | *[!0-9]*) usage ;; esac
done
[ "$interval" -gt 0 ] && [ "$duration" -ge "$interval" ] || usage
[ ! -e "$out" ] || die "$out already exists"

# The NEO process: exactly one.
pids="$(pgrep -x NEO || true)"
[ -n "$pids" ] || die "NEO is not running"
[ "$(printf '%s\n' "$pids" | wc -l | tr -d ' ')" = 1 ] || die "more than one NEO process: $pids"
neo="$pids"

# CPU time of a process in seconds (ps prints [[dd-]hh:]mm:ss.cc); empty if it is gone.
cpu_seconds() {
	ps -o time= -p "$1" 2>/dev/null | awk '
		NF {
			t = $1; days = 0
			if (index(t, "-")) { split(t, d, "-"); days = d[1]; t = d[2] }
			n = split(t, p, ":"); s = 0
			for (i = 1; i <= n; i++) s = s * 60 + p[i]
			printf "%.2f\n", s + days * 86400
		}'
}

# Resident set size in MB; empty if the process is gone.
rss_mb() {
	ps -o rss= -p "$1" 2>/dev/null | awk 'NF { printf "%.1f\n", $1 / 1024 }'
}

# Physical footprint in MB, from the first "Footprint:" line; empty if unreadable.
footprint_mb() {
	footprint -p "$1" 2>/dev/null | awk '
		/Footprint:/ {
			for (i = 1; i <= NF; i++) if ($i == "Footprint:") { v = $(i + 1); u = $(i + 2) }
			if (u == "KB") v /= 1024; else if (u == "GB") v *= 1024; else if (u == "B") v /= 1048576
			printf "%.1f\n", v; exit
		}'
}

# NEO and its current children.
processes() {
	echo "$neo"
	pgrep -P "$neo" || true
}

mkdir -p "$out"
{
	echo "date: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
	echo "machine: $(sysctl -n hw.model), $(sysctl -n machdep.cpu.brand_string), $(($(sysctl -n hw.memsize) / 1073741824)) GB"
	echo "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
	echo "NEO: pid $neo, $(ps -o comm= -p "$neo")"
	for p in $(pgrep -P "$neo" || true); do
		echo "child: pid $p, $(ps -o command= -p "$p")"
	done
	echo "duration ${duration} s, warmup ${warmup} s, interval ${interval} s"
} >"$out/summary.txt"

echo "measure-idle: NEO pid $neo; warming up for ${warmup} s" >&2
sleep "$warmup"
kill -0 "$neo" 2>/dev/null || die "NEO exited during the warmup"

echo "elapsed_s,pid,name,cpu_s,cpu_pct_interval,footprint_mb,rss_mb" >"$out/samples.csv"

# First reading: CPU time of each process at the start.
start_epoch="$(date +%s)"
state="$out/.state"
: >"$state"
for p in $(processes); do
	echo "$p $(cpu_seconds "$p")" >>"$state"
done
start_state="$out/.start"
cp "$state" "$start_state"

elapsed=0
while [ "$elapsed" -lt "$duration" ]; do
	sleep "$interval"
	elapsed=$(($(date +%s) - start_epoch))
	kill -0 "$neo" 2>/dev/null || die "NEO exited during the measurement"
	next="$out/.next"
	: >"$next"
	for p in $(processes); do
		cpu="$(cpu_seconds "$p")"
		[ -n "$cpu" ] || continue
		before="$(awk -v p="$p" '$1 == p { print $2 }' "$state")"
		pct="$(awk -v a="${before:-$cpu}" -v b="$cpu" -v i="$interval" 'BEGIN { printf "%.3f", (b - a) / i * 100 }')"
		name="$(ps -o comm= -p "$p" 2>/dev/null | awk -F/ '{ print $NF }')"
		echo "$elapsed,$p,$name,$cpu,$pct,$(footprint_mb "$p"),$(rss_mb "$p")" >>"$out/samples.csv"
		echo "$p $cpu" >>"$next"
		# A child first seen now starts its window here.
		grep -q "^$p " "$start_state" || echo "$p $cpu" >>"$start_state"
	done
	mv "$next" "$state"
done
end_epoch="$(date +%s)"
wall=$((end_epoch - start_epoch))

# Averages over the whole window and maxima, per process and for NEO plus its children.
awk -F, -v wall="$wall" -v neo="$neo" '
	FNR == NR { start[$1] = $2; next }
	FNR == 1 { next }
	{
		last[$2] = $4; name[$2] = $3
		if ($5 > maxpct[$2]) maxpct[$2] = $5
		if ($6 > maxfp[$2]) maxfp[$2] = $6
		if ($7 > maxrss[$2]) maxrss[$2] = $7
		t = $1; fp[t] += $6; rss[t] += $7
	}
	END {
		total = 0
		for (p in last) {
			avg = (last[p] - start[p]) / wall * 100; total += avg
			printf "%s pid %s: average CPU %.3f %%, max interval CPU %.3f %%, max footprint %.1f MB, max RSS %.1f MB\n", name[p], p, avg, maxpct[p], maxfp[p], maxrss[p]
		}
		for (t in fp) { if (fp[t] > tfp) tfp = fp[t]; if (rss[t] > trss) trss = rss[t] }
		printf "NEO with its children: average CPU %.3f %%, max footprint %.1f MB, max RSS %.1f MB (over %d s)\n", total, tfp, trss, wall
		printf "goal CPU < 1 %%: %s; goal memory < 150 MB (footprint): %s; (RSS): %s\n", (total < 1 ? "met" : "NOT met"), (tfp < 150 ? "met" : "NOT met"), (trss < 150 ? "met" : "NOT met")
	}
' FS=' ' "$start_state" FS=, "$out/samples.csv" >>"$out/summary.txt"
rm -f "$state" "$start_state"
cat "$out/summary.txt"
