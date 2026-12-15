# FrogBox infrastructure: operations handover

Everyday reference since M008 (2026-12-15), when infrastructure development ended and maintenance began. The design is in [DESIGN.md](DESIGN.md), the plan and history in [ROADMAP.md](ROADMAP.md), and evidence in [VERIFICATION.md](VERIFICATION.md).

## What runs

| Part | Where | Version |
|---|---|---|
| Status dashboard | **https://frogbox.games/dev/** (phone first; installable). `?scope=sandbox` shows only test records. | `frogbox.devdash/1` API on the FrogBoxGames Worker |
| Tracker (reporter, hooks, installer) | this repository; records are GitHub Issues here | **GDT 0.2.3**, protocol v2 (tag `gdt-v0.2.3`) |
| Unity starter pack | `_StarterUnityPack` | **1.2.0** (pins `gdt-v0.2.3`) |
| Godot starter pack | `_StarterGodotPack` | **1.4.0** (pins `gdt-v0.2.3`) |
| GitHub development convention | [DEVELOPMENT_CONVENTION.md](DEVELOPMENT_CONVENTION.md); in both packs' guidelines | M008 |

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

## Known limitations (by design or accepted)

- Web reporting depends on GameDevTracker being attachable in that session. Where it isn't, that session's records stay local.
- A session that dies without `SessionEnd` shows *Lost contact* after 12 h. Nothing closes it.
- A result recorded outside a Claude session (no `GDT_SESSION_ID`) is kept at project level with no session link. A `commission completed` without a session isn't recorded; the command says so.
- Unity's command-line tools don't return reliable exit codes. Those games record the observed outcome (`gdt result`) instead of wrapping the command.
- Windows PowerShell 5.1 compatibility rests on static rules plus PowerShell 7 runs, and on the owner's real Windows sessions.
- Project history accumulates as comments on one issue per game. GitHub handles thousands.

The current owner actions and outstanding verification items are listed in [ROADMAP.md § M008](ROADMAP.md#m008-operational-readiness).
