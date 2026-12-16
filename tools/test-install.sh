#!/usr/bin/env bash
# Offline tests for tools/install.ps1 (needs pwsh). Uses throwaway folders only; never contacts GitHub.
#   bash tools/test-install.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
# Run the installer from an untagged throwaway copy of the working tree, so the result never depends on
# whether this checkout happens to sit on a release tag.
SRC="$TMP/src"; mkdir -p "$SRC"; cp -r "$ROOT/gdt" "$ROOT/templates" "$ROOT/tools" "$ROOT/schema" "$ROOT/VERSION" "$SRC/"
(cd "$SRC" && git init -q && git add -A && git -c user.name=test -c user.email=test@invalid commit -qm src) || { echo "cannot prepare the source copy"; exit 1; }
I() { pwsh -NoProfile -NonInteractive -File "$SRC/tools/install.ps1" -Target "$R" "$@" >"$TMP/out.txt" 2>&1; echo $?; }
FAIL=0; PASS=0
ok() { if [ "$2" = "$3" ]; then PASS=$((PASS+1)); echo "  PASS $1"; else FAIL=$((FAIL+1)); echo "  FAIL $1 (got '$2', want '$3')"; sed 's/^/      /' "$TMP/out.txt" | tail -15; fi; }
snap() { (cd "$R" && find . -type f ! -path './.git/*' -exec sha256sum {} + | sort -k2); }

R="$TMP/game"; mkdir -p "$R/.claude"
cat >"$R/.claude/settings.json" <<'EOF'
{
  "permissions": { "deny": ["Read(./.env)"] },
  "hooks": {
    "Stop": [ { "hooks": [ { "type": "command", "command": "echo mine && echo too" } ] } ],
    "PreToolUse": [ { "matcher": "Bash", "hooks": [ { "type": "command", "command": "./guard.sh" } ] } ]
  }
}
EOF
printf '# My game\n\nOwn instructions.\n' >"$R/CLAUDE.md"
ORIG=$(snap)

echo "-- release pinning"
ok "untagged checkout refused without -AllowUntagged" "$(I -PublicName 'Pin Test')" 1
ok "-Ref rejects a branch name" "$(I -Ref main -PublicName X)" 1

echo "-- public name is required, never defaulted"
ok "no -PublicName -> error" "$(I -AllowUntagged)" 1
ok "nothing written" "$(snap)" "$ORIG"

echo "-- dry run"
ok "dry run exit 0" "$(I -AllowUntagged -PublicName 'Dry Game' -DryRun)" 0
ok "dry run changes nothing" "$(snap)" "$ORIG"

echo "-- install"
ok "install exit 0" "$(I -AllowUntagged -PublicName 'Test Game')" 0
S="$R/.claude/settings.json"
ok "own Stop hook kept" "$(jq -r '[.hooks.Stop[].hooks[].command] | index("echo mine && echo too") != null' "$S")" true
ok "own PreToolUse hook kept" "$(jq -r '[.hooks.PreToolUse[] | select(.matcher=="Bash")] | length' "$S")" 1
ok "permissions kept" "$(jq -r '.permissions.deny[0]' "$S")" 'Read(./.env)'
ok "GDT hooks added for 10 events" "$(jq '[.hooks[][].hooks[] | select(.command|test("gdt/gdt.sh"))] | length' "$S")" 10
ok "CLAUDE.md own content kept" "$(grep -c 'Own instructions.' "$R/CLAUDE.md")" 1
ok "CLAUDE.md block added" "$(grep -c '>>> FrogBox GDT' "$R/CLAUDE.md")" 1
ok "CLAUDE.md block asks for the encrypted headline" "$(grep -c 'gdt.sh headline "M008' "$R/CLAUDE.md")" 1
ok ".gitattributes LF rule" "$(grep -c 'eol=lf' "$R/.gitattributes")" 1
ok "config has public_name" "$(jq -r .public_name "$R/.claude/gdt/config.json")" 'Test Game'
PID1=$(jq -r .project_id "$R/.claude/gdt/config.json")
ok "stable opaque project_id" "$([[ "$PID1" =~ ^p-[0-9a-f]{10}$ ]] && echo yes)" yes
ok "install.json records version and commit" "$(jq -r '.gdt_version + " " + (.source_commit|length|tostring)' "$R/.claude/gdt/install.json")" "$(cat "$ROOT/VERSION") 40"

