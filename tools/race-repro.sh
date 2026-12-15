#!/usr/bin/env bash
# Offline reproduction of outstanding issue OI-1 (docs/DESIGN.md section 12): two machines merging the project
# record at the same time. Uses tools/mock-github.py with GitHub-like latency; no network, no token.
#
#   bash tools/race-repro.sh [rounds] [latency-seconds] [sh|ps1|mixed]
#
# Each round, machine m1 records a build and machine m2 a check, at the same moment. Afterwards it compares
# the project record's latest_results with the latest results derived from permanent history (the event
# comments). Exit 1 if they disagree in any round (the race reproduced), else 0. 'mixed': m1 uses gdt.sh, m2 gdt.ps1.
set -u
ROUNDS=${1:-5}; LAT=${2:-0.5}; MODE=${3:-sh}
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
W=$(mktemp -d); PORT=$((20000 + RANDOM % 20000))
trap 'kill $MOCK 2>/dev/null; rm -rf "$W"' EXIT
python3 "$ROOT/tools/mock-github.py" $PORT o >/dev/null 2>&1 & MOCK=$!
for _ in $(seq 50); do curl -s "http://127.0.0.1:$PORT/_state" >/dev/null && break; sleep 0.1; done
curl -s -X POST -d "{\"latency\": $LAT}" "http://127.0.0.1:$PORT/_fault" >/dev/null
mkdir -p "$W/p/.claude/gdt"; cp "$ROOT/gdt/gdt.sh" "$ROOT/gdt/gdt.ps1" "$W/p/.claude/gdt/"
echo '{"schema":"frogbox.gdt.config/2","enabled":true,"public_name":"Race","project_id":"p-race000001","tracker_repo":"o/r","test":true}' >"$W/p/.claude/gdt/config.json"
export GDT_API_URL="http://127.0.0.1:$PORT"; unset FROGBOX_TRACKER_TOKEN GDT_SESSION_ID CLAUDE_CODE_REMOTE
db() { curl -s "http://127.0.0.1:$PORT/_state"; }
gdt() { local r=(bash .claude/gdt/gdt.sh)
  { [ "$MODE" = ps1 ] || { [ "$MODE" = mixed ] && [ "$1" = m2 ]; }; } && r=(pwsh -NoProfile -NonInteractive -File .claude/gdt/gdt.ps1)
  (cd "$W/p" && XDG_STATE_HOME="$W/$1" FROGBOX_MACHINE=$1 "${r[@]}" "${@:2}" >/dev/null 2>&1); }
idle() { [ -z "$(ls "$W"/m1/frogbox-gdt/v2/outbox/ "$W"/m2/frogbox-gdt/v2/outbox/ 2>/dev/null | grep json)" ] && ! ls -d "$W"/m?/frogbox-gdt/v2/publish.lock >/dev/null 2>&1; }

gdt m1 run --kind test -- true; for _ in $(seq 100); do idle && break; sleep 0.2; done   # create the project record first
lost=0
for r in $(seq "$ROUNDS"); do
  gdt m1 run --kind build -- true & a=$!; gdt m2 run --kind check -- false & b=$!; wait $a $b
  sleep 1; for _ in $(seq 150); do idle && break; sleep 0.2; done
  out=$(db | jq -r '
    def blk: capture("```json\n(?<j>[^`]*)\n```").j | fromjson;
    ([.issues[] | select(.body | contains("frogbox-gdt:project:v2"))][0]) as $p
    | ($p.body | blk | .latest_results) as $rec
    | [.comments[($p.number|tostring)][] | .body | blk | select(.type=="result" and (.result.result=="succeeded" or .result.result=="failed"))] as $ev
    | ["build","check"] | map(. as $k | ([$ev[] | select(.result.kind==$k)] | sort_by(.result.finished_at, .event_id) | last | .event_id) as $want
        | if ($rec[$k].event_id // "none") == $want then "ok" else "\($k):LOST" end) | join(" ")')
  case "$out" in *LOST*) lost=$((lost+1)) ;; esac
  echo "round $r: record vs history: $out"
done
echo "OI-1 ($MODE): project record disagreed with history in $lost of $ROUNDS rounds (latency ${LAT}s)"
[ "$lost" = 0 ]
