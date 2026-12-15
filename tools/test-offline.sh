#!/usr/bin/env bash
# Offline regression tests for the GDT reporters against tools/mock-github.py. No network, no token.
#   bash tools/test-offline.sh          # tests gdt.sh
#   bash tools/test-offline.sh ps1      # tests gdt.ps1 (needs pwsh)
# Covers the review's confirmed defects (D1, D3-D7, D11) and the M002 history/recovery rules.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MODE=${1:-sh}
TMP=$(mktemp -d); PORT=$((20000 + RANDOM % 20000))
python3 "$ROOT/tools/mock-github.py" "$PORT" crosenlund79 3 & MOCK=$!
trap 'kill $MOCK 2>/dev/null; pkill -f "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT
export NO_PROXY="127.0.0.1,${NO_PROXY:-}" no_proxy="127.0.0.1,${no_proxy:-}"
export GDT_API_URL="http://127.0.0.1:$PORT" GDT_HTTP_TIMEOUT=2 GDT_HEARTBEAT_SECONDS=2
export FROGBOX_TRACKER_TOKEN=offline-dummy FROGBOX_MACHINE="Shadow PC" XDG_STATE_HOME="$TMP/state" LOCALAPPDATA="$TMP/state"
unset GDT_SESSION_ID CLAUDE_ENV_FILE GDT_DISABLE GDT_PUBLISH
mkdir -p "$TMP/repo/.claude/gdt"; cp "$ROOT/gdt/gdt.sh" "$ROOT/gdt/gdt.ps1" "$TMP/repo/.claude/gdt/"
CFG="$TMP/repo/.claude/gdt/config.json"
echo '{"enabled":true,"project_id":"p-offline01","public_name":"Offline Test","tracker_repo":"crosenlund79/GameDevTracker","test":true}' >"$CFG"
echo '{"gdt_version":"0.2.0","source_commit":"0123456789abcdef0123456789abcdef01234567"}' >"$TMP/repo/.claude/gdt/install.json"
if [ "$MODE" = ps1 ]; then G=(pwsh -NoProfile -NonInteractive -File "$TMP/repo/.claude/gdt/gdt.ps1"); SD="$TMP/state/frogbox-gdt/v2"
else G=(bash "$TMP/repo/.claude/gdt/gdt.sh"); SD="$TMP/state/frogbox-gdt/v2"; fi
for _ in $(seq 50); do curl -s "$GDT_API_URL/_state" >/dev/null && break; sleep 0.1; done
FAIL=0; PASS=0
ok() { if [ "$2" = "$3" ]; then PASS=$((PASS+1)); echo "  PASS $1"; else FAIL=$((FAIL+1)); echo "  FAIL $1 (got '$2', want '$3')"; fi; }
hook() { jq -nc --arg sid "$1" --arg e "$2" "{session_id:\$sid,hook_event_name:\$e,cwd:\"x\"} + ${3:-{\}}" | "${G[@]}" hook "$2"; }
settle() { for _ in $(seq 150); do
    if [ -z "$(ls "$SD/outbox" 2>/dev/null)" ] && [ ! -d "$SD/publish.lock" ] && ! pending_sessions; then sleep 0.3; [ -z "$(ls "$SD/outbox" 2>/dev/null)" ] && return 0; fi
    sleep 0.2; done; echo "  (settle timeout)"; return 1; }
