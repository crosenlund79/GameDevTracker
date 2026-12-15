# FrogBox GameDevTracker

The central, public development status register for FrogBox Games. Claude Code sessions in our Unity and Godot repos report what they're doing (Working, Building, Waiting for input, Build failed, Completed and so on) to **GitHub Issues in this repo**. There's no server, database or other external service.

Infrastructure version: see [`VERSION`](VERSION) (currently `0.1.0`).

| | |
|---|---|
| Protocol, statuses, authority rule, how to read | [docs/PROTOCOL.md](docs/PROTOCOL.md) |
| Status record schema | [schema/status.v1.schema.json](schema/status.v1.schema.json) |
| Per-machine setup (env vars, token) | [docs/MACHINE_SETUP.md](docs/MACHINE_SETUP.md) |
| Integrating a game repo | [docs/INTEGRATION.md](docs/INTEGRATION.md) |
| CLAUDE.md snippet for game repos | [templates/CLAUDE.gdt.md](templates/CLAUDE.gdt.md) |
| Hooks configuration | [templates/claude-settings.json](templates/claude-settings.json) |
| Reporters | [gdt/gdt.ps1](gdt/gdt.ps1) (Windows PowerShell 5.1+), [gdt/gdt.sh](gdt/gdt.sh) (Linux / Claude Code web) |
| Installer, live smoke tests | [tools/](tools/) |
| Roadmap (canonical), architecture review | [docs/ROADMAP.md](docs/ROADMAP.md), [docs/ARCHITECTURE_REVIEW.md](docs/ARCHITECTURE_REVIEW.md) |

Configuration comes from the existing `FROGBOX_MACHINE` and `FROGBOX_TRACKER_TOKEN` environment variables. The token is never printed, logged or committed.

Issues labelled `gdt-session` are machine-generated records. Don't edit them by hand.
