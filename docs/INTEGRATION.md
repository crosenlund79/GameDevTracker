# Integrating a repository

Once a repository is integrated, `claude` sessions in it report automatically through repository-level hooks. There's no launcher and nothing to run per session.

## Install, upgrade, reconfigure, uninstall

Everything goes through the one installer, run from a GameDevTracker clone. Each command is safe to repeat. Add `-DryRun` to any of them to see the plan without changing anything.

```powershell
# install or upgrade from a release (recommended)
powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -PublicName "My Game" -Ref gdt-v0.2.4

# later upgrades keep config.json; only the release changes
powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Ref gdt-v0.2.4

# public alias, opt-out, lifecycle
powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Ref gdt-v0.2.4 -PublicName "Codename Fox"
powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Ref gdt-v0.2.4 -Disable

# remove everything GDT added (prints the project_id, to keep history on a reinstall)
powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Uninstall
```

| In the target repository | Class | Notes |
|---|---|---|
| `.claude/gdt/gdt.sh`, `gdt.ps1` | managed | Replaced on upgrade. A local edit is backed up to `.claude/gdt/backup/<stamp>/` (ignored by git). |
| `.claude/gdt/install.json` | managed | Version, source tag, source commit and hashes. Rewritten only when one of them changes. |
| `.claude/gdt/config.json` | project-owned | `project_id` (generated once, opaque), `public_name` (required, never from the folder name), `enabled`, `lifecycle`, `tracker_repo`, `test`. |
| `.claude/settings.json` | merged | Only GDT hook handlers (command path `.claude/gdt/gdt.*`) are replaced; v1 handlers are removed. All other hooks and settings are kept. |
| `CLAUDE.md` | merged | A marked `FrogBox GDT` block ([templates/CLAUDE.gdt.md](../templates/CLAUDE.gdt.md)). Edits inside the markers are a CONFLICT unless `-Force`. |
| `.gitattributes` | merged | Marked block `.claude/gdt/*.sh text eol=lf`. |

Exit codes: 0 ok, 1 error (nothing changed), 2 finished with conflicts. The installer never commits; review and commit the changes yourself.

## How the hooks run

Every hook uses one command line: `bash "${CLAUDE_PROJECT_DIR}/.claude/gdt/gdt.sh" hook <Event>`.
- **Linux and Claude Code on the web:** `gdt.sh` reports.
- **Windows:** Claude Code runs hooks in Git Bash, and `gdt.sh` hands over to `gdt.ps1` (Windows PowerShell 5.1). Git for Windows is required.
- **WSL:** the Linux path.

Events: `SessionStart`, `UserPromptSubmit`, `PreToolUse` (AskUserQuestion), `PostToolUse` and `PostToolUseFailure` (async), `Notification` (permission and elicitation), `Stop`, `StopFailure`, `Interrupt`, `SessionEnd`. Each hook exits 0 and never blocks Claude.

## Claude Code on the web (standard startup)

There's no token in cloud sessions. The reporter publishes through the session's GitHub proxy, which only allows it once GameDevTracker is attached to the session. The standard procedure, verified with Pocket Pistons (tracker issues 21 and 22, session activity and commission completion):

1. Start a single-repository Claude Code web session on the game repository.
2. Let the repository hooks initialize normally. Until step 3 they queue their records locally.
3. On its first turn, Claude attaches the tracker repository (`crosenlund79/GameDevTracker`, push access) with `add_repo`, once.
4. Claude runs `bash .claude/gdt/gdt.sh flush` to publish the queued records.
5. Later hooks publish automatically.

Claude does steps 3 and 4 on its own: the managed `CLAUDE.md` block (GDT 0.2.2+) tells it to. If attaching is unavailable, refused or fails, it doesn't try again in that session and carries on. Reporting is best-effort and never blocks development. No token, service or extra setup is involved.

## Commands (for Claude, scripts and people)

Use `bash .claude/gdt/gdt.sh ...`, or `powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 ...` from PowerShell.

| Command | Effect |
|---|---|
| `run --kind build\|check\|test [--dry-run] -- <command>` | Runs the command, records the operation and its outcome, and returns the command's exit code. `build`, `check` and `test` are short aliases. |
| `result --kind K --result succeeded\|failed\|not_run [--dry-run]` | Records an outcome a script already knows. |
| `commission completed [--ref M002]` | The commission is finished and verified. This is never inferred from Claude finishing a reply. |
| `headline "M008 - Title"` / `headline --clear` | Sets or clears the session's commission headline (id and title only). It is encrypted for the FrogBox Dev Center and never published in plaintext (GDT 0.2.4, [PROTOCOL](PROTOCOL.md#session-record)). Not reported without a session or a key. |
| `flush` | Publishes queued records now (normally the hooks do it). Used once at web session startup, below. |
| `show` | Local state of the current session, auth mode, pending events. Never shows secrets. |

Attribution: `--session <id>` or `GDT_SESSION_ID` (set automatically for Claude's tools). Without either, results are recorded for the project with no session, and a commission isn't recorded.

Examples (placeholders; use the project's real command):

```bash
bash .claude/gdt/gdt.sh run --kind test -- <test command>
bash .claude/gdt/gdt.sh run --kind build --dry-run -- <build script> -DryRun
```

## Requirements for engine packs (M004)

- **Exit codes:** 0 succeeded, 3 not run (tool missing, project open or locked), anything else failed.
- **Dry runs** must never report success. Run them with `--dry-run`, or pass `-DryRun` / `--dry-run` (auto-detected).
- **Self-reporting** pack scripts report (through `gdt run` or `gdt result`) only when `.claude/gdt/` exists **and** `GDT_SESSION_ID` is set. Claude then runs them directly, without the wrapper.
- **Engine packs don't vendor GDT files.** They pin a release tag and run that release's installer.

## Engine packs and project tools

| Where | How reporting is set up | Verification results |
|---|---|---|
| Unity pack 1.1.0+ | `install.ps1 -TrackerName "<alias>"`, or later `pwsh -NoProfile -File .frogbox/scripts/tracker.ps1 -Name "<alias>"`. The pin is in `.frogbox/integrations/gamedevtracker.json`; a pack upgrade follows it. | `check.ps1` (check, or test with `-Tests`) and `build.ps1` re-run themselves once through `gdt run`. Run them directly. |
| Godot pack 1.3.0+ | Once per game: `powershell -NoProfile -ExecutionPolicy Bypass -File tools/tracker.ps1 -Name "<alias>"` (pin: `tools/gamedevtracker.json`). | Guideline 11: headless tests through `gdt run --kind test -- <test command>`, validation as `check`, exports only when approved. |
| Other repositories | The installer above, with `-Ref gdt-vX.Y.Z`. | A command with honest exit codes: `gdt run`. Tools whose exit codes mean nothing (for example a polled editor CLI): a project `CLAUDE.md` section that has Claude record the observed outcome with `gdt result`. |

Each repository gets its own `config.json` (`project_id`), so a template must never ship `.claude/gdt/`. Every machine that should publish needs `FROGBOX_TRACKER_TOKEN` once (see the sandbox's `Setup-Machine.ps1`). Without it, sessions work normally and nothing is published.
