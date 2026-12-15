# FrogBox GameDevTracker

The central, public development status register for FrogBox Games. Claude Code sessions in our repositories report what they're doing (idle, working, waiting for input, interrupted, ended), what is running (build, check, test), and verified results, to **GitHub Issues in this repository**. There's no server, database or other service.

Infrastructure version: see [`VERSION`](VERSION) (currently `0.2.3`, protocol v2).

| | |
|---|---|
| Design and decision log (canonical) | [docs/DESIGN.md](docs/DESIGN.md) |
| Roadmap M001–M009 (canonical) | [docs/ROADMAP.md](docs/ROADMAP.md) |
| Protocol v2: records, statuses, authority rule, how to read | [docs/PROTOCOL.md](docs/PROTOCOL.md) |
| Schemas | [schema/](schema/) (`session`, `project`, `event`, `config` v2) |
| What is verified, M003 checklist | [docs/VERIFICATION.md](docs/VERIFICATION.md) |
| **Operations handover: dashboard, everyday use, onboarding games and machines, maintenance** | [docs/OPERATIONS.md](docs/OPERATIONS.md) |
| GitHub development convention (mandatory) | [docs/DEVELOPMENT_CONVENTION.md](docs/DEVELOPMENT_CONVENTION.md) |
| Adopting an existing game (prompt) | [docs/ADOPTION.md](docs/ADOPTION.md) |
| Per-machine setup | [docs/MACHINE_SETUP.md](docs/MACHINE_SETUP.md) |
| Integrating a repository (install, upgrade, opt-out, uninstall) | [docs/INTEGRATION.md](docs/INTEGRATION.md) |
| Releases and rollback | [docs/RELEASING.md](docs/RELEASING.md), [CHANGELOG.md](CHANGELOG.md) |
| Reporters | [gdt/gdt.sh](gdt/gdt.sh) (hook dispatcher; Linux and web), [gdt/gdt.ps1](gdt/gdt.ps1) (Windows PowerShell 5.1+) |
| Installer, tests | [tools/](tools/) |
| Historical architecture review (M001) | [docs/ARCHITECTURE_REVIEW.md](docs/ARCHITECTURE_REVIEW.md) |

Machine configuration comes from `FROGBOX_MACHINE` and `FROGBOX_TRACKER_TOKEN`. The token is never printed, logged or committed.

Issues labelled `gdt-session` or `gdt-project-record` and their comments are machine-generated records. Don't edit them by hand.
