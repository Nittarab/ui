#!/usr/bin/env bash
# Interval-sampled aggregate RSS (KB) of the process tree rooted at a command.
#
# Usage: mem-sample.sh OUT_FILE [--] CMD [ARGS...]
#   - runs CMD in the background
#   - while CMD is alive, samples `ps -eo pid,ppid,rss` every INTERVAL seconds
#     and sums VmRSS over CMD and all its descendants (single ps snapshot,
#     ancestor walk done in awk)
#   - writes the observed peak (KB) to OUT_FILE
#   - exits with CMD's exit status
#
# NOTE: this is an interval-sampled aggregate RSS estimate, NOT a true
# whole-tree high-water mark. Shared pages are counted per-process (RSS does
# not dedupe), so the aggregate over-counts shared mappings; it is comparable
# across arms because both arms use the same method. The interval is 100ms,
# so sub-100ms peaks can be under-estimated.

set -u

INTERVAL="${MEM_SAMPLE_INTERVAL:-0.1}"

if [ "$#" -lt 1 ]; then
  echo "usage: mem-sample.sh OUT_FILE [--] CMD [ARGS...]" >&2
  exit 2
fi

OUT="$1"; shift
if [ "${1:-}" = "--" ]; then shift; fi

"$@" &
ROOT=$!

peak=0
samples=0

while kill -0 "$ROOT" 2>/dev/null; do
  total=$(ps -eo pid=,ppid=,rss= 2>/dev/null | awk -v root="$ROOT" '
    {
      r[$1] = $3
      p[$1] = $2
    }
    END {
      d[root] = 1
      changed = 1
      while (changed) {
        changed = 0
        for (pid in r) {
          if (!(pid in d) && (p[pid] in d)) {
            d[pid] = 1
            changed = 1
          }
        }
      }
      s = 0
      for (pid in d) s += r[pid]
      printf "%d", s
    }
  ')
  if [ -n "$total" ] && [ "$total" -gt "$peak" ] 2>/dev/null; then
    peak=$total
  fi
  samples=$((samples + 1))
  sleep "$INTERVAL"
done

wait "$ROOT"
rc=$?

printf '%s\n' "$peak" > "$OUT"
printf 'samples=%s\n' "$samples" > "$OUT.samples"

exit "$rc"
