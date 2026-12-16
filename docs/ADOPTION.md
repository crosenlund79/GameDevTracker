# Adopting the FrogBox infrastructure in an existing game

Use this when development resumes in an existing game repository that doesn't report yet, or reports with an older tracker. It is infrastructure only. Don't bulk-apply it to inactive games, and don't apply it to a branch another session is developing.

## Adoption prompt

Paste this into a Claude Code session started in the game's repository. Replace `<ALIAS>` with the public name for the dashboard: the dashboard is public, so use a codename for an unannounced game. Use only letters, digits, spaces, `_`, `.` and `-`.

```text
FrogBox adoption, infrastructure only: no gameplay, asset or engine-setting changes, no engine builds.
1. GitHub check: git remote get-url origin && git fetch -q origin && git status -sb. Stop and ask if there is no GitHub origin, the branch has diverged, or this is not the branch I develop on. If only behind: git merge --ff-only @{u}.
2. Tracker: clone https://github.com/crosenlund79/GameDevTracker at tag gdt-v0.2.4 (depth 1) into a temporary folder outside this repository and run its installer on this repository:
   powershell -NoProfile -ExecutionPolicy Bypass -File <tmp>/tools/install.ps1 -Target . -PublicName "<ALIAS>"   (pwsh -NoProfile -File ... where Windows PowerShell is absent)
   (Already installed: leave out -PublicName; the installer upgrades and keeps config.json. Keep an existing enabled: false.)
3. CLAUDE.md, project section (keep it short): add the "Short form" block from <tmp>/docs/DEVELOPMENT_CONVENTION.md, unless a FrogBox starter pack's guidelines already contain it. Add "## Verification and reporting": how this game runs its tests, compile check and build through `bash .claude/gdt/gdt.sh run --kind test|check|build -- <command>`, or, where the tool's exit codes are unreliable (Unity CLI), `gdt.sh result --kind ... --result succeeded|failed|not_run` after observing the outcome. Then delete the temporary clone.
4. Commit only .claude/gdt/, .claude/settings.json, CLAUDE.md and .gitattributes ("Add FrogBox status reporting (GameDevTracker 0.2.3)"; append [skip ci] if .github/workflows exists) and push.
Report: alias, tracker version, files changed, commit.
```

In Claude Code on the web, step 2 needs PowerShell (`pwsh`) in the session's environment. Without it, do the adoption locally. The tracker block that step 2 installs also carries the web startup: once per session, Claude attaches GameDevTracker and flushes.

## Starter packs

A game that already has a starter pack keeps it. Upgrade the pack only when the owner asks, with the pack's own upgrade procedure (Unity: `upgrade.ps1`; Godot: see the pack README). Its tracker step installs the release the pack pins. A new game starts from a pack ([OPERATIONS.md](OPERATIONS.md#onboarding-a-new-game)).
