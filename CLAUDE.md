# GameDevTracker: guidelines for Claude

- This repo is the FrogBox status register and the source of the reporting scripts. GitHub Issues labelled `gdt-session` are the data store; never edit or comment on them by hand.
- `gdt/gdt.ps1` and `gdt/gdt.sh` implement the same protocol (docs/PROTOCOL.md). Change both together, and keep both in sync with `schema/status.v1.schema.json`.
- `gdt.ps1` must stay compatible with Windows PowerShell 5.1:
  - no `??`, ternary, `&&` or `||`
  - ASCII-only source
  - no extra modules
- Bump `VERSION` and `$GDT_VERSION` / `GDT_VERSION` in both scripts for any protocol or behaviour change. Bump the schema id only for breaking record changes.
- Never print, log or commit `FROGBOX_TRACKER_TOKEN`. Publish only the fields listed in docs/PROTOCOL.md.
- Reporting must never block development: every hook path exits 0.
- Live smoke tests (they create and close a "Tracker Test" issue): `tools/smoke-test.ps1`, `tools/smoke-test.sh`.