echo "-- idempotent"
AFTER=$(snap)
ok "re-run exit 0" "$(I -AllowUntagged)" 0
ok "re-run changes nothing" "$(snap)" "$AFTER"

echo "-- alias rename keeps project_id"
I -AllowUntagged -PublicName 'Codename X' >/dev/null
ok "alias changed" "$(jq -r .public_name "$R/.claude/gdt/config.json")" 'Codename X'
ok "project_id unchanged" "$(jq -r .project_id "$R/.claude/gdt/config.json")" "$PID1"

echo "-- opt-out"
I -AllowUntagged -Disable >/dev/null
ok "enabled=false" "$(jq -r .enabled "$R/.claude/gdt/config.json")" false
ok "reporter reports disabled" "$(bash "$R/.claude/gdt/gdt.sh" show | grep -c 'reporting disabled')" 1
I -AllowUntagged -Enable >/dev/null

echo "-- hand-edited block is a conflict"
sed -i 's/Never claim a build/NEVER claim a build/' "$R/CLAUDE.md"
ok "conflict exit 2" "$(I -AllowUntagged)" 2
ok "edit kept" "$(grep -c 'NEVER claim' "$R/CLAUDE.md")" 1
ok "-Force replaces" "$(I -AllowUntagged -Force)" 0

echo "-- uninstall"
ok "uninstall dry run exit 0" "$(I -Uninstall -DryRun)" 0
ok "uninstall exit 0" "$(I -Uninstall)" 0
ok "no GDT hooks left" "$(jq '[.hooks[][].hooks[] | select(.command|test("gdt"))] | length' "$S")" 0
ok "own hooks still there" "$(jq '[.hooks[][].hooks[]] | length' "$S")" 2
ok "settings semantically restored" "$(jq -S . "$S")" "$(printf '%s' '{"permissions":{"deny":["Read(./.env)"]},"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo mine && echo too"}]}],"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"./guard.sh"}]}]}}' | jq -S .)"
ok "CLAUDE.md restored" "$(cat "$R/CLAUDE.md")" "$(printf '# My game\n\nOwn instructions.')"
ok ".gitattributes removed (only held the block)" "$([ -e "$R/.gitattributes" ] && echo present || echo gone)" gone
ok ".claude/gdt removed" "$([ -e "$R/.claude/gdt" ] && echo present || echo gone)" gone
ok "project_id printed for reinstall" "$(grep -c "$PID1" "$TMP/out.txt")" 1

echo "-- v1 migration"
R="$TMP/v1"; mkdir -p "$R/.claude/gdt"
echo '{"project_name":"FolderName","tracker_repo":"crosenlund79/GameDevTracker"}' >"$R/.claude/gdt/config.json"; echo 0.1.0 >"$R/.claude/gdt/VERSION"
jq '.hooks.Stop[0].hooks[0].command = "powershell.exe -File \"${CLAUDE_PROJECT_DIR}/.claude/gdt/gdt.ps1\" hook Stop ; bash \"${CLAUDE_PROJECT_DIR}/.claude/gdt/gdt.sh\" hook Stop"' <<<'{}' >"$R/.claude/settings.json"
ok "v1 needs -PublicName" "$(I -AllowUntagged)" 1
ok "v1 migrates" "$(I -AllowUntagged -PublicName 'Public Alias')" 0
ok "v1 handler replaced, one Stop handler" "$(jq '[.hooks.Stop[].hooks[]] | length' "$R/.claude/settings.json")" 1
ok "v1 project_name dropped" "$(jq -r 'has("project_name")' "$R/.claude/gdt/config.json")" false
ok "v1 VERSION file removed" "$([ -e "$R/.claude/gdt/VERSION" ] && echo present || echo gone)" gone

echo "== install: $PASS passed, $FAIL failed"
exit $FAIL
