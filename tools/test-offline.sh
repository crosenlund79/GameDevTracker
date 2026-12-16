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
unset GDT_SESSION_ID CLAUDE_ENV_FILE GDT_DISABLE GDT_PUBLISH GDT_KEY_URL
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
RQ() { db | jq '[.requests[] | select(startswith("GET") or contains("/comments"))] | length'; }
R1=$(RQ); sleep 5; settle
ok "heartbeats make no reads and touch no history" "$(RQ)" "$R1"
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
"${G[@]}" build -- sh -c 'exit 130'; ok "rc 130 passed through" $? 130; settle
ok "interrupted (130) is aborted" "$(rec A .last_result.result)" aborted
"${G[@]}" build -- sh -c 'exit 143'; settle
ok "killed (143) is aborted and keeps latest verified build" "$(rec A .last_result.result)/$(proj .latest_results.build.result)" aborted/succeeded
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

echo "-- project record is a recoverable cache of history (OI-1)"
API_I="$GDT_API_URL/repos/crosenlund79/GameDevTracker/issues"
derived() { events | jq -r --arg k "$1" '[.[] | select(.type=="result" and .result.kind==$k and (.result.result=="succeeded" or .result.result=="failed"))]
  | unique_by(.event_id) | max_by([.result.finished_at, .event_id]) | .event_id // "none"'; }
pissue() { db | jq -r '[.issues[] | select(any(.labels[]; .name=="gdt-project-record"))][0].number'; }
put_proj() { # replace the record's json (as a writer with stale data would); "" removes the json block
  jq -n --arg r "$1" '{body:("<!-- frogbox-gdt:project:v2 -->\n" + (if $r=="" then "" else "\n```json\n" + $r + "\n```\n" end))}' \
    | curl -s -X PATCH -H 'Content-Type: application/json' -d @- "$API_I/$(pissue)" >/dev/null; }
all_derived() { for k in build check test; do [ "$(proj .latest_results.$k.event_id)" = "$(derived $k)" ] && printf y || printf n; done; }
put_proj "$(proj . | jq -c '.latest_results.build=null | .updated_at=(now|todate)')"
ok "precondition: a concurrent writer dropped the build" "$(proj .latest_results.build)" null
hook R SessionStart '{source:"startup"}'; settle
ok "the next event of any type restores it" "$(proj .latest_results.build.event_id)" "$(derived build)"
L=(env XDG_STATE_HOME="$TMP/state2" LOCALAPPDATA="$TMP/state2" FROGBOX_MACHINE=laptop)
"${L[@]}" GDT_API_URL=http://127.0.0.1:9 "${G[@]}" result --kind test --result failed >/dev/null; sleep 2
"${G[@]}" result --kind test --result succeeded >/dev/null; settle; NEWER=$(proj .latest_results.test.event_id)
"${L[@]}" "${G[@]}" flush; settle
ok "a delayed older result reaches history" "$(events | jq '[.[]|select(.type=="result" and .machine=="laptop" and .result.kind=="test")]|length')" 1
ok "and never replaces the newer one" "$(proj .latest_results.test.event_id)/$(derived test)" "$NEWER/$NEWER"
db | jq '{body:([.comments[][] | select(.body | contains("frogbox-gdt:event:v2") and contains("\"type\":\"result\""))][-1].body)}' \
  | curl -s -X POST -H 'Content-Type: application/json' -d @- "$API_I/$(pissue)/comments" >/dev/null
for i in $(seq 150); do curl -s -X POST -d '{"body":"unrelated comment"}' "$API_I/$(pissue)/comments" >/dev/null; done
"${G[@]}" result --kind build --result succeeded >/dev/null; settle
ok "history now spans pages" "$(db | jq --arg n "$(pissue)" '.comments[$n] | length > 150')" true
put_proj ""; OUT=$("${G[@]}" reconcile)
ok "reconcile rebuilds a lost record from all pages, ignoring duplicates" "$OUT/$(all_derived)" "gdt: project record reconciled from history/yyy"
put_proj '{"schema":"frogbox.gdt.project/2","project_id":"p-offline01","project":"Offline Test","lifecycle":"active","latest_results":{"build":null,"check":null,"test":null},"gdt_version":"0.2.0"}'
hook R SessionEnd '{reason:"other"}'; settle
ok "a record without updated_at is rebuilt by the next event" "$(all_derived)" yyy

echo "-- lookup among several session issues (local publish cache lost)"
ok "precondition: several session issues" "$(db | jq '[.issues[] | select(.body|contains("frogbox-gdt:session:v2"))] | length > 2')" true
rm -f "$SD/sessions/A.pub.json"; hook A UserPromptSubmit; settle
ok "existing issue found and updated, no duplicate" "$(db | jq '[.issues[] | select((.body|contains("frogbox-gdt:session:v2")) and (.body|contains("\"session_id\":\"A\"")))] | length')/$(rec A .activity)" 1/working
hook A Stop; settle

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

