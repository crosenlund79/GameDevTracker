#!/usr/bin/env bash
# FrogBox GameDevTracker (GDT) reporter - Linux / Claude Code on the web port of gdt.ps1.
# Same protocol, same issue format, same commands. Needs bash, curl, jq (present in Claude Code
# web containers). On Windows (Git Bash) it exits immediately: gdt.ps1 does the work there.
#
#   bash .claude/gdt/gdt.sh hook <Event>        (Claude Code hooks; hook JSON on stdin)
#   bash .claude/gdt/gdt.sh set completed
#   bash .claude/gdt/gdt.sh build -- <cmd> [args...]
#   bash .claude/gdt/gdt.sh show | version
#
# Never prints or logs FROGBOX_TRACKER_TOKEN. Always exits 0 except 'build' (returns build exit code).

case "$(uname -s 2>/dev/null)" in MINGW*|MSYS*|CYGWIN*) exit 0 ;; esac

GDT_VERSION=0.1.0
GDT_SCHEMA=frogbox.gdt.status/1
HB=300
[[ "${GDT_HEARTBEAT_SECONDS:-}" =~ ^[0-9]+$ ]] && (( GDT_HEARTBEAT_SECONDS >= 5 )) && HB=$GDT_HEARTBEAT_SECONDS  # testing only
IDLE_STOP_MIN=20
WORKER_MAX_SEC=$((8*3600))
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
HERE="$(dirname "$SELF")"
SDIR="${XDG_STATE_HOME:-$HOME/.local/state}/frogbox-gdt"
mkdir -p "$SDIR/sessions" 2>/dev/null

now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
epoch() { date -u -d "$1" +%s 2>/dev/null || echo 0; }
log() { { [ -f "$SDIR/gdt.log" ] && [ "$(wc -c <"$SDIR/gdt.log")" -gt 524288 ] && mv -f "$SDIR/gdt.log" "$SDIR/gdt.log.1"; printf '%s [%s] %s\n' "$(now)" "$$" "$*" >>"$SDIR/gdt.log"; } 2>/dev/null; }
clean() { printf '%s' "$1" | tr -cd 'A-Za-z0-9 _.-' | sed 's/^ *//;s/ *$//' | cut -c1-"$2"; }
slug() { printf '%s' "$1" | tr 'A-Z' 'a-z' | sed 's/[^a-z0-9][^a-z0-9]*/-/g;s/^-//;s/-$//'; }
valid_sid() { [[ "$1" =~ ^[A-Za-z0-9_-]{1,80}$ ]]; }
alive() { [ -n "$1" ] && [ "$1" != null ] && kill -0 "$1" 2>/dev/null; }

command -v jq >/dev/null && command -v curl >/dev/null || { log "jq/curl missing; reporting disabled"; [ "$1" = build ] || exit 0; NOJQ=1; }

