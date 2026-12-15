## FrogBox status reporting (GameDevTracker)

Hooks in `.claude/settings.json` report session status automatically. You only need to do two things:

1. **Build only through the reporter**, so build results are real. Never report or claim a build result any other way.
   - Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 build -- <build command>`
   - Linux/web: `bash .claude/gdt/gdt.sh build -- <build command>`
   - This project's build command: `<FILL IN: Unity -batchmode ... / godot --headless --export-release ...>`
2. **When the whole commission is finished and verified**, and not merely at the end of a reply, run:
   - Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 set completed`
   - Linux/web: `bash .claude/gdt/gdt.sh set completed`

Rules:
- Reporting is best-effort. If it fails or is silent, carry on, and don't debug it unless asked.
- Never print, log or commit `FROGBOX_TRACKER_TOKEN`.
- Don't edit `.claude/gdt/`; it's managed from the GameDevTracker repo.
