#!/bin/sh
# Measures build/Statbar.app with the popover closed: CPU time, wakeups, footprint, and disk writes.
# Usage: scripts/measure-idle.sh [seconds per run, default 300] [runs, default 2]
# It starts its own copy of the app and quits it at the end. It keeps the display on until then.
set -eu
seconds=${1:-300}
runs=${2:-2}
root=$(cd "$(dirname "$0")/.." && pwd)
binary="$root/build/Statbar.app/Contents/MacOS/Statbar"
[ -x "$binary" ] || { echo "Run scripts/build-app.sh first." >&2; exit 1; }
if pgrep -xq Statbar; then echo "Quit Statbar first." >&2; exit 1; fi

work=$(mktemp -d)
pid=
trap 'if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || true; fi; rm -rf "$work"' EXIT
trap 'exit 1' INT TERM
cc -O2 -framework CoreGraphics -framework CoreFoundation -o "$work/proc-usage" "$root/scripts/proc-usage.c"

open -n "$root/build/Statbar.app"
sleep 2
pid=$(pgrep -xn Statbar)
caffeinate -d -w "$pid" &
echo "Bundle: $(du -sk "$root/build/Statbar.app" | cut -f1) KB. Warm-up: 60 s. Load average:$(uptime | sed 's/.*averages*://')"
sleep 60

run=1
while [ "$run" -le "$runs" ]; do
	before=$("$work/proc-usage" "$pid")
	started=$(date +%s)
	sleep "$seconds"
	after=$("$work/proc-usage" "$pid")
	elapsed=$(($(date +%s) - started))
	echo "$before $after $elapsed" | awk -v run="$run" '{
		printf "Run %d: %d s, CPU %.1f ms = %.4f%% of one core (limit 0.1%%), ", run, $11, $6 - $1, ($6 - $1) / $11 / 10
		printf "wakeups %d idle and %d interrupt (%.2f per s), ", $7 - $2, $8 - $3, ($7 - $2 + $8 - $3) / $11
		printf "footprint %.1f MB (limit 15 MB), disk writes %d bytes\n", $9 / 1048576, $10 - $5
	}'
	run=$((run + 1))
done