# ---------------------------------------------------------------- config
if [ -z "${NOJQ:-}" ]; then
  CFG="$HERE/config.json"
  PROJECT=$(clean "$( [ -f "$CFG" ] && jq -r '.project_name // empty' "$CFG" 2>/dev/null)" 60); PROJECT=${PROJECT:-Unnamed Project}
  REPO=$( [ -f "$CFG" ] && jq -r '.tracker_repo // empty' "$CFG" 2>/dev/null)
  [[ "$REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || REPO=crosenlund79/GameDevTracker
  PROJECT_ID=$(slug "$PROJECT")
  MACHINE=$(clean "${FROGBOX_MACHINE:-}" 40); MACHINE=${MACHINE:-unknown}
fi
POINTER="$SDIR/current-$(slug "$HERE" | tail -c 80).txt"

lock() { local d=$1 max=$2 n=0
  while ! mkdir "$d" 2>/dev/null; do
    [ -n "$(find "$d" -maxdepth 0 -mmin +2 2>/dev/null)" ] && rm -rf "$d"
    n=$((n+1)); [ $n -ge "$max" ] && return 1; sleep 0.1
  done; }
unlock() { rmdir "$1" 2>/dev/null; }

# jq helpers shared by all state updates. Keep pub in sync with schema/status.v1.schema.json.
JQDEFS='
def pub: {schema:$schema, gdt_version:$ver, project, project_id, machine, session_id, status,
  started_at, last_heartbeat, updated_at, completed_at,
  last_build:(if .last_build then {result:.last_build.result, finished_at:.last_build.finished_at} else null end),
  seq:(.seq|tonumber)};
def setst($st): if .status != $st then .status=$st | .updated_at=$now | .last_heartbeat=$now
  | (if $st=="completed" then .completed_at=$now else . end) else . end;
def active: (.status=="working" or .status=="building");
'

# update_state SID 'jq filter' [extra jq args] -> exit 0 if a PUBLIC field changed (seq bumped), 1 otherwise
update_state() {
  local sid=$1 filter=$2; shift 2
  local f="$SDIR/sessions/$sid.json" t new=false cur out
  t=$(now)
  lock "$f.lock" 30; local locked=$?
  if [ -s "$f" ]; then cur=$(cat "$f"); else new=true
    cur=$(jq -n --arg sid "$sid" --arg now "$t" '{session_id:$sid,status:"idle",started_at:$now,last_heartbeat:$now,updated_at:$now,completed_at:null,last_build:null,seq:0,last_activity:$now,hb_token:null,hb_pid:null,build_pid:null}'); fi
  out=$(printf '%s' "$cur" | jq -c --arg now "$t" --arg schema "$GDT_SCHEMA" --arg ver "$GDT_VERSION" \
    --arg project "$PROJECT" --arg pid "$PROJECT_ID" --arg machine "$MACHINE" --arg repo "$REPO" \
    --argjson new "$new" --argjson hb "$HB" "$@" "$JQDEFS
    .project=\$project | .project_id=\$pid | .machine=\$machine | (pub|tojson) as \$b | tojson as \$all
    | ($filter) | .repo=\$repo
    | ((pub|tojson) != \$b or \$new) as \$ch | (if \$ch then .seq=((.seq|tonumber)+1) else . end)
    | {s:., ch:\$ch, w:(\$ch or (tojson != \$all))}") || { [ $locked = 0 ] && unlock "$f.lock"; return 1; }
  if [ "$(jq -r .w <<<"$out")" = true ]; then jq '.s' <<<"$out" >"$f.$$.tmp" && mv -f "$f.$$.tmp" "$f"; fi
  printf '%s' "$sid" >"$POINTER" 2>/dev/null
  [ $locked = 0 ] && unlock "$f.lock"
  [ "$(jq -r .ch <<<"$out")" = true ]
}

state_get() { jq -r "$2 // empty" "$SDIR/sessions/$1.json" 2>/dev/null; }

spawn() { if command -v setsid >/dev/null; then (setsid bash "$SELF" "$@" </dev/null >/dev/null 2>&1 &)
          else (nohup bash "$SELF" "$@" </dev/null >/dev/null 2>&1 &); fi; }

after_change() { # sid
  local sid=$1 st tok
  st=$(state_get "$sid" .status)
  if [ "$st" = working ] || [ "$st" = building ]; then
    if [ -z "$(state_get "$sid" .hb_token)" ] || ! alive "$(state_get "$sid" .hb_pid)"; then
      tok=$(head -c 6 /dev/urandom | od -An -tx1 | tr -d ' \n')
      update_state "$sid" '.hb_token=$tok | .hb_pid=null' --arg tok "$tok"
      spawn heartbeat "$sid" "$tok"
    fi
  fi
  spawn flush "$sid"
}

# ---------------------------------------------------------------- GitHub
gh_call() { # METHOD PATH [BODYFILE] -> prints response body, returns non-zero on HTTP error
  local m=$1 p=$2 b=${3:-} code
  [ -n "${FROGBOX_TRACKER_TOKEN:-}" ] || { log "FROGBOX_TRACKER_TOKEN not set; reporting disabled"; return 1; }
  # Token goes through curl's stdin config, never argv.
  code=$( { printf 'header = "Authorization: Bearer %s"\n' "$FROGBOX_TRACKER_TOKEN"; } | curl -sS --max-time 15 -K - \
      -X "$m" -H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2022-11-28' -H "User-Agent: frogbox-gdt/$GDT_VERSION" \
      ${b:+-H 'Content-Type: application/json' --data-binary "@$b"} -o "$SDIR/resp.$$" -w '%{http_code}' "https://api.github.com$p" 2>>"$SDIR/gdt.log")
  cat "$SDIR/resp.$$" 2>/dev/null; rm -f "$SDIR/resp.$$"
  [[ "$code" =~ ^2 ]] || { log "GitHub $m $p failed (HTTP $code)"; return 1; }
}

flush() {
  local sid=$1 sf="$SDIR/sessions/$1.json" pf="$SDIR/sessions/$1.pub.json" i seq pseq issue repo pl rec
  [ -n "${FROGBOX_TRACKER_TOKEN:-}" ] || { log "FROGBOX_TRACKER_TOKEN not set; reporting disabled"; return 0; }
  lock "$sf.publock" 200 || return 0
  for i in 1 2 3 4 5 6 7 8 9 10; do
    [ -s "$sf" ] || break
    seq=$(jq -r .seq "$sf"); repo=$(jq -r .repo "$sf")
    pseq=$(jq -r '.seq // 0' "$pf" 2>/dev/null || echo 0); issue=$(jq -r '.issue // empty' "$pf" 2>/dev/null)
    [ "$(jq -r '.repo // empty' "$pf" 2>/dev/null)" = "$repo" ] || { issue=""; pseq=0; }
    [ "${seq:-0}" -le "${pseq:-0}" ] && break
    pl="$SDIR/payload.$$.json"
    rec=$(jq --arg schema "$GDT_SCHEMA" --arg ver "$GDT_VERSION" --arg now "" "$JQDEFS pub" "$sf") || break
    jq -n --slurpfile s "$sf" --arg rec "$rec" --arg ver "$GDT_VERSION" '
      $s[0] | (.session_id[0:8]) as $short | ((.status=="offline") or (.status=="interrupted")) as $closed
      | {title:"[GDT] \(.project) | \(.machine) | \($short)",
         body:("<!-- frogbox-gdt:v1 -->\n**\(.status)** - \(.project) on \(.machine)\n\n```json\n" + $rec + "\n```\n\n<sub>Machine-generated by FrogBox GameDevTracker \($ver). Do not edit.</sub>\n"),
         labels:["gdt-session","gdt-status:\(.status)","gdt-project:\(.project_id)"],
         state:(if $closed then "closed" else "open" end)} + (if $closed then {state_reason:"completed"} else {} end)' >"$pl" || break
    if [ -z "$issue" ]; then  # recover a lost mapping before creating a new issue
      issue=$(gh_call GET "/repos/$repo/issues?labels=gdt-session&state=all&creator=${repo%%/*}&per_page=50&sort=updated&direction=desc" \
        | jq -r --arg sid "$sid" '[.[] | select((.body // "") | test("\"session_id\"\\s*:\\s*\"" + $sid + "\""))][0].number // empty' 2>/dev/null)
    fi
    if [ -z "$issue" ]; then
      issue=$(jq '{title,body,labels}' "$pl" >"$pl.c" && gh_call POST "/repos/$repo/issues" "$pl.c" | jq -r '.number // empty') || { rm -f "$pl" "$pl.c"; break; }
      [ -n "$issue" ] || { rm -f "$pl" "$pl.c"; break; }
      log "created issue #$issue for session $sid"
      [ "$(jq -r .state "$pl")" = closed ] && gh_call PATCH "/repos/$repo/issues/$issue" "$pl" >/dev/null
    else
      gh_call PATCH "/repos/$repo/issues/$issue" "$pl" >/dev/null || { rm -f "$pl"; break; }
    fi
    rm -f "$pl" "$pl.c"
    jq -n --argjson issue "$issue" --argjson seq "$seq" --arg repo "$repo" '{issue:$issue,seq:$seq,repo:$repo}' >"$pf.tmp" && mv -f "$pf.tmp" "$pf"
  done
  unlock "$sf.publock"
}

heartbeat() {
  local sid=$1 tok=$2 born st la
  born=$(date +%s)
  update_state "$sid" 'if .hb_token==$tok then .hb_pid=$p else . end' --arg tok "$tok" --argjson p $$
  while sleep "$HB"; do
    [ "$(state_get "$sid" .hb_token)" = "$tok" ] || { log "heartbeat $sid: superseded, exit"; return; }
    st=$(state_get "$sid" .status)
    [ "$st" = working ] || [ "$st" = building ] || { log "heartbeat $sid: status $st, exit"; return; }
    [ $(( $(date +%s) - born )) -gt $WORKER_MAX_SEC ] && { log "heartbeat $sid: max lifetime, exit"; return; }
    if ! { [ "$st" = building ] && alive "$(state_get "$sid" .build_pid)"; }; then
      la=$(epoch "$(state_get "$sid" .last_activity)")
      [ $(( $(date +%s) - la )) -gt $((IDLE_STOP_MIN*60)) ] && { log "heartbeat $sid: no activity, exit"; return; }
    fi
    # token/status re-checked inside the lock: a stale worker can never overwrite a newer state
    update_state "$sid" 'if .hb_token==$tok and active then .last_heartbeat=$now else . end' --arg tok "$tok" && flush "$sid"
  done
}

hook() {
  local evt=$1 in sid f=""
  in=$(cat 2>/dev/null)
  sid=$(jq -r '.session_id // empty' <<<"$in" 2>/dev/null)
  valid_sid "$sid" || { log "hook $evt: missing/invalid session_id"; return; }
  case "$evt" in
    SessionStart)
      [ -n "${CLAUDE_ENV_FILE:-}" ] && echo "export GDT_SESSION_ID=$sid" >>"$CLAUDE_ENV_FILE" 2>/dev/null
      f='.last_activity=$now | if ($src != "compact") or (.status=="offline") or (.status=="interrupted") then setst("idle") else . end' ;;
    UserPromptSubmit) f='.last_activity=$now | setst("working")' ;;
    PreToolUse) f='.last_activity=$now | setst("waiting_for_input")' ;;   # matcher: AskUserQuestion
    PostToolUse) f='.last_activity=$now | if (.status=="waiting_for_input" or .status=="idle" or .status=="interrupted") then setst("working")
        elif active and ((now - (.last_heartbeat|fromdateiso8601)) > $hb) then .last_heartbeat=$now else . end' ;;
    Notification)
      case "$(jq -r '.notification_type // empty' <<<"$in")" in
        permission_prompt|elicitation_dialog|elicitation_url_dialog|agent_needs_input) f='setst("waiting_for_input")' ;;
        *) return ;; esac ;;
    Stop) f='.last_activity=$now | if (.status=="working" or .status=="waiting_for_input" or .status=="building") then setst("idle") else . end' ;;
    Interrupt) f='if (.status=="working" or .status=="waiting_for_input" or .status=="building") then setst("interrupted") else . end' ;;
    SessionEnd) f='if (.status=="working" or .status=="waiting_for_input" or .status=="building") then setst("interrupted") else setst("offline") end' ;;
    *) return ;;
  esac
  update_state "$sid" "$f" --arg src "$(jq -r '.source // empty' <<<"$in")" && after_change "$sid"
  [ "$evt" = SessionStart ] && retry_unpublished "$sid"
}

