#!/usr/bin/env bash
# Real end-to-end smoke test of gdt.sh (Linux / Claude Code web) against GitHub, project "Tracker Test".
# Verifies every status through the PUBLIC unauthenticated API and closes the test issue at the end.
#   FROGBOX_TRACKER_TOKEN=... bash tools/smoke-test.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -n "${FROGBOX_TRACKER_TOKEN:-}" ] || { echo "FROGBOX_TRACKER_TOKEN is not set"; exit 1; }
export FROGBOX_MACHINE="${FROGBOX_MACHINE:-SmokeTest}" GDT_HEARTBEAT_SECONDS=6
TMP=$(mktemp -d); mkdir -p "$TMP/gdt"; cp "$ROOT/gdt/gdt.sh" "$TMP/gdt/"
echo '{"project_name":"Tracker Test","tracker_repo":"crosenlund79/GameDevTracker"}' >"$TMP/gdt/config.json"
export XDG_STATE_HOME="$TMP/state"; SD="$TMP/state/frogbox-gdt/sessions"
G="$TMP/gdt/gdt.sh"; REPO=crosenlund79/GameDevTracker
SID="smoke-sh-$(date -u +%Y%m%d%H%M%S)"; export GDT_SESSION_ID=$SID
FAIL=0
hook() { jq -nc --arg sid "$SID" --arg e "$1" "{session_id:\$sid,hook_event_name:\$e} + ${2:-{\}}" | bash "$G" hook "$1"; }
waitpub() { for _ in $(seq 60); do
    [ "$(jq -r '.seq // 0' "$SD/$SID.pub.json" 2>/dev/null)" -ge "$(jq -r .seq "$SD/$SID.json" 2>/dev/null || echo 1)" ] 2>/dev/null && { N=$(jq -r .issue "$SD/$SID.pub.json"); return 0; }
    sleep 0.5; done; echo "timeout waiting for publish"; return 1; }
pget() { curl -sS -H 'User-Agent: gdt-smoke' "https://api.github.com/repos/$REPO/issues/$N" >"$TMP/i.json"   # unauthenticated
  sed -n '/^```json$/,/^```$/p' <<<"$(jq -r .body "$TMP/i.json")" | sed '1d;$d' >"$TMP/r.json"; }
rec() { jq -r "$1" "$TMP/r.json"; }
check() { if [ "$2" = "$3" ]; then echo "  PASS $1"; else echo "  FAIL $1 (got '$2', want '$3')"; FAIL=$((FAIL+1)); fi; }

echo "Smoke test session $SID"
hook SessionStart '{source:"startup"}'; waitpub; pget
echo "Issue #$N $(jq -r .html_url "$TMP/i.json")"
check idle "$(rec .status)" idle
check owner "$(jq -r .user.login "$TMP/i.json")" crosenlund79
check project "$(rec .project)" "Tracker Test"
hook UserPromptSubmit '{prompt:"secret prompt text"}'; waitpub; pget; HB1=$(rec .last_heartbeat)
check working "$(rec .status)" working
check prompt-not-published "$(jq -r '.body|contains("secret prompt")' "$TMP/i.json")" false
sleep 9; waitpub; pget
check heartbeat-advanced "$([ "$(rec .last_heartbeat)" != "$HB1" ] && echo yes)" yes
hook Notification '{notification_type:"permission_prompt"}'; waitpub; pget; check waiting "$(rec .status)" waiting_for_input
hook Interrupt '{reason:"stop"}'; waitpub; pget; check interrupted "$(rec .status)" interrupted
bash "$G" build -- true; check build-rc0 $? 0; waitpub; pget
check build_succeeded "$(rec .status)/$(rec .last_build.result)" build_succeeded/success
bash "$G" build -- sh -c 'exit 4'; check build-rc4 $? 4; waitpub; pget
check build_failed "$(rec .status)/$(rec .last_build.result)" build_failed/failed
hook UserPromptSubmit; hook Stop; waitpub; pget; check stop-is-idle "$(rec .status)" idle
bash "$G" set completed >/dev/null; waitpub; pget; check completed "$(rec .status)" completed
hook SessionEnd '{reason:"prompt_input_exit"}'; waitpub; pget
check offline "$(rec .status)" offline
check closed "$(jq -r .state "$TMP/i.json")" closed
echo "--- gdt.log ---"; tail -n 10 "$TMP/state/frogbox-gdt/gdt.log" 2>/dev/null
[ $FAIL -eq 0 ] && echo "SMOKE TEST PASSED" || echo "SMOKE TEST FAILED ($FAIL)"
exit $FAIL
