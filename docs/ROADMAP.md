# FrogBox infrastructure roadmap (canonical)

This is the single roadmap for the FrogBox development ecosystem:
- GameDevTracker (this repository, the source of truth for architecture, decisions, protocol, integration requirements and verification results)
- `_StarterUnityPack` and `_StarterGodotPack`
- the FrogBoxGames website and its `/dev` monitor
- `GameDevTrackerTest` (the engine-free integration sandbox)

The milestones and constraints below were set by the owner's master commission (2026-12-15). Approved decisions are logged in [DESIGN.md §10](DESIGN.md#10-decision-log). This file records approvals; it doesn't grant them. Status words: **implemented** = code merged on the working branch; **verified** = checked as described in [VERIFICATION.md](VERIFICATION.md); **pending** = not done.

## Milestones

Implementation order (owner, 2026-12-15): M001 → M002 → M003 (machine runs continue in parallel) → **M006A** → M004 → M005 → M006 (rest) → M007 → M008 → M009. M009 and M010 were re-scoped together by the owner on 2026-12-16 (history and portfolio administration), followed by M011 (the living portfolio) the same day, and by **M012 (development and project intelligence), the final planned infrastructure milestone** (owner, 2026-12-16; it absorbs the useful parts of the earlier M012 and M013 ideas, and M013 is removed). After M012 the infrastructure is in **maintenance mode**: no further development is planned ([OPERATIONS.md](OPERATIONS.md#maintenance)).

| # | Milestone | Status |
|---|---|---|
| M001 | Initial foundations and architecture reviews | **Done.** GDT 0.1.0 (protocol v1), Unity pack 1.0.0, `/dev` UI (not connected), [architecture review](ARCHITECTURE_REVIEW.md). |
| M002 | Architecture hardening | **Done** (approved for release 2026-12-15). Release `gdt-v0.2.0` is commit `c5e14dc`; superseded by `gdt-v0.2.1`. The owner pushes the tags and makes `main` the default branch: sessions can't ([RELEASING.md](RELEASING.md#state-of-the-repository)). Verified offline and on the web path; real-world verification is M003. |
| M003 | Engine-free integration sandbox and real-world verification | **Closed by M008.** The laptop run is done (2026-12-15): 48 of 49 automated checks passed, plus manual M1–M9 and M11; its one failure was in the sandbox tools, since fixed. The remaining Desktop and Shadow PC runs are replaced by ordinary use: the pilots report from the laptop, the Shadow PC and the web. Optional later: M10. |
| M006A | Live development dashboard (brought forward, 2026-12-15) | **Done; in production** since M007 (2026-12-15): https://frogbox.games/dev/ reads live GameDevTracker data. The owner checked the preview on a phone before the deployment was approved. See [M006A](#m006a-live-development-dashboard) and [VERIFICATION.md §8](VERIFICATION.md#8-m007-operational-rollout). |
| M004 | Unity and Godot starter pack integration; first real projects | **Implemented; controlled pilot ready** (2026-12-15). Unity pack 1.1.1 and Godot pack 1.3.1 install the pinned `gdt-v0.2.2`. **Web reporting verified** with Pocket Pistons (tracker issues 21 and 22), and its startup procedure is standard in GDT 0.2.2. Pilot projects (owner, 2026-12-15): **The Architects (Unity)**, primary, and **Pocket Pistons (Godot)**, secondary, both with tracker-only integrations. Stronghold and the legacy Godot implementation of The Architects keep their integrations with reporting disabled, outside the initial pilot. Engine runs and the first real sessions are the owner's. See [M004](#m004-first-real-project-integration). |
| M005 | Discovery of all repositories, historical inventory, classification, lifecycle and visibility management | **Delivered by M010 and M011:** lifecycle, visibility and exclusion (M010); automatic discovery and synchronisation, classification and GitHub history (M011, approved, merged). |
| M006 | FrogBox website live monitoring, portfolio, history and statistics (the rest, after M006A) | **History delivered by M009, portfolio by M010, release and build links by M011, statistics by M012.** |
| M007 | Operational rollout: standard web reporting, final starter packs, production dashboard, portfolio rollout plan | **Implemented** (2026-12-15). Both pilots report to the live dashboard: The Architects from the Shadow PC, Pocket Pistons from Claude Code on the web. The owner checked both on a phone. Web startup is standard in GDT 0.2.2 and in Unity pack 1.1.2 and Godot pack 1.3.2. The dashboard is in production. The portfolio is inventoried, and a rollout plan is drafted privately and **awaiting the owner's approval**; no further game is retrofitted until then. Tags: owner. See [M007](#m007-operational-rollout). |
| M008 | Operational readiness (owner, 2026-12-15; replaces "bulk retrofit") | **Done** (2026-12-16). GDT 0.2.3, Unity pack 1.2.0, Godot pack 1.4.0, mandatory GitHub convention, dashboard B/C/T legend, reliability review of the reporting games, updated private inventory, adoption prompt, [operations handover](OPERATIONS.md). Games adopt one at a time when development resumes; there is no bulk retrofit. Owner actions below. See [M008](#m008-operational-readiness). |
| M009 | Expandable activity history (owner, 2026-12-16; replaces the "maintenance" slot, maintenance continues) | **Approved by the owner (2026-12-16), merged to the website's `main`, in production.** See [M009 + M010](#m009--m010-history-and-portfolio-administration). |
| M010 | Private portfolio administration in the FrogBox Dev Center (owner, 2026-12-16) | **Approved by the owner (2026-12-16) after signing in with Cloudflare Access; merged to the website's `main`, in production behind Access.** Deploying the build with the refreshed inventory is an owner action. See [M009 + M010](#m009--m010-history-and-portfolio-administration). |
| M011 | The living portfolio: automatic GitHub synchronisation, stable identities, classification, GitHub history and project timeline, releases and builds, sign-out (owner, 2026-12-16) | **Done; in production** (owner, 2026-12-16: fully accepted and operational, including the 15-minute synchronisation, private repository access and persistent settings). See [M011](#m011-the-living-portfolio). |
| M012 | Development and project intelligence: statistics, commission headlines, upcoming milestones, project artwork, detection fixes, maintenance runbook (owner, 2026-12-16). **Final planned infrastructure milestone.** | **Done: in production** (2026-12-16). GDT 0.2.4, Unity pack 1.3.0, Godot pack 1.5.0 prepared (tags and pack merges: owner). See [M012](#m012-development-and-project-intelligence-final). |
| Maintenance | No planned development. Fixes only, through ordinary commissions | **Active since 2026-12-16.** Fixes so far: iPhone expandable sections (deployed); [privacy hotfix](#privacy-hotfix-2026-12-17) (2026-12-17); [public build sharing](#public-build-sharing-2026-12-17) (2026-12-17) ([OPERATIONS.md](OPERATIONS.md#maintenance)). |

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

## M008: operational readiness

Commission (owner, 2026-12-15): the concept is proven (Stronghold, Chicago 1932, The Architects and Pocket Pistons reported from the laptop, the Shadow PC and the web). Consolidate the infrastructure for everyday development and enter maintenance mode. No gameplay changes, game builds, extensive test suites, new credentials or services, or speculative functionality.

| Item | Status |
|---|---|
| **Production dashboard**: authenticated live data, mobile layout, synchronization, status accuracy | **Verified** at https://frogbox.games/dev/: live mode, `auth: token`, sandbox excluded, synced, five real projects. Chicago 1932's real check and build show as passed; its earlier dry run doesn't count. Public site unchanged ([VERIFICATION.md §9](VERIFICATION.md#9-m008-operational-readiness)). |
| **B · C · T explanation** and small usability fixes: collapsed legend (passed, failed, not reported yet; dry, not-run and interrupted runs never count) and accessible result badges | **Implemented and verified** on the new Worker version (phone width, no overflow, no errors; UI suite 57/57, smoke 70/70). **Not yet live:** Cloudflare built the version but did not promote it to production (owner action 2). |
| **Tracker reliability** (GDT 0.2.3) | **Implemented, verified offline** (sh 68/0, ps1 66/0, install 40/0). Interrupted or killed commands record `aborted`, never `failed`, so they can't replace a verified result. A session first seen outside `SessionStart` (the installing session) still records its start. Already correct before 0.2.3: only `succeeded`/`failed` update B/C/T, each kind independently; dry runs and `not_run` never do. |
| **Review of the reporting games** (Stronghold, Chicago 1932, The Architects, Pocket Pistons) | **Done, read-only**: configuration, alias, all ten hooks, machine attribution (laptop, shadow, web) and commission completion (Pocket Pistons) are correct. Deferred changes (tracker upgrade to 0.2.3, GitHub workflow block, one pack-script note) are recorded privately and applied with the adoption prompt when each game resumes. Their branches are being developed in other sessions, so none was modified. |
| **GitHub development convention** (mandatory) | **Implemented**: [DEVELOPMENT_CONVENTION.md](DEVELOPMENT_CONVENTION.md) (canonical, with a `CLAUDE.md` short form), Unity pack shared guidelines `## Git (mandatory)`, Godot pack guideline 12. One sync check per commission. |
| **Starter packs, final**: Unity pack **1.2.0** (`main` `cd374eb`), Godot pack **1.4.0** (`main` `4b19158`), both pinning `gdt-v0.2.3` | **Verified**: Unity Test-Pack passed (install into an existing project keeps its settings and rules; upgrade and re-run change nothing). Godot: install at 0.2.2, upgrade to 0.2.3 (only reporter files change, `project_id` kept), re-run changes nothing. **Tags: owner.** |
| **Claude Code on the web** | Unchanged and standard since 0.2.2: the managed block has Claude attach GameDevTracker once and flush. Nothing more can be automated without credentials: attaching is a Claude tool, not a hook. |
| **Portfolio adoption**: updated private inventory (title, engine, dev branch, infrastructure version, tracker status, required changes) and a standard adoption prompt | **Done**: [ADOPTION.md](ADOPTION.md). The inventory is private (counts: 40 games; 5 reporting, 1 disabled; 20 active and 15 inactive without the tracker). |
| **Operations handover** | **Done**: [OPERATIONS.md](OPERATIONS.md). |

### Owner actions

**Blockers** (something doesn't work until done):
1. **Push the tracker tags** `gdt-v0.2.2` and `gdt-v0.2.3` ([RELEASING.md](RELEASING.md#state-of-the-repository)). Both packs and the adoption prompt install `gdt-v0.2.3`.
2. **Promote the dashboard to production.** Workers Builds builds each push to `main` but no longer deploys it: production still serves the M007 version. Cloudflare → Workers & Pages → frogbox-games:
   - **Deployments**: deploy the newest version, or run `npx wrangler versions deploy` in a FrogBoxGames clone and pick the newest version.
   - **Settings → Build**: make sure the production branch is `main` and the deploy command is `npx wrangler deploy`, so later pushes deploy again.

**To finish the release** (installs from `main` work meanwhile):

3. Push the pack tags:
   - Unity: `v1.0.0`, `v1.1.0`, `v1.1.1`, `v1.1.2`, `v1.2.0`;
   - Godot: `v1.3.0`, `v1.3.1`, `v1.3.2`, `v1.4.0`.

**Optional:**
- Make `main` the default branch of GameDevTracker and the Unity pack.
- Create GitHub releases.
- Resolve Cloudflare Web Analytics vs the site's CSP (6 smoke checks).
- When resuming each reporting game, run the adoption prompt; it applies the deferred changes.

### Outstanding verification (by ordinary use)

- A new web session follows the standard startup unprompted.
- On Windows, `commission completed` and results carry the session: `GDT_SESSION_ID` reaches Bash and PowerShell tool commands. If not, `gdt` says "no known session".
- First Unity results recorded with `gdt result` (The Architects, Stronghold) and a Godot GUT run through `gdt run` (Pocket Pistons).
- An interrupted run on Windows showing as aborted (0.2.3); Windows PowerShell 5.1 executing the 0.2.3 reporter.

## M009 + M010: history and portfolio administration

Commission (owner, 2026-12-16): extend the dashboard's history (M009) and add a private, authenticated portfolio administration (M010) to the FrogBox Dev Center. The public live dashboard stays open without sign-in. No gameplay changes, no changes to game repositories, tracker compatibility kept, no paid infrastructure or new credentials without approval. Deploy to a preview for approval before production.

Implementation: FrogBoxGames branch `claude/dev-center` (Worker, pages and tests), merged into FrogBoxGames `main` on 2026-12-16 after the owner's approval. Architecture: [DESIGN.md §13](DESIGN.md#13-dev-center-website). Operations: [OPERATIONS.md](OPERATIONS.md#history-and-administration).

| Item | Status |
|---|---|
| **History API** `GET /api/gdt/history`: authoritative tracker events (no reconstruction), read per project record only on demand, cached and then read incrementally; filters project, machine, event type (build, check, test, session started/ended, commission) and date range; newest-first cursor paging | **Implemented, verified offline** (fake GitHub: paging returns every event once, in order; each filter; incremental reads; status refreshes never read it) and **on the preview** with the real records |
| **Live page**: compact 8 rows by default, day headers, every event expands to its published details (times, duration, exit code, trigger or reason, milestone, reporter version, link to the record); *Show more* adds rows from the status data, then loads older events; *Show all* opens the History page | **Implemented, verified** in Chromium at 360×700 and on the preview |
| **History page** (`/dev/#history`): filters, *Load older*, *Load all*; mobile layout | **Implemented, verified** (same) |
| **Primary navigation** Live / History / Admin, data-driven for later views | **Implemented** |
| **Administration** `/dev/admin/` and `/api/admin/portfolio`: Cloudflare Access sign-in (no own passwords), verified again in the Worker (signature, issuer, audience, expiry, optional e-mail allow-list); closed when not configured | **Implemented, verified offline** (forged, expired, wrong-audience and wrong-issuer tokens refused; page and API closed without configuration) and **on the preview** (closed: Access not configured yet); **verified by the owner** with real Cloudflare Access sign-in; production admin paths verified closed without sign-in |
| **Portfolio**: every inventoried game repository, with or without the tracker, plus tracker projects not in the inventory; title, repository link, visibility, engine, development branch, latest activity (commit, push, tracker), tracker state and version, starter pack, lifecycle, dashboard visibility, note; unknown shown as unknown, never as "no"; counts as quick filters, search, filters | **Implemented, verified offline and in the browser** (local sign-in bypass) |
| **Owner settings** (lifecycle Active, Shelved, Inactive, Done, Closed, Abandoned; private multi-line note with last-edit time and conflict check; hide from / show on the public dashboard; exclude from / restore to the portfolio), stored in Cloudflare D1 (free plan), never in GitHub; tracker activity never changes them | **Implemented, verified offline** (fake D1: persistence across refreshes and cold starts, stale note edit refused) |
| **Public visibility**: hidden projects removed from every public response (status and history, options included); closed if the settings can't be read | **Implemented, verified offline** |
| **Inventory snapshot** (private, FrogBoxGames `data/`) with its generator; tracker linked by project id | **Implemented** (52 repositories, 2026-12-16); **refreshed** after the owner's adoptions: tracker installed in 21, not installed in 29, unknown 2 (empty or unreadable); tracker versions 0.2.3 ×15, 0.2.2 ×2, 0.2.1 ×4 |
| Owner's usability check and approval | **Done** (owner, 2026-12-16: Access sign-in, administration, lifecycle changes, note kept after a browser refresh) |
| Merge into the website's `main`, all earlier `main` work kept | **Done** (merge tree identical to the approved branch; the only later change is the refreshed inventory file) |
| Production | **Live** with the M009/M010 code (public assets identical to `main`; history API answers; administration behind Access). Deploying the latest `main` build, which carries the refreshed inventory, is **pending** (owner, action 4) |

### Owner actions

Actions 1 to 3 are done (owner, 2026-12-16).

1. **Sign-in for the administration** (Cloudflare Zero Trust, free plan): create a self-hosted Access application for the Dev Center administration paths on the production domain and on the preview URLs, allowing only the owner (one-time PIN by e-mail needs no extra credentials). Then set the Worker variables `ACCESS_TEAM_DOMAIN`, `ACCESS_AUD` and, optionally, `ADMIN_EMAILS`, and rebuild the preview. Exact steps: FrogBoxGames `docs/DEV-DASHBOARD.md`.
2. **Check the settings database**: the build creates the D1 database `frogbox-portfolio` automatically. If the administration says *Settings unavailable*, create it as described there.
3. **Review the preview** on the phone (history, then the administration once signed in) and approve.
4. **Promote to production**: the merge is done; builds of `main` upload a version without deploying it (as in M008), so deploy the latest `main` version (Cloudflare dashboard, Workers, the website Worker, Deployments) and check the administration's counts afterwards. Access, Worker variables (kept by the configuration) and the settings database (bound by name) carry over unchanged. Exact steps: FrogBoxGames `docs/DEV-DASHBOARD.md`.
5. Decide which non-game repositories to exclude (the inventory lists every repository except infrastructure) and set lifecycles. Nothing is excluded or set by default.

### Known limitations

- Hiding a project only affects the Dev Center: tracker records remain public GitHub issues in this repository.
- The inventory is a snapshot; run the generator to refresh it. Private repositories show their last commit from the snapshot only.
- Settings are keyed by repository name (or by tracker project id for projects outside the inventory); renaming a repository detaches its settings.
- The preview and production share the settings database.
- A hidden project disappears from public responses within about a minute on other Worker instances.

## M011: the living portfolio

Commission (owner, 2026-12-16): turn the administration into an automatically maintained portfolio. Discover every repository (public and private, new, renamed, archived, deleted), detect engines, starter packs and tracker installations, key settings by immutable GitHub id, synchronise on a schedule within the free plan, classify repositories, collect GitHub history separately from tracker events, show a timeline per project, show releases and builds, and add sign-out. Never publish private repository information, never reconstruct sessions, commissions, hours or results from GitHub, never infer a lifecycle from inactivity. Keep the settings database, owner settings, Access configuration and Worker variables. Preview first.

Implementation: a website preview branch (Worker, administration page, tests), merged into the website's `main` on 2026-12-16 after the owner's approval (merge tree identical to the approved preview). Architecture: [DESIGN.md §13](DESIGN.md#13-dev-center-website), decisions AD-23 to AD-26. Operations: [OPERATIONS.md](OPERATIONS.md#history-and-administration).

| Item | Status |
|---|---|
| **Discovery**: the account's repositories with conditional requests; new, renamed (same id), archived, re-listed, missing (only after a complete list), not visible (private repositories the token can't read) | **Implemented, verified offline** |
| **Detail scan** (GraphQL): id, URL, visibility, creation, engine and version (Unity, Godot, Unreal, GameMaker, Defold, LÖVE, Bevy, web engines; non-game otherwise), game title, default and development branch, latest commit and push, starter pack and tracker version per branch, adoption commits, releases and assets, workflows | **Implemented, verified offline**; queries validated against GitHub's published GraphQL schema |
| **Identity migration** to GitHub ids: copy legacy rows to id keys, never delete; dual-write on save; reads merge every key of a project | **Implemented, verified offline** (idempotent over repeated runs; lifecycle, note, timestamps, visibility, exclusion and tracker id preserved; rename keeps settings; previous version's keys kept in step). Run against the real settings database on the preview (shared with production), **reviewed by the owner** |
| **Synchronisation**: Cron Trigger every 15 minutes plus Sync now; lock; bounded batches (8 detail, 4 builds, 3 history); ETags; rate-limit stop; smaller batch after a stopped run; never on page load | **Implemented, verified offline.** The schedule runs only on the deployed production version and must be applied once (owner action 2) |
| **Sync panel**: last success, state, schedule, counts, pending, token access, history coverage, migration, GitHub limit, failures, stale data | **Implemented, verified in the browser** (local) |
| **Classification** (Game, Prototype, Non-game application, Asset library, Infrastructure, Unclassified): automatic proposal, owner override, review filter for new repositories; Total games counts games and prototypes only; independent of lifecycle, visibility and exclusion | **Implemented, verified offline and in the browser** |
| **GitHub history**: creation, commits (deduplicated across branches, incremental, coverage and gaps shown), milestone tags, releases, adoption, Actions outcomes; stored apart from tracker events | **Implemented, verified offline** |
| **Project timeline**: GitHub, tracker and owner-change sources labelled; filters; Load older; coverage note; notes preserved | **Implemented, verified offline and in the browser** |
| **Releases and builds**: latest release (version, date, notes, assets, platforms where the file name says so), direct or GitHub-authenticated links; Actions artifacts marked temporary or expired; nothing shown that GitHub doesn't list | **Implemented, verified offline and in the browser** |
| **Rollout tracking**: games on the latest tracker and pack versions (latest read from each pack repository) | **Implemented, verified offline** |
| **Sign-out and signed-in e-mail**; sign-out on the current hostname | **Implemented, verified in the browser** and by the owner on the preview |
| **Protection**: new endpoints need the Access token; Sync now needs the same origin and a custom header; public pages and APIs never read synchronised data | **Implemented, verified offline**; on the preview every path redirects to Access sign-in; in production the new admin paths redirect to Access sign-in |
| Preview build | **Done** (Workers Builds succeeded) |
| Owner's review and approval | **Done** (owner, 2026-12-16: preview reviewed, new functionality verified) |
| Merge into the website's `main` | **Done** (earlier `main` fully contained; all suites pass on the merge; `main` build succeeded, version uploaded, not deployed) |
| Production deployment and 15-minute schedule | **Done** (owner, 2026-12-16) |

### Owner actions (done)

All done (owner, 2026-12-16): review, merge, deployment, schedule and private repository access.

1. **Deploy** the latest `main` version of the website Worker (its builds upload a version without deploying it, as in M008 and M010).
2. **Apply the 15-minute schedule once**: version uploads don't change Cron Triggers, so run `npx wrangler triggers deploy` from a signed-in checkout of `main`, or add the Cron Trigger `*/15 * * * *` in the Worker's Trigger Events settings. Until then production synchronises only with *Sync now*.
3. **Check**: the public dashboard loads without sign-in, the administration asks for sign-in, and within 15 minutes the sync panel's last run says *automatic*.
4. Optional, if not done yet: give the existing `GITHUB_TOKEN` read-only *Metadata*, *Contents* and *Actions* on all repositories, so private repositories synchronise (no new credential).

Exact steps: FrogBoxGames `docs/DEV-DASHBOARD.md`. Access applications, both authorised e-mail addresses, Worker variables and the settings database are unchanged and need no action.

### Known limitations

- Cron Triggers run only for the deployed version, and only once applied (owner action 2); previews synchronise only with *Sync now*.
- Private repositories need the token's read access (action 1).
- Commit history is collected 3 repositories per run (up to 50 new commits per changed branch, 3 branches per repository, 100 older commits per run). Large histories fill in over hours to days; the panel and the timeline show coverage and gaps. Only the 20 newest tags, 5 releases, 20 Actions runs and 20 artifacts per repository are read.
- Commits on branches other than the development, default and most recently committed branches are not read.
- Platforms are known only where an asset's file name names one.
- A repository deleted from GitHub stays listed as missing with its settings; nothing is deleted.
- The free plan's CPU limit per run is the tightest constraint; a run stopped by it saves nothing and the next run uses a smaller batch.

## M012: development and project intelligence (final)

Commission (owner, 2026-12-16): the Dev Center observes and supports development without new owner-maintained processes. One compact statistics page; private commission headlines per session; the next planned milestones per project; optional project artwork; fixes for wrong or stale repository detection; lightweight conventions in this repository and both packs; a maintenance runbook. Out of scope: favourites, priorities, intentions, manual tasks or next actions, tags, catalogues, advanced analytics, token estimates, remote launching, automatic commissioning, other project-management systems. Preview first; maintenance mode afterwards.

Architecture: [DESIGN.md §13](DESIGN.md#13-dev-center-website), decisions AD-27 to AD-30. Conventions: [DEVELOPMENT_CONVENTION.md](DEVELOPMENT_CONVENTION.md#dev-center-conventions-m012).

| Item | Status |
|---|---|
| **Statistics page** (signed in): recorded session time and time with a session open (overlaps once), commissions, projects worked on, verified builds (success rate, average and median duration), checks and tests, GitHub commits and Actions runs, activity over time, machines, 12-month calendar, per-project table; filters for period (7/30/90 days, all, custom), project and machine; tracker and GitHub sources labelled | **Implemented, verified offline and in the browser** (local) |
| **Commission headlines**: GDT 0.2.4 `gdt headline` encrypts the headline for the Dev Center (RSA-OAEP) and publishes only ciphertext in the session record; the administration decrypts; shown per project and session, and on the Live page in the owner's browser; older reporters unaffected | **Implemented, verified offline** (both reporters, Worker, browser). Real sessions: after the tag and the production deployment |
| **Upcoming milestones** from `docs/MILESTONES.md` (`## Current`, `## Planned`), next three per project; omitted where there is none | **Implemented, verified offline.** No game follows the convention yet (adopted during ordinary development) |
| **Project artwork** (`.frogbox/icon.*`, `.frogbox/gameplay.*`): list icon and expanded screenshot, private endpoint, placeholders | **Implemented, verified offline and in the browser.** No game has artwork yet (no retrofit) |
| **Detection fixes**: development branch chosen by newest commit (GitHub lists branches by name, which made pack, engine and tracker versions stale and the Godot pack's latest version unknown); empty repositories shown as empty, unreadable ones as scan errors; one forced rescan | **Implemented, verified offline**; real data checked read-only (below) |
| **Conventions** in [DEVELOPMENT_CONVENTION.md](DEVELOPMENT_CONVENTION.md#dev-center-conventions-m012), the tracker's `CLAUDE.md` block, Unity pack 1.3.0 and Godot pack 1.5.0 | **Implemented.** Pack branches prepared; merge and tags: owner |
| **Maintenance runbook**: backup and recovery, deployment and rollback, synchronisation failures, credential renewal, free-plan limits, data integrity (website repository, private) | **Implemented** |
| Preview build, protected by Access | **Done** |
| Owner's review and approval | **Done** (2026-12-16) |
| Merge into the website's latest `main` (keeping the iPhone expandable-section hotfix and the footer link); configuration, sign-in, database and the 15-minute schedule unchanged; regression suites passed; `main` build succeeded | **Done** (2026-12-16) |
| Production deployment | **Done** (2026-12-16; headline key installed) |
| Tag `gdt-v0.2.4`, pack merges and tags | **Pending** (owner, below) |

**Infrastructure issues investigated** (read-only against GitHub; no game repository changed):
- A repository the dashboard reported as empty has 65 files on its default branch; a misspelled duplicate and one other repository are genuinely empty (no refs). Empty and uninspectable are now told apart.
- *Latest Godot pack version unknown* and *stale installation detection*: GitHub's GraphQL API ignores date ordering for branches and lists them by name, so a review branch without a `VERSION` file was read as the pack's development branch, and game repositories were read on the wrong branch. Fixed; the rollout counters follow from it.

### Owner actions

1. ~~Review the preview and approve~~ (done 2026-12-16). ~~Merge into the website's `main`~~ (done).
2. ~~Deploy the `main` version~~ (done 2026-12-16; the headline key is installed). Rollback target: website repository `docs/MAINTENANCE.md`.
3. **Tags and pack releases**: one PowerShell script (pushes `gdt-v0.2.4`, merges the prepared pack branches into their `main` and tags Unity `v1.3.0` and Godot `v1.5.0`). Given in the M012 handover. The GDT tag can be pushed at any time: without a key, 0.2.4 reports no headline and nothing else changes.

### Known limitations

- Session time is the span between recorded start and end. Sessions without a recorded end (killed terminals, older reporters) are counted but not timed. It is never working time.
- Build durations exist only where the reporter recorded a start time (`gdt run`).
- Statistics read every tracker event on demand (up to 2,000 per project); GitHub commit counts cover the synchronised branches and history the panel reports.
- Headlines need GDT 0.2.4 in the game repository, `openssl` (bash) or .NET (PowerShell), and the production key; older sessions have none. The Live overlay depends on the browser sending the Access sign-in cookie with the request.
- Upcoming milestones and artwork appear only as games adopt the conventions.

## Privacy hotfix (2026-12-17)

Owner request: keep the Live view public but limited to current activity and current project status; History, Statistics and Admin only after sign-in; no historical data through unauthenticated requests, direct URLs, caches or previews; resolve the public raw records on GitHub without breaking reporting or pack adoption, with approval before any visibility change.

| Item | Status |
|---|---|
| Public status: current sessions and latest build/check/test only (no ended sessions, events or history counts); Live page without history or ended sessions, also for snapshots cached in browsers | **Implemented, verified offline and in the browser** (local) |
| History page and API behind the existing Access paths (`/dev/admin/history/`, `/api/admin/history`), checked again by the Worker; the public history API removed; old links redirect; signed-in responses never cached | **Implemented, verified offline** (no sign-in, wrong token, unconfigured Access, the Worker's own `workers.dev` address) |
| Version and branch preview addresses | Behind Access already (**checked** 2026-12-17) |
| Website `main` build; production deployment | **Deployed** with build sharing (2026-12-17; the public history API answers 404) |
| Raw tracker records on GitHub (this repository's issues are public) | **Awaiting the owner's decision.** Proposed: make this repository private after adding *Issues: Read-only* to the Worker's existing token. Reporting (its token is limited to this repository) and Claude Code on the web are expected to keep working; installs then need a machine signed in to GitHub. Not changed without approval |

## Public build sharing (2026-12-17)

Owner request: a per-project "Share latest build publicly" setting in the Administration, off by default for every existing and future project, the latest Windows build from GitHub releases (pre-releases included) always listed privately, and a public Download button only for projects that are publicly visible with sharing explicitly on; never private repository files or release history in public.

| Item | Status |
|---|---|
| Setting off by default (a missing setting is off); owner toggle in the Administration with the reason when it is not shown publicly | **Implemented, verified offline and in the browser** (local) |
| Latest Windows build of the five most recent releases (pre-releases included, drafts never), shown privately | **Implemented, verified offline and in the browser** (local) |
| Public Download link only for a synchronised public repository, a visible project with a tracker project, and a GitHub release file of that repository; public data limited to file link, file name and version; never in the sandbox view | **Implemented, verified offline** |
| Link follows the scheduled synchronisation; turning sharing off, hiding the project or the repository becoming private removes it | **Implemented, verified offline** |
| Website `main` build (Workers Builds); production deployment | **Deployed** (2026-12-17; public status checked: shared projects carry a Download link) |
| Fix: the shared build stays downloadable while a newer one is built or uploaded ("Update in progress"); a newer release replaces it only once its file downloads; failed scans and failed or running builds never remove it | **Implemented, verified offline and in the browser** (local); build **succeeded**; **deployment pending** (owner) |

## Interface requirements for later milestones (agreed now, built later)

- **Engine packs (M004, implemented):** the Unity pack meets this by re-running `check.ps1`/`build.ps1` once through `gdt run`, which records the running operation as well as the outcome. Projects whose tools have no reliable exit codes record the observed outcome with `gdt result` instead. Original requirement: verification scripts follow the exit-code convention (0 succeeded, 3 not run, other failed), never report dry runs as success, and self-report with `bash .claude/gdt/gdt.sh result --kind build|check|test --result ...` (or `gdt.ps1`) only when `.claude/gdt/` exists **and** `GDT_SESSION_ID` is set. The packs document GDT and may call the installer; they don't vendor GDT files. The Unity pack's reserved `.frogbox/integrations/` becomes a pointer to this repository. The Unity pack needs a `main` branch and tags (its `update-pack.ps1` defaults to `main`, which doesn't exist).
- **Godot (M004/M007):** check or test results only, until build infrastructure is approved in that pack.
- **Inventory (M005, snapshot in M010, synchronised in M011):** maps repositories to `project_id` and visibility in private storage (the settings database and FrogBoxGames `data/`, served only to the signed-in administration), never here or in FrogBoxGames `public/`. The snapshot remains the recovery fallback.
- **Website (M006A, in production since M007):** a cached same-origin route on the existing Worker derives latest results from permanent history (OI-1), applies the authority rule, the dedupe and the derived states, and maps to the `/dev` view model. History (M009), portfolio administration (M010), GitHub history and build links (M011) are built; statistics (M012) read the same sources: tracker events for activity, synchronised GitHub data for repositories, the administration's settings for owner decisions.

## Constraints for all milestones

- Reporting never blocks development: every hook exits 0.
- No new servers. GitHub Issues stay the store for tracker records; the website reads them through a cached Worker route. The only database is the Dev Center's private settings store (Cloudflare D1, free plan; M010), which holds owner decisions and, since M011, synchronised GitHub repository data and history.
- Nothing private goes into GameDevTracker or FrogBoxGames `public/`: no private repository metadata, credentials, prompts, logs or local paths.
- Every release is tagged, and installers pin tags. Separate versioning and commits per repository.
- Don't modify game repositories or run Unity or Godot builds outside an approved milestone.
- Update this roadmap and the relevant docs at the end of every milestone, and keep implemented, verified and pending clearly apart.
