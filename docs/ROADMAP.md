# FrogBox infrastructure roadmap (canonical)

This is the single roadmap for the FrogBox development ecosystem:
- GameDevTracker (this repository, the source of truth for architecture, decisions, protocol, integration requirements and verification results)
- `_StarterUnityPack` and `_StarterGodotPack`
- the FrogBoxGames website and its `/dev` monitor
- `GameDevTrackerTest` (the engine-free integration sandbox)

The milestones and constraints below were set by the owner's master commission (2026-12-15). Approved decisions are logged in [DESIGN.md §10](DESIGN.md#10-decision-log). This file records approvals; it doesn't grant them. Status words: **implemented** = code merged on the working branch; **verified** = checked as described in [VERIFICATION.md](VERIFICATION.md); **pending** = not done.

## Milestones

Implementation order (owner, 2026-12-15): M001 → M002 → M003 (machine runs continue in parallel) → **M006A** → M004 → M005 → M006 (rest) → M007 → M008 → M009.

| # | Milestone | Status |
|---|---|---|
| M001 | Initial foundations and architecture reviews | **Done.** GDT 0.1.0 (protocol v1), Unity pack 1.0.0, `/dev` UI (not connected), [architecture review](ARCHITECTURE_REVIEW.md). |
| M002 | Architecture hardening | **Done** (approved for release 2026-12-15). Release `gdt-v0.2.0` is commit `c5e14dc`; superseded by `gdt-v0.2.1`. The owner pushes the tags and makes `main` the default branch: sessions can't ([RELEASING.md](RELEASING.md#state-of-the-repository)). Verified offline and on the web path; real-world verification is M003. |
| M003 | Engine-free integration sandbox and real-world verification | **In progress.** GDT 0.2.1 is installed in the sandbox. **Laptop run done** (2026-12-15): automated 48 of 49 passed, manual M1–M9 and M11 passed, M10 pending. The one failure (S8.3) and a `Status.ps1` display defect were faults in the sandbox tools, not in GDT; both are fixed (sandbox commit `018bd40`). Desktop and Shadow PC runs pending. |
| M006A | Live development dashboard (brought forward, 2026-12-15) | **Done; in production** since M007 (2026-12-15): https://frogbox.games/dev/ reads live GameDevTracker data. The owner checked the preview on a phone before the deployment was approved. See [M006A](#m006a-live-development-dashboard) and [VERIFICATION.md §8](VERIFICATION.md#8-m007-operational-rollout). |
| M004 | Unity and Godot starter pack integration; first real projects | **Implemented; controlled pilot ready** (2026-12-15). Unity pack 1.1.1 and Godot pack 1.3.1 install the pinned `gdt-v0.2.2`. **Web reporting verified** with Pocket Pistons (tracker issues 21 and 22), and its startup procedure is standard in GDT 0.2.2. Pilot projects (owner, 2026-12-15): **The Architects (Unity)**, primary, and **Pocket Pistons (Godot)**, secondary, both with tracker-only integrations. Stronghold and the legacy Godot implementation of The Architects keep their integrations with reporting disabled, outside the initial pilot. Engine runs and the first real sessions are the owner's. See [M004](#m004-first-real-project-integration). |
| M005 | Discovery of all repositories, historical inventory, classification, lifecycle and visibility management | Pending |
| M006 | FrogBox website live monitoring, portfolio, history and statistics (the rest, after M006A) | Pending. Repository discovery, portfolio administration and historical statistics, building on M005. |
| M007 | Operational rollout: standard web reporting, final starter packs, production dashboard, portfolio rollout plan | **Implemented** (2026-12-15). Both pilots report to the live dashboard: The Architects from the Shadow PC, Pocket Pistons from Claude Code on the web. The owner checked both on a phone. Web startup is standard in GDT 0.2.2 and in Unity pack 1.1.2 and Godot pack 1.3.2. The dashboard is in production. The portfolio is inventoried, and a rollout plan is drafted privately and **awaiting the owner's approval**; no further game is retrofitted until then. Tags: owner. See [M007](#m007-operational-rollout). |
| M008 | Bulk retrofit of applicable existing repositories | Pending: starts from the M007 rollout plan once the owner approves it. |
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
| Reproducible distribution through `main` and release tags; installer pins tags | C4, A6 | implemented: `main` created; tag `gdt-v0.2.0` made at `c5e14dc`. Pushing the tag and switching the default branch are pending the owner. Installer pinning verified offline, and the sandbox install from the tag worked. |
| Web reporting, best-effort, no new services | C3, OD-1, S4, S5 | implemented. Verified live in a web session that has GameDevTracker attached. A game-repo web session without it is expected to be refused (M003 check) |
| Shorter CLAUDE.md snippet; minimum Claude Code version documented | M3, M5 | done |
| Smoke tests use the `gdt-test` label | L1 (part) | done; the 7 v1 test issues stay closed and are excluded by rule |
| Wider issue lookup (label-based, 100 per page) | L2 | done |

