# GameDevTracker: guidelines for Claude

- This repo is the FrogBox status register, the source of the reporting scripts, and the canonical home of the infrastructure design (docs/DESIGN.md) and roadmap (docs/ROADMAP.md). GitHub Issues labelled `gdt-session` / `gdt-project-record` and their comments are the data store; never edit or comment on them by hand.
- `gdt/gdt.ps1` and `gdt/gdt.sh` implement the same protocol (docs/PROTOCOL.md). Change both together, and keep both in sync with `schema/*.v2.schema.json`.
- `gdt.ps1` and `tools/*.ps1` must stay compatible with Windows PowerShell 5.1:
  - no `??`, `?.`, ternary, `&&` or `||`
  - ASCII-only source
  - no extra modules
- Bump `VERSION` and `$GDT_VERSION` / `GDT_VERSION` in both scripts for any protocol or behaviour change, and update CHANGELOG.md. Bump schema ids only for breaking record changes.
- Never print, log or commit `FROGBOX_TRACKER_TOKEN`. Publish only the fields listed in docs/PROTOCOL.md. Nothing private (repository names, inventory, prompts, paths) goes into this public repo.
- Reporting must never block development: every hook path exits 0.
- Before committing: `bash tools/test-offline.sh`, `bash tools/test-offline.sh ps1` and `bash tools/test-install.sh` pass (offline, no token). Live smoke tests create and close a "Tracker Test" issue labelled `gdt-test`: `tools/smoke-test.ps1`, `tools/smoke-test.sh`.
- After each milestone, update docs/ROADMAP.md and docs/VERIFICATION.md, keeping implemented, verified and pending apart.