pending_sessions() { local f p; for f in "$SD"/sessions/*.json; do case $f in *.pub.json) continue;; esac; [ -f "$f" ] || continue
    p="${f%.json}.pub.json"; [ "$(jq .seq "$f")" -gt "$(jq '.seq // 0' "$p" 2>/dev/null || echo 0)" ] && return 0; done; return 1; }
db() { curl -s "$GDT_API_URL/_state"; }
fault() { curl -s -X POST -H 'Content-Type: application/json' -d "$1" "$GDT_API_URL/_fault" >/dev/null; }
rec() { # session-id jq -> field of the published session record
  db | jq -r --arg sid "$1" '[.issues[] | select((.body|contains("frogbox-gdt:session:v2")) and (.body|test("\"session_id\":\"" + $sid + "\"")))][0].body' | awk '/^```json$/{f=1;next} /^```$/{if(f)exit} f' | jq -r "$2"; }
issue() { db | jq -r --arg sid "$1" "[.issues[] | select((.body|contains(\"frogbox-gdt:session:v2\")) and (.body|test(\"\\\"session_id\\\":\\\"\" + \$sid + \"\\\"\")))][0] | $2"; }
proj() { db | jq -r '[.issues[] | select(any(.labels[]; .name=="gdt-project-record"))][0].body' | awk '/^```json$/{f=1;next} /^```$/{if(f)exit} f' | jq -r "$1"; }
events() { db | jq -c '[.comments[][] | .body | capture("```json\n(?<j>[^`]*)\n```").j | fromjson]'; }

echo "== reporter: $MODE"
echo "-- opt-out and config (D11)"
echo '{"enabled":false,"project_id":"p-offline01","public_name":"Offline Test"}' >"$CFG.off"; cp "$CFG" "$CFG.on"; cp "$CFG.off" "$CFG"
hook off1 SessionStart '{source:"startup"}'; "${G[@]}" run -- sh -c 'exit 5'; ok "opt-out run passes exit code" $? 5
ok "opt-out writes nothing" "$(ls "$SD/sessions" 2>/dev/null | wc -l | tr -d ' ')" 0
echo '{"project_name":"Folder Name"}' >"$CFG"; hook off2 SessionStart '{source:"startup"}'
ok "v1/incomplete config never defaults a public name" "$(db | jq '.issues|length')" 0
cp "$CFG.on" "$CFG"

echo "-- session start, project record, history"
hook A SessionStart '{source:"startup"}'; settle
ok "session issue open, idle" "$(issue A .state)/$(rec A .activity)" open/idle
ok "schema id" "$(rec A .schema)" frogbox.gdt.session/2
ok "machine normalised" "$(rec A .machine)" shadow
ok "source commit published" "$(rec A .gdt_commit)" 0123456789abcdef0123456789abcdef01234567
ok "project record created once" "$(db | jq '[.issues[]|select(any(.labels[];.name=="gdt-project-record"))]|length')" 1
ok "test label on records" "$(issue A '[.labels[].name]|index("gdt-test")!=null')" true
ok "session_started event" "$(events | jq -r '[.[]|select(.type=="session_started")]|length')" 1

echo "-- heartbeat (no history records)"
hook A UserPromptSubmit '{prompt:"secret prompt text"}'; settle; HB1=$(rec A .last_heartbeat); N1=$(events | jq length)
sleep 5; settle
ok "heartbeat advanced" "$([ "$(rec A .last_heartbeat)" != "$HB1" ] && echo yes)" yes
ok "heartbeat created no event" "$(events | jq length)" "$N1"
ok "prompt never published" "$(db | jq -r 'tostring|contains("secret prompt")')" false

echo "-- attribution (D1)"
hook B SessionStart '{source:"startup"}'; hook B UserPromptSubmit; settle
"${G[@]}" result --kind check --result succeeded >/dev/null; settle
ok "no identity: event has session_id null" "$(events | jq -r '[.[]|select(.type=="result")][-1].session_id')" null
ok "no identity: session A untouched" "$(rec A .last_result)" null
ok "no identity: session B untouched" "$(rec B .last_result)" null
GDT_SESSION_ID=B "${G[@]}" result --kind check --result failed >/dev/null; settle
ok "explicit identity attributes to B only" "$(rec B .last_result.result)/$(rec A .last_result)" failed/null

echo "-- results: build/check/test, not_run, dry runs (D3)"
export GDT_SESSION_ID=A
"${G[@]}" build -- sh -c 'exit 0'; ok "rc 0 passed through" $? 0; settle
ok "build succeeded" "$(rec A .last_result.kind)/$(rec A .last_result.result)" build/succeeded
ok "project latest build" "$(proj .latest_results.build.result)" succeeded
"${G[@]}" build -- sh -c 'exit 3'; ok "rc 3 passed through" $? 3; settle
ok "exit 3 is not_run" "$(rec A .last_result.result)" not_run
ok "not_run keeps latest verified build" "$(proj .latest_results.build.result)" succeeded
"${G[@]}" run --kind build --dry-run -- sh -c 'exit 0'; settle
ok "--dry-run is dry_run" "$(rec A .last_result.result)" dry_run
"${G[@]}" build -- sh -c 'exit 0' -DryRun; settle
ok "-DryRun argument detected" "$(rec A .last_result.result)" dry_run
ok "dry runs never become a successful build record" "$(events | jq '[.[]|select(.type=="result" and .result.kind=="build" and .result.result=="succeeded")]|length')" 1
"${G[@]}" test -- sh -c 'exit 7'; ok "rc 7 passed through" $? 7; settle
ok "test failed" "$(proj .latest_results.test.result)/$(proj .latest_results.build.result)" failed/succeeded
ok "check latest from earlier" "$(proj .latest_results.check.result)" failed

echo "-- lifecycle (D4, D5, D6)"
hook A UserPromptSubmit; ( "${G[@]}" build -- sleep 4 >/dev/null & ); sleep 1.5; settle
ok "operation running" "$(rec A .operation.kind)" build
hook A Stop; settle
ok "Stop keeps the running build (D4)" "$(rec A .activity)/$(rec A .operation.kind)" idle/build
sleep 4; settle
ok "build end clears operation" "$(rec A .operation)/$(rec A .last_result.result)" null/succeeded
hook A PostToolUse '{tool_name:"Bash"}'; settle
ok "late PostToolUse after Stop stays idle (D5)" "$(rec A .activity)" idle
hook A UserPromptSubmit; hook A Interrupt '{reason:"stop"}'; settle
ok "Interrupt keeps issue open (D6)" "$(rec A .activity)/$(issue A .state)" interrupted/open
hook A UserPromptSubmit; hook A PreToolUse '{tool_name:"AskUserQuestion"}'; settle
ok "waiting_for_input" "$(rec A .activity)" waiting_for_input
hook A PostToolUse '{tool_name:"AskUserQuestion",agent_id:"sub1"}'; settle
ok "subagent tool does not resume" "$(rec A .activity)" waiting_for_input
hook A PostToolUseFailure '{tool_name:"AskUserQuestion"}'; settle
ok "PostToolUseFailure resumes" "$(rec A .activity)" working
hook A StopFailure '{error:"api"}'; settle
ok "StopFailure -> idle" "$(rec A .activity)" idle

echo "-- aborted operation"
hook A UserPromptSubmit
"${G[@]}" build -- sleep 30 >/dev/null 2>&1 & BP=$!; sleep 2; settle
pkill -9 -f "sleep 30" 2>/dev/null; kill -9 $BP 2>/dev/null; pkill -9 -f "$TMP/repo/.claude/gdt/gdt.* build" 2>/dev/null; sleep 4; settle
ok "killed wrapper becomes aborted" "$(rec A .operation)/$(rec A .last_result.result)" null/aborted
ok "aborted keeps latest verified" "$(proj .latest_results.build.result)" succeeded

echo "-- commission"
"${G[@]}" commission completed --ref M002 >/dev/null; settle
ok "commission event with ref" "$(events | jq -r '[.[]|select(.type=="commission_completed")][-1].ref')" M002
ok "completed_at set" "$(rec A '.completed_at != null')" true
GDT_SESSION_ID= "${G[@]}" commission completed >/dev/null; settle
ok "no identity: commission not recorded" "$(events | jq '[.[]|select(.type=="commission_completed")]|length')" 1

echo "-- network interruption and dedup"
fault '{"mode":"down"}'
"${G[@]}" result --kind build --result failed >/dev/null; hook A UserPromptSubmit; sleep 2
ok "outbox keeps event while offline" "$(ls "$SD/outbox" | wc -l | tr -d ' ')" 1
fault '{"mode":null}'; hook A Stop; settle
ok "delivered after recovery" "$(proj .latest_results.build.result)" failed
fault '{"mode":"timeout","count":1,"match":"/comments"}'
"${G[@]}" result --kind check --result succeeded >/dev/null; sleep 4; fault '{"mode":null}'; hook A UserPromptSubmit; settle
ok "uncertain comment not duplicated" "$(events | jq '[.[].event_id]|length == (unique|length)')" true
ok "uncertain event delivered once" "$(events | jq '[.[]|select(.type=="result" and .result.kind=="check" and .result.result=="succeeded" and .session_id=="A")]|length')" 1
ok "uncertain write was re-checked, not re-sent" "$(grep -c 'already posted' "$SD/gdt.log" 2>/dev/null | tr -d ' ')" 1

echo "-- session end"
hook A SessionEnd '{reason:"prompt_input_exit"}'; settle
ok "ended and closed" "$(rec A .activity)/$(issue A .state)" ended/closed
ok "session_ended event" "$(events | jq -r '[.[]|select(.type=="session_ended")][-1].reason')" prompt_input_exit
hook A SessionStart '{source:"resume"}'; settle
ok "resume reopens" "$(rec A .activity)/$(issue A .state)" idle/open
hook B SessionEnd '{reason:"other"}'; hook A SessionEnd '{reason:"logout"}'; settle

if [ "$MODE" = sh ]; then
  echo "-- Windows dispatch (simulated Git Bash)"
  FB="$TMP/fakebin"; mkdir -p "$FB"
  printf '#!/bin/sh\necho MINGW64_NT-10.0\n' >"$FB/uname"
  printf '#!/bin/sh\necho "C:\\x\\gdt.ps1"\n' >"$FB/cygpath"
  printf '#!/bin/sh\nprintf "%%s|" "$@" >"%s/ps-args"; cat >"%s/ps-stdin"\n' "$TMP" "$TMP" >"$FB/powershell.exe"
  chmod +x "$FB"/*
  echo '{"session_id":"W"}' | PATH="$FB:$PATH" bash "$TMP/repo/.claude/gdt/gdt.sh" hook Stop
  ok "MINGW hands over to gdt.ps1 with args" "$(cat "$TMP/ps-args")" '-NoProfile|-NonInteractive|-ExecutionPolicy|Bypass|-File|C:\x\gdt.ps1|hook|Stop|'
  ok "hook stdin passed through" "$(cat "$TMP/ps-stdin")" '{"session_id":"W"}'
fi

echo "-- schema check"
if python3 -c 'import jsonschema' 2>/dev/null; then
  db >"$TMP/db.json"
  python3 - "$ROOT/schema" "$TMP/db.json" <<'EOF'; ok "all published records validate" $? 0
import json, re, sys, jsonschema
sd, db = sys.argv[1], json.load(open(sys.argv[2]))
S = {k: json.load(open(f"{sd}/{k}.v2.schema.json")) for k in ("session", "event", "project")}
def blk(b): return json.loads(re.search(r"```json\n(.*?)\n```", b, re.S).group(1))
n = 0
for i in db["issues"].values():
    kind = "project" if "frogbox-gdt:project:v2" in i["body"] else "session"
    jsonschema.validate(blk(i["body"]), S[kind]); n += 1
    for c in db["comments"][str(i["number"])]: jsonschema.validate(blk(c["body"]), S["event"]); n += 1
print(f"  validated {n} records")
EOF
else echo "  (jsonschema not installed: schema check skipped)"; fi

echo "== $MODE: $PASS passed, $FAIL failed"
[ -f "$SD/gdt.log" ] && grep -ciE 'offline-dummy' "$SD/gdt.log" >/dev/null && { echo "  FAIL token found in log"; FAIL=$((FAIL+1)); }
exit $FAIL
