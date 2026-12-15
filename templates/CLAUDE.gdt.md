## FrogBox status reporting (GameDevTracker)

Hooks report session activity automatically. Reporting is best-effort: if it fails or is silent, carry on and don't debug it unless asked.
- Run real builds, compile checks and tests through the reporter so their results are recorded honestly (exit 3 = not run; pass `--dry-run` for a dry run):
  `bash .claude/gdt/gdt.sh run --kind build|check|test -- <command>` (PowerShell tool: `powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 run --kind ... -- <command>`)
- When the whole commission is finished and verified, not merely at the end of a reply: `bash .claude/gdt/gdt.sh commission completed` (same `gdt.ps1` form in PowerShell).
- Claude Code on the web (`CLAUDE_CODE_REMOTE=true`): publishing needs the tracker repository (`tracker_repo` in `.claude/gdt/config.json`) attached to the session. At the start of your first turn, if it isn't attached yet, attach it once with `add_repo` (push access; no clone or other work in it is needed), then run `bash .claude/gdt/gdt.sh flush` to publish what the hooks queued. Later hooks publish on their own. If attaching is unavailable, refused or fails, don't try again in this session and carry on: reporting never blocks the work.
- Never claim a build, check or test result you didn't run. Don't edit `.claude/gdt/`.
