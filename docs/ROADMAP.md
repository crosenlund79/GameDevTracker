# FrogBox infrastructure roadmap (canonical)

This is the single roadmap for the FrogBox development ecosystem:
- GameDevTracker (this repository, the source of truth for architecture, decisions, protocol, integration requirements and verification results)
- `_StarterUnityPack` and `_StarterGodotPack`
- the FrogBoxGames website and its `/dev` monitor
- `GameDevTrackerTest` (the engine-free integration sandbox)

The milestones and constraints below were set by the owner's master commission (2026-12-15). Approved decisions are logged in [DESIGN.md §10](DESIGN.md#10-decision-log). This file records approvals; it doesn't grant them. Status words: **implemented** = code merged on the working branch; **verified** = checked as described in [VERIFICATION.md](VERIFICATION.md); **pending** = not done.

## Milestones

| # | Milestone | Status |
|---|---|---|
| M001 | Initial foundations and architecture reviews | **Done.** GDT 0.1.0 (protocol v1), Unity pack 1.0.0, `/dev` UI (not connected), [architecture review](ARCHITECTURE_REVIEW.md). |
| M002 | Architecture hardening | **Implemented; verified offline and on the web path** (GDT 0.2.0, protocol v2). Release `main` + tag `gdt-v0.2.0` pending owner go-ahead. Details below. |
| M003 | Engine-free integration sandbox and real-world verification | **Next.** |
| M004 | Unity and Godot starter pack integration | Pending |
| M005 | Discovery of all repositories, historical inventory, classification, lifecycle and visibility management | Pending |
| M006 | FrogBox website live monitoring, portfolio, history and statistics | Pending |
| M007 | Pilot rollout, actual engine integration verification, evaluation of local Godot development | Pending |
| M008 | Bulk retrofit of applicable existing repositories | Pending |
| M009 | Infrastructure maintenance, upgrades, optional Android application evaluation | Pending |

## M002: architecture hardening (GDT 0.2.0)

What was asked, mapped to the architecture review's backlog ([ARCHITECTURE_REVIEW.md §9](ARCHITECTURE_REVIEW.md#9-prioritised-remediation-backlog)):

| Item | Review IDs | Status |
|---|---|---|
| Protocol v2: session, project and event records, schemas | C1, A1 | implemented, verified offline + live (web) |
| Reliable session attribution (no pointer guessing; `--session`; `GDT_SESSION_ID` in the form both tools read) | C2, D1 | implemented, verified offline |
| Lifecycle and heartbeat handling (Interrupt keeps the session open, Stop respects running operations, StopFailure / PostToolUseFailure, late async PostToolUse, minimal SessionEnd with a raised budget, consumer `stale` rule) | H1, H2, D4–D7 | implemented, verified offline; SessionEnd timing on Windows pending (M003) |
| Cross-platform hook execution: one dispatcher, WSL-safe | H3, D2, L3 | implemented, verified offline (simulated Git Bash); real Windows pending (M003) |
| Accurate operation and result reporting: build / check / test, succeeded / failed / not_run / dry_run / aborted, exit-code convention 0 / 1 / 3 | C1, D3, M4 | implemented, verified offline + live (web) |
| Permanent, deduplicated history; heartbeats create none | M2, D9, OD-9 (superseded by owner: permanent history) | implemented, verified offline + live (web) |
| Network interruption and recovery (outbox, uncertain-write re-check, no blind creates, retry on any hook) | — | implemented, verified offline (fault injection) |
| Safe, repeatable install / upgrade / uninstall; non-destructive merge of hooks, CLAUDE.md, `.gitattributes`; dry run | H4, D8, S6 | implemented, verified offline on PowerShell 7; Windows PowerShell 5.1 pending (M003) |
| Reporter dry run (`GDT_PUBLISH=dry-run`) and operation dry runs | D3 | implemented, verified offline |
| Stable project ids, public aliases, complete opt-out | H5, D11 | implemented, verified offline |
| Infrastructure version and source commit tracking (`install.json` → `gdt_commit`) | D12 | implemented, verified offline + live |
| Canonical design documentation | — | done: [DESIGN.md](DESIGN.md), [PROTOCOL.md](PROTOCOL.md), [VERIFICATION.md](VERIFICATION.md), [RELEASING.md](RELEASING.md) |
| Reproducible distribution through `main` and release tags; installer pins tags | C4, A6 | installer pinning implemented and verified; **creating `main` and tag `gdt-v0.2.0` waits for the owner's go-ahead** |
| Web reporting, best-effort, no new services | C3, OD-1, S4, S5 | implemented. Verified live in a web session that has GameDevTracker attached. A game-repo web session without it is expected to be refused (M003 check) |
| Shorter CLAUDE.md snippet; minimum Claude Code version documented | M3, M5 | done |
| Smoke tests use the `gdt-test` label | L1 (part) | done; the 7 v1 test issues stay closed and are excluded by rule |
| Wider issue lookup (label-based, 100 per page) | L2 | done |

Not in M002, by scope: Unity pack self-reporting (M004), Godot verification scripts (M004/M007), `/dev` adapter and Worker route (M006), inventory (M005), bulk retrofit wrapper (M008), janitor Action (deferred, OD-4).

## M003: engine-free integration sandbox (next)

Goal: prove GDT 0.2.x on real machines with no engine, in `GameDevTrackerTest` (currently empty), before any engine pack depends on it. The owner runs the real-world tests; Claude prepares and evaluates. Exact steps are in [VERIFICATION.md §3](VERIFICATION.md#3-m003-checklist-real-world).

Exit criteria:
1. The V-checklist passes on Desktop, Laptop and Shadow PC (Windows PowerShell 5.1, Git for Windows).
2. Web: the outcome is recorded for both cases (GameDevTracker attached or not).
3. Fixes are released as `gdt-v0.2.x`, and the sandbox is installed from a tag, not `-AllowUntagged`.

## Interface requirements for later milestones (agreed now, built later)

- **Engine packs (M004):** verification scripts follow the exit-code convention (0 succeeded, 3 not run, other failed), never report dry runs as success, and self-report with `bash .claude/gdt/gdt.sh result --kind build|check|test --result ...` (or `gdt.ps1`) only when `.claude/gdt/` exists **and** `GDT_SESSION_ID` is set. The packs document GDT and may call the installer; they don't vendor GDT files. The Unity pack's reserved `.frogbox/integrations/` becomes a pointer to this repository. The Unity pack needs a `main` branch and tags (its `update-pack.ps1` defaults to `main`, which doesn't exist).
- **Godot (M004/M007):** check or test results only, until build infrastructure is approved in that pack.
- **Inventory (M005):** maps repositories to `project_id` and visibility in a private repository, never here or in FrogBoxGames `public/`.
- **Website (M006):** a cached same-origin route on the existing Worker applies the authority rule, the dedupe and the derived states, and maps to the approved `/dev` view model (add `idle`, `waiting_for_input`, `ended`, `stale`, `operation`, `not_run`, `dry_run`, kinds). No production deployment until approved.

## Constraints for all milestones

- Reporting never blocks development: every hook exits 0.
- No new servers or databases. GitHub Issues stay the store; the website reads through a cached Worker route.
- Nothing private goes into GameDevTracker or FrogBoxGames `public/`: no private repository metadata, credentials, prompts, logs or local paths.
- Every release is tagged, and installers pin tags. Separate versioning and commits per repository.
- Don't modify game repositories or run Unity or Godot builds outside an approved milestone.
- Update this roadmap and the relevant docs at the end of every milestone, and keep implemented, verified and pending clearly apart.