Not in M002, by scope: Unity pack self-reporting (M004), Godot verification scripts (M004/M007), `/dev` adapter and Worker route (M006), inventory (M005), bulk retrofit wrapper (M008), janitor Action (deferred, OD-4).

## M003: engine-free integration sandbox (in progress)

Goal: prove GDT 0.2.x on real machines with no engine before any engine pack depends on it. The owner runs the real-world tests; Claude prepares and evaluates.

| Item | Status |
|---|---|
| Write access for this thread to all five repositories | **Verified**: push access attached for GameDevTracker, GameDevTrackerTest, `_StarterUnityPack`, `_StarterGodotPack` and FrogBoxGames. Only GameDevTracker and GameDevTrackerTest were written to. Sessions can't push tags, create releases or change repository settings (the session's GitHub proxy refuses them), so the owner does those. |
| GameDevTrackerTest prepared from the released infrastructure | **Done**: installed by the release installer from a clean checkout of tag `gdt-v0.2.0`, then upgraded in place to `gdt-v0.2.1` (sandbox commit `de1e480`). `install.json` records the tag and commit. Published as "Tracker Sandbox" with the `gdt-test` label. |
| Engine-free simulated operations | **Done**: `sim/sim.ps1` and `sim/sim.sh` cover succeeded, failed, not run (exit 3), dry run, long-running and aborted runs. Missing-tool not_run comes from the wrapper. |
| Concurrent sessions, unattributed runs, network interruption | **Done**: acceptance scenarios S5 and S7, plus manual M7 and M8 |
| One-command acceptance and Windows instructions | **Done**: `ACCEPTANCE.md`. Setup is one command (`Setup-Machine.ps1`), the automated run is one command (`Run-Acceptance.ps1`, S0–S9), the live view is `Status.ps1`, then 11 manual checks with Claude Code. Results go to `acceptance/results/<machine>.md`. |
| Offline self-test of the runner (PowerShell 7 on Linux, mock GitHub) | **Verified** with 0.2.1: see [VERIFICATION.md](VERIFICATION.md) |
| Real-world runs on Desktop, Laptop, Shadow PC | **Laptop: done** (2026-12-15; Windows PowerShell 5.1, Claude Code 2.1.347): automated 48 passed and 1 failed; manual M1–M9 and M11 passed; M10 (process clean-up) pending. The owner's reviewer inspected the live GitHub records independently and confirmed correct attribution and history. **Desktop, Shadow PC: pending** (owner). |
| Sandbox tool defects from the Laptop run | **Fixed** (GameDevTrackerTest `018bd40`, parse and ASCII checks; `Status.ps1` checked against the real records). (1) S8.3 counted `session_ended` events before asynchronous publication had finished: all three events arrived later. It now polls (bounded, 120 s). (2) `Status.ps1` rendered all sessions as one row, because Windows PowerShell 5.1 returned the JSON array as a single item. API results are now unrolled: one row per session. |
| Web (best effort, never blocks M003) | **Verified** (owner, 2026-12-15) in a Pocket Pistons web session: session activity and commission completion on tracker issues 21 and 22. Standard startup procedure in GDT 0.2.2 ([INTEGRATION.md](INTEGRATION.md#claude-code-on-the-web-standard-startup)). |
| OI-1 concurrent project-result race | **Resolved in 0.2.1, verified offline**. History is authoritative; `latest_results` is a reconciled, self-verifying cache (AD-19, [DESIGN.md §12](DESIGN.md#12-resolved-issues)). `tools/race-repro.sh` went from 5 of 5 lost to 0 lost in every variant. The real-GitHub check is S6 in the Windows acceptance run. |

Exit criteria:
1. The acceptance run (S0–S9) and the manual checks (M1–M11) pass on Desktop, Laptop and Shadow PC (Windows PowerShell 5.1, Git for Windows). The mapping to the review's V and R checks is in [VERIFICATION.md §3](VERIFICATION.md#3-m003-checklist-real-world).
2. Fixes are released as `gdt-v0.2.x` and installed into the sandbox from the tag.
3. OI-1: done in `gdt-v0.2.1`, pending real-world confirmation (S6 passes on the machines).
4. Web: the outcome is recorded when available. It never blocks the milestone.

## M006A: live development dashboard

Goal: connect the existing FrogBoxGames `/dev` dashboard (compact, dark, mobile-first PWA, optimised for a Galaxy S21) to real GameDevTracker data. Deferred by scope: full repository discovery, portfolio administration, historical statistics and starter-pack integration.

| Item | Status |
|---|---|
| Cached same-origin Worker API `/api/gdt/status` (FrogBoxGames `src/worker.js`, `src/gdt.js`): reads protocol v2 records, validates author, label, marker and schema, applies project-record authority, dedupes by `event_id`, pages, derives the latest verified build/check/test per kind from permanent history, derives session states (reader rules) | **Implemented, verified offline** (fake GitHub, 46 checks). Read the real sandbox records correctly (Worker code in Node). |
| Credentials server-side: optional `GITHUB_TOKEN` Worker secret, never returned | **Implemented.** The secret itself is an owner step in Cloudflare. Without it, GitHub's anonymous limit (shared egress IP) makes the API return an honest "unavailable"/"stale". |
| Rate limits, ETags, incremental history reads, coalesced refreshes (30 s with a token), last-known data kept and marked stale on failure; unavailable, stale and empty states distinct | **Implemented, verified offline** |
| Dashboard: attention first (waiting for input, unresponsive, interrupted, failed latest results), projects and machines views, concurrent sessions, running operations, latest B/C/T, recent history, sync time; PWA kept | **Implemented, verified** in Chromium at 360×700 (57 checks) and on screenshots of real sandbox data |
| Production excludes `gdt-test` records; `/dev/?sandbox` is the deliberate sandbox verification mode (distinct banner); `?demo` stays simulated | **Implemented, verified offline** |
| Cloudflare preview of `claude/dev-dashboard` | See [VERIFICATION.md §5](VERIFICATION.md#5-m006a-live-dashboard) |
| Owner's check of the preview on the phone | **Pending** (owner) |
| Production deployment (merge FrogBoxGames `claude/dev-dashboard` into `main`) | **Pending**: only after the owner's approval |

Exit criteria: the owner has verified the preview on the phone (sandbox mode shows the real test activity, live mode shows no test records), and production is deployed only after that approval.

## M004: first real project integration

Goal: the released GDT 0.2.1 in both starter packs and in the pilot projects, so that sessions, commissions, compile checks, tests and builds are reported with no reporting commands from the owner. Out of scope: repository discovery, historical statistics, project administration and bulk migration (M005, M006, M008).

| Item | Status |
|---|---|
| **Unity pack 1.1.0** (`_StarterUnityPack` `main`, `682690e`): `.frogbox/integrations/gamedevtracker.json` pins `gdt-v0.2.1`; `.frogbox/scripts/tracker.ps1` runs that release's own installer (`-Name`, `-DryRun`, `-Disable`, `-Enable`); `install.ps1 -TrackerName "<alias>"`; upgrades move an installed tracker to the pin; `check.ps1` and `build.ps1` report themselves in tracked Claude sessions | **Implemented, verified offline**: Test-Pack 109 checks in PowerShell 7 on Linux, including self-reporting through a fake reporter and a real tracker install from the tag. End to end with the GitHub tag and the real reporter (publishing in dry-run mode): a tracked compile check without Unity was recorded as `not_run`; a dry run was not recorded. **Not run** in Unity or in Windows PowerShell 5.1. |
| **Godot pack 1.3.0** (`_StarterGodotPack` `main`, `6f792b1`): `tools/tracker.ps1` and its pin; guideline 11 (tests via `gdt run --kind test`, validation as `check`, exports only when approved) | **Implemented, verified** in PowerShell 7: install into a scratch game, idempotent re-run, refuses a folder without `project.godot` (so never the pack itself) |
| Versioned distribution: `main`, `VERSION` and `CHANGELOG` in both packs; release tags `v1.0.0`, `v1.1.0`, `v1.1.1` (Unity) and `v1.3.0`, `v1.3.1` (Godot) | `main` pushed for both. **Tags and the Unity pack's default branch: owner** (the session proxy refuses tag pushes and settings changes) |
| **Pilot change** (owner, 2026-12-15) | Primary Unity pilot: **The Architects (Unity)**. Secondary Godot pilot: **Pocket Pistons**. The Godot repository of The Architects is the legacy implementation. Stronghold and that legacy repository keep their integrations, with reporting disabled, and are excluded from the initial pilot. |
| **The Architects (Unity)**, primary pilot: tracker-only integration on its current development branch, public alias "The Architects" | **Implemented** with the release installer. Idempotent; existing plugin setting, instructions and Git attributes kept. Its Unity CLI tools don't return reliable exit codes, so its `CLAUDE.md` tells Claude to record the compile, test and build outcomes it observed with `gdt result`, not `gdt run`. |
| **Pocket Pistons (Godot)**, secondary pilot: tracker-only integration on its development branch, public alias "Pocket Pistons" | **Implemented** with the release installer; pushed with `[skip ci]` (no workflow run). The headless GUT tests run through `gdt run --kind test`; GUT exits non-zero on failure. |
| Stronghold (Unity), outside the initial pilot | Integration installed (alias "Stronghold", same `gdt result` approach), **reporting disabled** (`enabled: false`). Re-enable with the installer's `-Enable`. |
| The Architects, legacy Godot implementation, outside the pilot | Integration installed, **reporting disabled**. Its alias is also "The Architects", so give it a distinct alias (`-PublicName`) before any re-enable. |
| **Web reporting: standard startup** (owner, 2026-12-15). Procedure: a single-repository web session; hooks initialize normally; Claude attaches GameDevTracker once (push access, `add_repo`), runs `gdt.sh flush`, and later hooks publish automatically | **Verified** by the owner with Pocket Pistons (issues 21 and 22: session activity and commission completion). **Implemented as standard** in GDT 0.2.2 (release commit `2267a21`): the managed `CLAUDE.md` block tells Claude to do it on its first turn, without retrying when attaching is unavailable. Both packs pin `gdt-v0.2.2`: Unity 1.1.1 (`2b67a88`), Godot 1.3.1 (`66fb49e`). Pocket Pistons upgraded to 0.2.2 (tracker-only). The Architects (Unity) stayed on 0.2.1 until its upgrade to 0.2.2 in M007. **Tag `gdt-v0.2.2`: owner.** |
| Dashboard readiness (FrogBoxGames preview) | **Verified**: `auth: token`, live mode shows no `gdt-test` records, sandbox mode shows only them, and the Worker (46) and UI (57) suites pass again. Pocket Pistons has since reported from the web (issues 21 and 22). |
| First real sessions: The Architects (Unity) first, then Pocket Pistons | **Pending** (owner) |
| M003 Desktop and Shadow PC runs, M10 process clean-up | **Still pending**, in parallel. They don't block the pilot. |

Exit criteria:
1. A real session of The Architects (Unity) appears in the dashboard's live mode with the right activity, and its recorded compile and test outcomes (and build, when one is run) match what happened.
2. The same for Pocket Pistons (GUT tests).
3. On Windows PowerShell 5.1, a pack install or upgrade with reporting behaves as documented (one project per pack).

## M007: operational rollout

Commission (owner, 2026-12-15): both pilots report to the live dashboard (owner verified on a phone), so roll out operationally. Out of scope: further retrofits before the owner approves the list, gameplay changes, engine builds, new credentials or services.

| Item | Status |
|---|---|
| **Standard web startup** in the canonical guidelines and both packs: start a single-repository session; Claude attaches GameDevTracker once and runs the initial flush; later hooks publish on their own. Best-effort | **Implemented**: GDT 0.2.2 managed `CLAUDE.md` block ([INTEGRATION.md](INTEGRATION.md#claude-code-on-the-web-standard-startup), [MACHINE_SETUP.md §3](MACHINE_SETUP.md), [DESIGN.md §8](DESIGN.md)). Both pilots are on 0.2.2 (tracker-only upgrades). **Verified** on the web with Pocket Pistons (issues 21 and 22). Claude doing it unprompted in a new web session is **pending** the next web session. |
| **Starter packs, final releases**: Unity pack **1.1.2** (`main` `f12adae`), Godot pack **1.3.2** (`main` `6a925a7`). Both pin `gdt-v0.2.2`, carry the web startup through the tracker's block and link the GDT machine setup | **Implemented**. Unity Test-Pack passed (with a local `gdt-v0.2.2`). Godot bootstrap verified in a scratch game. **Tags `v1.0.0`–`v1.1.2` (Unity) and `v1.3.0`–`v1.3.2` (Godot), and the Unity pack's default branch: owner** ([RELEASING.md](RELEASING.md)). |
| **Production dashboard** (deployment approved by the owner): the verified M006A implementation merged into FrogBoxGames `main` (fast-forward) | **Deployed and verified** (Workers Builds; [VERIFICATION.md §8](VERIFICATION.md#8-m007-operational-rollout)): `/dev/` works; `auth: token`; the real projects show; sandbox records are excluded by default; the public site is byte-identical before and after. |
| **Portfolio inventory and rollout plan**: game title, engine, current development branch, tracker installation, reporting state, required integration changes | **Done, private**: 58 repositories (52 inventoried, 6 infrastructure left out). 40 are Unity or Godot projects (6 Unity, 34 Godot): 4 have the tracker and 36 don't. 10 are not games or have no engine, and 2 are empty. The plan is kept in a private repository, never here. It proposes three waves by recent activity and lists the owner's decisions (public aliases, duplicate titles, engine twins, Stronghold). **No retrofit until the owner approves the list.** |
| Stronghold | Its new active development branch was cut before the disable commit, so it is **reporting** (0.2.1) from the laptop. Left untouched during active local development; the owner decides whether it stays in or is disabled afterwards. |
| The Architects (Unity) on 0.2.2 | **Implemented** (tracker-only upgrade; the owner pulls it locally). |

Exit criteria:
1. The owner approves (or trims) the rollout list. The approved waves are retrofitted as M008.
2. The release tags are pushed, so pack installs from GitHub reach the tracker step.
3. A new web session follows the standard startup without being asked.

## Interface requirements for later milestones (agreed now, built later)

- **Engine packs (M004, implemented):** the Unity pack meets this by re-running `check.ps1`/`build.ps1` once through `gdt run`, which records the running operation as well as the outcome. Projects whose tools have no reliable exit codes record the observed outcome with `gdt result` instead. Original requirement: verification scripts follow the exit-code convention (0 succeeded, 3 not run, other failed), never report dry runs as success, and self-report with `bash .claude/gdt/gdt.sh result --kind build|check|test --result ...` (or `gdt.ps1`) only when `.claude/gdt/` exists **and** `GDT_SESSION_ID` is set. The packs document GDT and may call the installer; they don't vendor GDT files. The Unity pack's reserved `.frogbox/integrations/` becomes a pointer to this repository. The Unity pack needs a `main` branch and tags (its `update-pack.ps1` defaults to `main`, which doesn't exist).
- **Godot (M004/M007):** check or test results only, until build infrastructure is approved in that pack.
- **Inventory (M005):** maps repositories to `project_id` and visibility in a private repository, never here or in FrogBoxGames `public/`.
- **Website (M006A, in production since M007):** a cached same-origin route on the existing Worker derives latest results from permanent history (OI-1), applies the authority rule, the dedupe and the derived states, and maps to the `/dev` view model. The rest of M006 (portfolio, statistics) builds on M005's inventory.

## Constraints for all milestones

- Reporting never blocks development: every hook exits 0.
- No new servers or databases. GitHub Issues stay the store; the website reads through a cached Worker route.
- Nothing private goes into GameDevTracker or FrogBoxGames `public/`: no private repository metadata, credentials, prompts, logs or local paths.
- Every release is tagged, and installers pin tags. Separate versioning and commits per repository.
- Don't modify game repositories or run Unity or Godot builds outside an approved milestone.
- Update this roadmap and the relevant docs at the end of every milestone, and keep implemented, verified and pending clearly apart.
