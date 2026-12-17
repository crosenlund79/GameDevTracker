# FrogBox infrastructure: operations handover

Everyday reference since M008 (2026-12-15). M012 (2026-12-16) was the final planned infrastructure milestone; the infrastructure is now in maintenance mode. The design is in [DESIGN.md](DESIGN.md), the plan and history in [ROADMAP.md](ROADMAP.md), and evidence in [VERIFICATION.md](VERIFICATION.md).

## What runs

| Part | Where | Version |
|---|---|---|
| Status dashboard | **https://frogbox.games/dev/** (phone first; installable). `?scope=sandbox` shows only test records. Public: current activity and the latest results only. History at `/dev/admin/history/` (owner only, since 2026-12-17). | `frogbox.devdash/1` API on the FrogBoxGames Worker |
| Portfolio administration | `/dev/admin/` and statistics at `/dev/admin/stats/` (owner only; Cloudflare Access sign-in) | M012 in production (GitHub synchronisation every 15 min; statistics, headlines, milestones, artwork); privacy hotfix (2026-12-17) on `main`, deployment by the owner; settings in Cloudflare D1 |
| Tracker (reporter, hooks, installer) | this repository; records are GitHub Issues here | **GDT 0.2.4**, protocol v2 (tag `gdt-v0.2.4`, pushed by the owner: step 1 of the M012 handover; installs need it) |
| Unity starter pack | `_StarterUnityPack` | **1.2.0** (pins `gdt-v0.2.3`); **1.3.0** (pins `gdt-v0.2.4`) prepared on branch `claude/m012-conventions`, merge and tag: owner |
| Godot starter pack | `_StarterGodotPack` | **1.4.0** (pins `gdt-v0.2.3`); **1.5.0** (pins `gdt-v0.2.4`) prepared on branch `claude/m012-conventions`, merge and tag: owner |
| GitHub development convention | [DEVELOPMENT_CONVENTION.md](DEVELOPMENT_CONVENTION.md); in both packs' guidelines | M008 |
| Dev Center conventions (headline, roadmap, artwork) | [DEVELOPMENT_CONVENTION.md](DEVELOPMENT_CONVENTION.md#dev-center-conventions-m012); tracker `CLAUDE.md` block; both packs | M012 |

Reporting is best-effort everywhere: a hook never blocks or fails development.

## Reading the dashboard

- **Projects** groups sessions by game. **Machines** groups them by Laptop, Desktop, Shadow PC and Web.
- **Session states:**
  - Working
  - Idle
  - Needs input
  - Interrupted
  - No response: working, but no heartbeat for 15 min
  - Lost contact: silent for 12 h
  - Ended
- **B · C · T** = the newest *verified* Build, Check (compile/validation) and Test result of the game, from any machine:
  - ✓ passed, ✗ failed, — not reported yet;
  - dry runs, runs that couldn't start, and interrupted runs appear in the history only, never in B/C/T.
- **Attention** collects sessions that need you and failed latest results.

## History and administration

- **History.** The Live page shows the 8 newest events. *Show more* adds older ones; *Show all* opens the History page with filters (project, machine, event, dates), *Load older* and *Load all*. Tap an event for its details and a link to its tracker record. Only real tracker events are shown.
- **Administration** (`/dev/admin/`, owner only): every repository, with or without the tracker. Tap a count to filter (Active, Shelved, …, Tracker on, No tracker, Review, Other), search, and open a repository to:
  - set its **classification** (Game, Prototype, Non-game application, Asset library, Infrastructure, Unclassified) or **mark it reviewed**; only games and prototypes count as games;
  - set its **lifecycle** (Active, Shelved, Inactive, Done, Closed, Abandoned). It's your decision; reporting never changes it, and shelving or abandoning changes nothing in the game's repository or its tracker;
  - write a private **note** (Save / Cancel; the last edit time is kept);
  - **hide** it from the public dashboard, or **exclude** it from the portfolio. Both are reversible and delete nothing.
- *Unknown* means the information isn't available (for example a repository that couldn't be read); it never means "no".
  - expand its **timeline** (GitHub, Tracker and Owner events, each labelled; commit history shows activity, not development time) and see its latest **release** and **builds** (release assets are permanent, Actions artifacts temporary).
