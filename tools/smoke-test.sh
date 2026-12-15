#!/usr/bin/env bash
# LIVE end-to-end smoke test of gdt.sh (protocol v2) against the real tracker, test project "Tracker Test".
# Creates one session issue (closed at the end) and, the first time, the test project record (label gdt-test).
# Auth: FROGBOX_TRACKER_TOKEN, or in Claude Code on the web the session's GitHub proxy (best effort).
#   bash tools/smoke-test.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO=crosenlund79/GameDevTracker
if [ -z "${FROGBOX_TRACKER_TOKEN:-}" ] && [ "${CLAUDE_CODE_REMOTE:-}" != true ]; then echo "FROGBOX_TRACKER_TOKEN is not set"; exit 1; fi
export FROGBOX_MACHINE="${FROGBOX_MACHINE:-SmokeTest}" GDT_HEARTBEAT_SECONDS=6
unset GDT_API_URL GDT_PUBLISH GDT_DISABLE CLAUDE_ENV_FILE
TMP=$(mktemp -d); trap 'pkill -f "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT
mkdir -p "$TMP/gdt"; cp "$ROOT/gdt/gdt.sh" "$TMP/gdt/"
echo '{"enabled":true,"project_id":"p-tracker-test","public_name":"Tracker Test","tracker_repo":"crosenlund79/GameDevTracker","test":true}' >"$TMP/gdt/config.json"
jq -n --arg c "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null)" '{gdt_version:"smoke", source_commit:$c}' >"$TMP/gdt/install.json"
export XDG_STATE_HOME="$TMP/state"; SD="$TMP/state/frogbox-gdt/v2"
G="$TMP/gdt/gdt.sh"; SID="smoke-sh-$(date -u +%Y%m%d%H%M%S)"; export GDT_SESSION_ID=$SID
FAIL=0
hook() { jq -nc --arg sid "$SID" --arg e "$1" "{session_id:\$sid,hook_event_name:\$e} + ${2:-{\}}" | bash "$G" hook "$1"; }
settle() { for _ in $(seq 120); do
    if [ -z "$(ls "$SD/outbox" 2>/dev/null)" ] && [ "$(jq -r '.seq // 0' "$SD/sessions/$SID.pub.json" 2>/dev/null || echo 0)" -ge "$(jq -r .seq "$SD/sessions/$SID.json")" ] && [ ! -d "$SD/publish.lock" ]; then
      N=$(jq -r .issue "$SD/sessions/$SID.pub.json"); P=$(jq -r .issue "$SD/projects/p-tracker-test.json"); return 0; fi
    sleep 0.5; done; echo "  timeout waiting for publish (see log below)"; FAIL=$((FAIL+1)); return 1; }
get() { curl -sS -H 'User-Agent: gdt-smoke' -H 'Accept: application/vnd.github+json' "https://api.github.com/repos/$REPO/$1"; }
blk() { jq -r '.body // ""' | awk '/^```json$/{f=1;next} /^```$/{if(f)exit} f'; }
rec() { get "issues/$N" >"$TMP/i.json"; blk <"$TMP/i.json" >"$TMP/r.json"; }
check() { if [ "$2" = "$3" ]; then echo "  PASS $1"; else echo "  FAIL $1 (got '$2', want '$3')"; FAIL=$((FAIL+1)); fi; }
r() { jq -r "$1" "$TMP/r.json"; }

echo "Smoke test session $SID"
hook SessionStart '{source:"startup"}'; settle; rec
echo "Session issue #$N, project record #$P"
check idle "$(r .activity)" idle
check schema "$(r .schema)" frogbox.gdt.session/2
check owner "$(jq -r .user.login "$TMP/i.json")" crosenlund79
check test-label "$(jq -r '[.labels[].name]|index("gdt-test")!=null' "$TMP/i.json")" true
hook UserPromptSubmit '{prompt:"secret prompt text"}'; settle; rec; HB1=$(r .last_heartbeat)
check working "$(r .activity)" working
check prompt-not-published "$(jq -r '.body|contains("secret prompt")' "$TMP/i.json")" false
sleep 9; settle; rec
check heartbeat-advanced "$([ "$(r .last_heartbeat)" != "$HB1" ] && echo yes)" yes
hook Notification '{notification_type:"permission_prompt"}'; settle; rec; check waiting "$(r .activity)" waiting_for_input
hook Interrupt '{reason:"stop"}'; settle; rec; check interrupted-stays-open "$(r .activity)/$(jq -r .state "$TMP/i.json")" interrupted/open
bash "$G" build -- true; check rc0 $? 0; settle; rec; check build-succeeded "$(r .last_result.result)" succeeded
bash "$G" build -- sh -c 'exit 3'; check rc3 $? 3; settle; rec; check exit3-not-run "$(r .last_result.result)" not_run
bash "$G" build --dry-run -- true; settle; rec; check dry-run "$(r .last_result.result)" dry_run
get "issues/$P" | blk >"$TMP/p.json"
check project-latest-build "$(jq -r .latest_results.build.result "$TMP/p.json")/$(jq -r .latest_results.build.session_id "$TMP/p.json")" "succeeded/$SID"
hook UserPromptSubmit; hook Stop; settle; rec; check stop-idle "$(r .activity)" idle
bash "$G" commission completed >/dev/null; settle; rec; check completed_at "$(r '.completed_at != null')" true
hook SessionEnd '{reason:"prompt_input_exit"}'; settle; rec
check ended-closed "$(r .activity)/$(jq -r .state "$TMP/i.json")" ended/closed
get "issues/$P/comments?per_page=100&since=$(date -u -d '-15 minutes' +%Y-%m-%dT%H:%M:%SZ)" >"$TMP/c.json"
jq -c --arg sid "$SID" '[.[] | .body | capture("```json\n(?<j>[^`]*)\n```").j | fromjson | select(.session_id==$sid)]' "$TMP/c.json" >"$TMP/ev.json"
check events "$(jq -r '[.[].type]|join(",")' "$TMP/ev.json")" "session_started,result,result,result,commission_completed,session_ended"
check event-ids-unique "$(jq '[.[].event_id]|length == (unique|length)' "$TMP/ev.json")" true
echo "--- gdt.log ---"; tail -n 8 "$SD/gdt.log" 2>/dev/null
[ $FAIL -eq 0 ] && echo "SMOKE TEST PASSED" || echo "SMOKE TEST FAILED ($FAIL)"
exit $FAIL
