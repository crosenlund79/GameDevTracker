# Integrating a game repository (Unity / Godot)

Once a repo is integrated, open PowerShell in it and run `claude`. Status reporting happens automatically through repository-level hooks. There's no launcher.

## Install (once per game repo)

From a clone of GameDevTracker:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -ProjectName "My Game"
```

This adds the following to the game repo:

| file | purpose |
|---|---|
| `.claude/gdt/gdt.ps1` | Windows reporter (PowerShell 5.1+) |
| `.claude/gdt/gdt.sh` | Linux / Claude Code web reporter (bash, curl, jq) |
| `.claude/gdt/config.json` | `project_name` (the public display name) and `tracker_repo` |
| `.claude/gdt/VERSION` | GDT infrastructure version |
| `.claude/settings.json` | the hooks, from [`templates/claude-settings.json`](../templates/claude-settings.json) |

If `.claude/settings.json` already has a `hooks` section, the installer leaves it alone. Merge the template by hand.

Then:
1. Append [`templates/CLAUDE.gdt.md`](../templates/CLAUDE.gdt.md) to the game repo's `CLAUDE.md`, and fill in the real build command.
2. Commit `.claude/gdt/`, `.claude/settings.json` and `CLAUDE.md`.
3. Check that `.claude/gdt/gdt.sh` keeps LF line endings. If needed, add `*.sh text eol=lf` to the game repo's `.gitattributes`.

To update, re-run the installer. It overwrites the scripts and keeps `config.json`.

## How the hooks run

Each hook runs the same command line on every platform:

```
powershell.exe ... -File "${CLAUDE_PROJECT_DIR}/.claude/gdt/gdt.ps1" hook <Event> ; bash "${CLAUDE_PROJECT_DIR}/.claude/gdt/gdt.sh" hook <Event>
```

- **Windows with Git Bash** (the Claude Code default): `gdt.ps1` reports, and `gdt.sh` exits immediately when it detects Windows.
- **Windows without Git Bash:** hooks run in PowerShell. `gdt.ps1` reports, but the trailing `bash` part may show a harmless hook error.
- **Linux / web:** `powershell.exe` isn't found, which is harmless, and `gdt.sh` reports.

Events used:
- `SessionStart`
- `UserPromptSubmit`
- `PreToolUse` (only for `AskUserQuestion`)
- `PostToolUse` (async)
- `Notification` (permission and elicitation types)
- `Stop`
- `Interrupt`
- `SessionEnd`

Every hook exits 0 and never blocks Claude.

## Builds and completion

Build results come only from real build commands run through the wrapper. It reports `building` and then `build_succeeded` or `build_failed` from the command's exit code, which it passes through.

Unity:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 build -- "C:\Program Files\Unity\Hub\Editor\6000.0.0f1\Editor\Unity.exe" -batchmode -quit -projectPath . -executeMethod BuildScript.Build -logFile build.log
```

Godot:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 build -- godot --headless --export-release "Windows Desktop" build/MyGame.exe
```

Linux / web:

```bash
bash .claude/gdt/gdt.sh build -- godot --headless --export-release "Linux" build/MyGame.x86_64
```

Commission completion is explicit, never inferred from Claude finishing a reply:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 set completed
```
