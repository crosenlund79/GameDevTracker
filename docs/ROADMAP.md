# FrogBox infrastructure roadmap (canonical)

This is the single roadmap for the FrogBox development infrastructure:
- GameDevTracker
- the Unity and Godot starter packs
- the FrogBoxGames `/dev` monitor

No roadmap existed in any of these repositories before 2026-12-15. The outstanding work below comes from [ARCHITECTURE_REVIEW.md](ARCHITECTURE_REVIEW.md), and IDs refer to its backlog. An item only counts as approved once the owner approves it in conversation. This file records approvals; it doesn't grant them.

## Done

| Milestone | Repo | Result |
|---|---|---|
| M001 | GameDevTracker | Status protocol v1, `gdt.ps1` / `gdt.sh` reporters, hook template, installer, live smoke tests (GDT 0.1.0). |
| M001 | _StarterUnityPack | Pack 1.0.0: managed install / upgrade, build and check scripts, skills, modules. |
| — | FrogBoxGames | `/dev` dashboard UI, not connected (branch `claude/dev-dashboard`). |
| — | — | Cross-repository architecture review (this roadmap's source). |

## Next: decisions (owner)

OD-1 to OD-10 in [ARCHITECTURE_REVIEW.md §11](ARCHITECTURE_REVIEW.md#11-outstanding-design-decisions-owner-approval-needed). These three gate everything else:
- **OD-1:** web reporting path
- **OD-2:** schema v2 now
- **OD-5:** public names and hiding

## Planned milestones

| # | Milestone | Repo | Backlog items | Exit criteria |
|---|---|---|---|---|
| M002 | GDT 0.2.0: protocol v2 and reporter fixes | GameDevTracker | C1, C2, H1, H2, H3, H5, M3, M4, M5 | Both smoke tests pass on v2. Reproductions in review D1, D3 and D4 no longer occur. `main` and tag `gdt-v0.2.0` exist (C4). |
| M003 | GDT installer and bulk retrofit (dry run by default) | GameDevTracker | H4, L4 | Idempotent against a repo with existing hooks. Re-running changes nothing. `-Uninstall` works. |
| M004 | Sandbox validation: Windows, then web | GameDevTracker plus a test repo | V1–V10 | Checklist completed and fixes tagged `gdt-v0.2.x`. |
| M005 | Unity pack 1.1.0: GDT result self-reporting | _StarterUnityPack | C4, M1, M6 | `main` and tag `v1.1.0`. `update-pack` defaults to the latest tag. `build.ps1` / `check.ps1` report `not_run` correctly. |
| M006 | `/dev` GameDevTracker adapter | FrogBoxGames | H6 | Worker feed with cache, all statuses mapped, stale derivation, no secrets client-side. |
| M007 | Pilot rollout (2–3 game repos) | game repos | — | One week of clean records, with no ghosts or misattributed builds. |
| M008 | Portfolio rollout | game repos | — | All active repos reporting, and hidden projects configured. |
| Later | History depth, stale janitor, Godot verification scripts, optional plugin distribution | various | M2, L1–L3, L5, OD-4, OD-7, A8 | As approved. |

## Constraints that apply to all milestones

- Reporting never blocks development: every hook exits 0.
- No servers or databases. GitHub Issues stay the store, and the website reads through a cached, same-origin feed.
- Nothing private goes into GameDevTracker or FrogBoxGames `public/`.
- Every release is tagged, and installers pin tags.