- **Synchronisation (M011)**: GitHub is read every 15 minutes in small batches; *Sync now* in the *GitHub sync* panel runs it immediately. The panel shows the last successful sync, failures, repositories waiting to be scanned, commit history coverage and the identity migration. New repositories appear under *Review*. Renames keep their settings (they are keyed by GitHub id). If the panel shows failures repeatedly, check the token (it must be able to read the repositories) and GitHub's limit shown there.
- **Inventory snapshot**: since M011 only a fallback for repositories the synchronisation can't see. Regenerate it (`scripts/portfolio-inventory.mjs` in FrogBoxGames) only if synchronisation is unavailable.
- **Statistics (M012)**, `/dev/admin/stats/`: session time, commissions, verified builds, GitHub commits and Actions runs, activity over time, machines, a 12-month calendar and a per-project table, filtered by period, project and machine. *Tracker* figures are measurements from the tracker; *GitHub* figures are repository history. Session time is the recorded span of sessions, not working time; overlapping sessions are counted once in *time with a session open*. Unavailable figures show as —.
- **Headlines, upcoming milestones, artwork (M012)**: the administration shows each project's current commission headline (decrypted only for you), the next three milestones from the game's `docs/MILESTONES.md`, its icon and a gameplay screenshot. They appear as games adopt the [conventions](DEVELOPMENT_CONVENTION.md#dev-center-conventions-m012) during normal work; nothing needs your upkeep. In a browser where you have opened the administration, the Live page also shows headlines on session rows.
- **Sign out**: the button next to your e-mail in the administration header.
- Setup and sign-in: FrogBoxGames `docs/DEV-DASHBOARD.md`.

## Everyday use

- **Local (Laptop, Desktop, Shadow PC):** nothing to do once the machine is set up. Sessions report from their hooks. Claude runs builds, checks and tests through the reporter, or records an observed outcome, and reports `commission completed` when a commission is finished and verified.
- **Claude Code on the web:**
  1. Start the session in the game's repository alone.
  2. On the first turn, Claude attaches GameDevTracker once (push access) and flushes what the hooks queued. Later hooks publish on their own.
  3. If attaching isn't available, the records stay in that session, and Claude doesn't retry.

  No token is involved ([INTEGRATION.md](INTEGRATION.md#claude-code-on-the-web-standard-startup)).
- **GitHub convention:** every commission starts with the one-line sync check and ends with commit and push ([DEVELOPMENT_CONVENTION.md](DEVELOPMENT_CONVENTION.md)).

## Onboarding a new machine

Follow [MACHINE_SETUP.md](MACHINE_SETUP.md):
- set `FROGBOX_MACHINE` (`laptop`, `desktop`, `shadow`);
- set the shared `FROGBOX_TRACKER_TOKEN` as a user environment variable;
- install Git for Windows (Claude Code runs the hooks in its Git Bash) and a current Claude Code.

Then run `tools/smoke-test.ps1` once from a GameDevTracker clone: it creates and closes a "Tracker Test" issue. Web needs no setup.

## Onboarding a new game

- **Unity:** create the project, clone the pack at its release tag, and from the project root run:
  ```powershell
  & "$env:TEMP\frogbox-unity-pack\install.ps1" -Target . -TrackerName "<Alias>"
  ```
  This installs the pack and the reporting ([pack README](https://github.com/crosenlund79/_StarterUnityPack#install-new-or-existing-unity-repository)).
- **Godot:** start the repository from the Godot pack. Once `project.godot` exists, run from the repository root:
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/tracker.ps1 -Name "<Alias>"
  ```
- **Existing game without the tracker:** use the [adoption prompt](ADOPTION.md).

Then commit and push. The game appears on the dashboard after its first session. Choose the alias with care: the dashboard is public, so use a codename for unannounced games, and give every game a distinct alias.

## Maintenance

- **Upgrade a game's tracker:** re-run the installer from a checkout of the new tag (`install.ps1 -Target <repo> -Ref gdt-vX.Y.Z`). `config.json`, `project_id` and other hooks are kept. Do it on the branch where work continues, not on a branch another session is using.
- **Pause reporting:**
  - one game: `install.ps1 -Target <repo> -Disable` (re-enable with `-Enable`);
  - one machine: `GDT_DISABLE=1`.
- **Repair a project's B/C/T:** `bash .claude/gdt/gdt.sh reconcile` rebuilds it from the permanent history.
- **Release a new tracker:** [RELEASING.md](RELEASING.md). Then bump the packs' pins.
- **Records:** never edit or comment on `gdt-session` / `gdt-project-record` issues by hand.
- **Dev Center (website) runbook**: database backup and recovery (D1 export, Time Travel), deployment and rollback, synchronisation failures, renewing the Worker's GitHub token and machine tokens, Access, the headline key, free-plan limits, data integrity and migration recovery. Exact Windows PowerShell commands are in the website repository's `docs/MAINTENANCE.md` (private: it names the Cloudflare resources).
- **Maintenance mode** (after M012): no further infrastructure development is planned. Problems are fixed through ordinary commissions that keep the existing architecture.

## Known limitations (by design or accepted)

- Web reporting depends on GameDevTracker being attachable in that session. Where it isn't, that session's records stay local.
- A session that dies without `SessionEnd` shows *Lost contact* after 12 h. Nothing closes it.
- A result recorded outside a Claude session (no `GDT_SESSION_ID`) is kept at project level with no session link. A `commission completed` without a session isn't recorded; the command says so.
- Unity's command-line tools don't return reliable exit codes. Those games record the observed outcome (`gdt result`) instead of wrapping the command.
- Windows PowerShell 5.1 compatibility rests on static rules plus PowerShell 7 runs, and on the owner's real Windows sessions.
- Project history accumulates as comments on one issue per game. GitHub handles thousands; the History page reads up to 2,000 events per game and says so when there are more.
- Hiding a game affects only the Dev Center. Its tracker records stay public GitHub issues.
- Statistics: session time needs a recorded end (sessions killed without one are counted, not timed); build durations need a recorded start; GitHub figures can't be filtered by machine.
- Headlines need GDT 0.2.4 in the game; sessions before it have none.
- The administration's GitHub history fills in gradually (a few repositories per run) and covers the main branches; the timeline says how far back it reaches. Scheduled synchronisation runs only on the production version.

The current owner actions and outstanding verification items are listed in [ROADMAP.md § M008](ROADMAP.md#m008-operational-readiness) and, for the Dev Center, [§ M012](ROADMAP.md#m012-development-and-project-intelligence-final).