retry_unpublished() { # re-send final states that never reached GitHub (last 7 days)
  local f o
  for f in $(find "$SDIR/sessions" -maxdepth 1 -name '*.json' ! -name '*.pub.json' -mtime -7 2>/dev/null); do
    o=$(basename "$f" .json); [ "$o" = "$1" ] && continue; valid_sid "$o" || continue
    [ "$(jq -r .seq "$f" 2>/dev/null || echo 0)" -gt "$(jq -r '.seq // 0' "$SDIR/sessions/$o.pub.json" 2>/dev/null || echo 0)" ] && spawn flush "$o"
  done
}

resolve_sid() { local s=${GDT_SESSION_ID:-}; valid_sid "$s" || s=$(cat "$POINTER" 2>/dev/null); valid_sid "$s" && printf '%s' "$s"; }

cmd=${1:-help}; shift 2>/dev/null
case "$cmd" in
  hook) hook "${1:-}" ;;
  flush) flush "${1:-}" ;;
  heartbeat) heartbeat "${1:-}" "${2:-}" ;;
  set)
    case "${1:-}" in idle|working|waiting_for_input|completed|interrupted|offline) ;;
      *) echo "gdt: unsupported status '${1:-}' (build results come only from 'gdt build')"; exit 0 ;; esac
    sid=$(resolve_sid) || { echo "gdt: no active session found"; exit 0; }
    update_state "$sid" '.last_activity=$now | setst($st)' --arg st "$1" && after_change "$sid"
    echo "gdt: status=$1" ;;
  build)
    [ "${1:-}" = "--" ] && shift
    [ $# -gt 0 ] || { echo "gdt: build requires a command"; exit 2; }
    sid=""; [ -z "${NOJQ:-}" ] && sid=$(resolve_sid)
    [ -n "$sid" ] && { update_state "$sid" '.last_activity=$now | .build_pid=$bp | setst("building")' --argjson bp $$ && after_change "$sid"; } 2>/dev/null
    "$@"; rc=$?
    if [ -n "$sid" ]; then
      if [ $rc -eq 0 ]; then st=build_succeeded r=success; else st=build_failed r=failed; fi
      { update_state "$sid" '.build_pid=null | .last_activity=$now | .last_build={result:$r,finished_at:$now} | setst($st)' --arg r "$r" --arg st "$st" && after_change "$sid"; } 2>/dev/null
    fi
    exit $rc ;;
  show)
    sid=$(resolve_sid) || { echo "gdt: no active session found"; exit 0; }
    jq --arg schema "$GDT_SCHEMA" --arg ver "$GDT_VERSION" --arg now "" "$JQDEFS pub" "$SDIR/sessions/$sid.json" 2>/dev/null
    [ -f "$SDIR/sessions/$sid.pub.json" ] && echo "published: $(cat "$SDIR/sessions/$sid.pub.json")"
    echo "token configured: $([ -n "${FROGBOX_TRACKER_TOKEN:-}" ] && echo true || echo false)" ;;
  version) echo "$GDT_VERSION" ;;
  *) echo "FrogBox GDT $GDT_VERSION. Commands: hook <Event> | set <status> | build -- <cmd> [args] | show | version" ;;
esac
exit 0