echo "-- first sight outside SessionStart (the session that ran the installer)"
hook F Stop; settle; hook F UserPromptSubmit; settle
ok "first sight emits one session_started (first_seen)" "$(events | jq -r '[.[]|select(.type=="session_started" and .session_id=="F")|.source]|join(",")')" first_seen

echo "-- commission headline (encrypted for the Dev Center; never plaintext)"
K="$TMP/key"; mkdir -p "$K"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$K/priv.pem" 2>/dev/null && openssl pkey -in "$K/priv.pem" -pubout -out "$K/pub.pem"
python3 - "$K" <<'EOF'
import base64, json, re, subprocess, sys
d = sys.argv[1]
txt = subprocess.run(["openssl", "rsa", "-pubin", "-in", f"{d}/pub.pem", "-noout", "-text", "-modulus"], capture_output=True, text=True).stdout
n = int(re.search(r"^Modulus=([0-9A-F]+)$", txt, re.M).group(1), 16)
e = int(re.search(r"^Exponent: (\d+)", txt, re.M).group(1))
b64u = lambda i: base64.urlsafe_b64encode(i.to_bytes((i.bit_length() + 7) // 8, "big")).rstrip(b"=").decode()
key = {"schema": "frogbox.gdt.key/1", "kid": "test-k1", "alg": "RSA-OAEP-SHA1", "n": b64u(n), "e": b64u(e), "pem": open(f"{d}/pub.pem").read()}
json.dump(key, open(f"{d}/key.json", "w"))
json.dump(dict(key, alg="RSA-OAEP-256"), open(f"{d}/bad.json", "w"))
EOF
dec() { rec H .headline.ct | base64 -d | openssl pkeyutl -decrypt -inkey "$K/priv.pem" -pkeyopt rsa_padding_mode:oaep -pkeyopt rsa_oaep_md:sha1 2>/dev/null; }
HLC() { "${G[@]}" headline "$@"; echo "rc=$?"; }
export GDT_SESSION_ID=H
hook H SessionStart '{source:"startup"}'; settle; NE=$(events | jq length); SEQ=$(rec H .seq)
OUT=$(GDT_KEY_URL="file://$K/missing.json" HLC "M008 - Gunships and aerial combat"); settle
ok "no key: not reported, exit 0" "$OUT" "$(printf 'gdt: headline not reported: no encryption key available\nrc=0')"
ok "no key: record unchanged" "$(rec H .headline)/$(rec H .seq)" "null/$SEQ"
OUT=$(GDT_KEY_URL="file://$K/bad.json" HLC "M008 - Gunships and aerial combat"); settle
ok "wrong key algorithm rejected" "$OUT/$(rec H .headline)" "$(printf 'gdt: headline not reported: no encryption key available\nrc=0')/null"
export GDT_KEY_URL="file://$K/key.json"
OUT=$(HLC "M008 - Gunships and aerial combat"); settle
ok "headline set" "$OUT" "$(printf 'gdt: headline set (encrypted, key test-k1)\nrc=0')"
ok "published kid, seq bumped" "$(rec H .headline.kid)/$([ "$(rec H .seq)" -gt "$SEQ" ] && echo bumped)" test-k1/bumped
ok "ciphertext decrypts to the headline" "$(dec)" "M008 - Gunships and aerial combat"
ok "key cached locally" "$(jq -r '.key.kid + " " + (.fetched_at|type)' "$SD/headline-key.json")" "test-k1 string"
NA=$(printf '  M009 \342\200\224 Fl\303\274gel\tund \n  Drachen \360\237\220\211  ')
"${G[@]}" headline "$NA" >/dev/null; settle
ok "non-ASCII headline round-trips (cleaned)" "$(dec)" "$(printf 'M009 \342\200\224 Fl\303\274gel und Drachen \360\237\220\211')"
LONG="M010 - $(printf 'x%.0s' $(seq 120))"
"${G[@]}" headline "$LONG" >/dev/null; settle
ok "over-long headline truncated to 100 characters" "$(dec)" "${LONG:0:100}"
"${G[@]}" headline "$(printf '\342\200\224%.0s' $(seq 100))" >/dev/null; settle
ok "multi-byte headline cut to what the key can encrypt (71 x 3 bytes)" "$(dec | wc -c | tr -d ' ')" 213
ok "blank headline is a usage error, exit 0" "$(HLC " 	 " | tr '\n' ' ')" 'gdt: usage: headline "<commission id> - <title>" [--session ID] | headline --clear [--session ID] rc=0 '
ok "no session: not reported" "$(GDT_SESSION_ID= HLC "M008 - Gunships and aerial combat" | head -1)" "gdt: no known session (GDT_SESSION_ID or --session); headline not reported"
OUT=$(HLC --clear); settle
ok "headline cleared" "$OUT/$(rec H .headline)" "$(printf 'gdt: headline cleared\nrc=0')/null"
jq '.fetched_at="2020-01-01T00:00:00Z"' "$SD/headline-key.json" >"$TMP/k.tmp" && mv "$TMP/k.tmp" "$SD/headline-key.json"
OUT=$(GDT_KEY_URL="file://$K/missing.json" "${G[@]}" headline --session H "M008 - Gunships and aerial combat"); settle
ok "stale cached key used when the key URL fails" "$OUT/$(dec)" "gdt: headline set (encrypted, key test-k1)/M008 - Gunships and aerial combat"
ok "disabled: nothing reported" "$(GDT_DISABLE=1 "${G[@]}" headline --clear; settle; rec H .headline.kid)" test-k1
ok "headlines create no history events" "$(events | jq length)" "$NE"
ok "plaintext nowhere in the tracker" "$(db | jq -r tostring | grep -cE 'Gunships|Drachen|xxxxxxxxxx')" 0
ok "plaintext nowhere in local state or log" "$(grep -rlE 'Gunships|Drachen|xxxxxxxxxx' "$SD" | wc -l | tr -d ' ')" 0
hook H SessionEnd '{reason:"other"}'; settle; unset GDT_SESSION_ID GDT_KEY_URL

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
    for c in db["comments"][str(i["number"])]:
        if "frogbox-gdt:event:v2" in c["body"]: jsonschema.validate(blk(c["body"]), S["event"]); n += 1
print(f"  validated {n} records")
EOF
else echo "  (jsonschema not installed: schema check skipped)"; fi

echo "== $MODE: $PASS passed, $FAIL failed"
[ -f "$SD/gdt.log" ] && grep -ciE 'offline-dummy' "$SD/gdt.log" >/dev/null && { echo "  FAIL token found in log"; FAIL=$((FAIL+1)); }
exit $FAIL
