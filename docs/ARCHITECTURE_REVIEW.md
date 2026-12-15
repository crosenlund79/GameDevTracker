# FrogBox infrastructure: cross-repository architecture review

> **Historical document (M001).** Kept unchanged as the record of the 2026-12-15 review. The current architecture and decisions are in [DESIGN.md](DESIGN.md); what M002 resolved is mapped in [ROADMAP.md](ROADMAP.md#m002-architecture-hardening-gdt-020).

**Date:** 2026-12-15. **Scope:** analysis and documentation only. No application code, issues, branches, deployments or games were changed. No Unity or Godot build was run.

> This repository is **public**. This review therefore leaves out private inventory contents (repository names, artifact names) that it read in private branches.

## 1. What was reviewed

| Repository | Visibility | Branch reviewed | Commit | Notes |
|---|---|---|---|---|
| crosenlund79/GameDevTracker | public | `claude/elegant-babbage-x0xyzq` (same commit as the default branch `claude/ecstatic-einstein-crgstl`) | `4ef07e982308d4d11cd8047d52d9713dfab399fa` | M001 foundation, GDT 0.1.0. There is no `main` branch and no tags. |
| crosenlund79/_StarterUnityPack | public | `claude/awesome-meitner-wzu977` (default and only branch) | `7e6231412741b41bd6fe265920078be8988917e5` | Pack 1.0.0. There is no `main` branch and no tags. |
| crosenlund79/FrogBoxGames | private | `claude/dev-dashboard` | `b9810f32dc5bde9e9cd1c4c93a06fabcb94c929c` | `/dev` monitor, not connected yet. |
| | | `claude/housekeeping-utility` | `8c3f12c452def0a6dc9d19dca9680d458052d9fd` | Actions artifact inventory and cleanup. Read for context on inventory. |
| | | `main` | `c4d29a6cdccd068d6fabc3558d914748b737fe0a` | Landing page only. |
| crosenlund79/_StarterGodotPack (future consumer) | public | `review/two-pass-commissioning` | `9fe4549da8f270ebe1a8fbe8d1f8f379052bb6af` | Documentation only. `main` is at `eda6d95`. |

All four repositories were accessible.

**Evidence, beyond reading the code:**
- **Offline reproductions of `gdt.sh`** in a temporary directory, with no token and nothing sent to the network. They confirmed D1, D3 and D4 below.
- **Read-only GitHub API queries:**
  - The seven existing tracker issues.
  - Their timelines.
  - The repo's labels.
- **A check of current Claude Code hook behaviour** against the official hooks documentation.

## 2. Executive assessment

**The overall shape is right, and it's proportionate to a personal monitoring system.**
- No server and no database.
- Public GitHub Issues as an append-friendly store.
- One record per session.
- Hooks that are fire-and-forget and always exit 0.
- An engine pack that never imposes engine choices.
- A static dashboard behind a pluggable adapter.

Nothing here needs to be replaced. Where the three repositories meet, though, they were built independently and don't yet fit together:

1. **Build results don't match.** The Unity pack's "not run" (exit 3) and dry runs are published as `build_failed` or `build_succeeded`. Compile checks are published as builds. The record schema can't express "not run" or "check" at all.
2. **Session identity can be misattributed.** When `GDT_SESSION_ID` is missing, the fallback pointer flips between concurrent sessions on every heartbeat (reproduced).
3. **Claude Code on the web doesn't authenticate the way the docs assume.** All seven existing records were written through the Claude GitHub App proxy, not with `FROGBOX_TRACKER_TOKEN`. A web session in a *game* repository probably can't write to GameDevTracker at all.
4. **Session-end handling leaves records open.** Records stay open with no end state when a session dies or a cloud container is reclaimed. `SessionEnd` has a hard 1.5 s budget, and nothing on the consumer side detects stale `idle` records.
5. **Distribution isn't reproducible.** Neither GameDevTracker nor the Unity pack has a `main` branch or release tags, and `update-pack.ps1` defaults to `main`, so it fails today.
6. **Installation can't be retrofitted in bulk.** The GDT installer refuses to merge hooks. It duplicates, less well, the merge engine the Unity pack already has.

All of these are fixable without new services. Make the breaking schema change (v2) **now**, while the only records are test records and no consumer exists.

**Verdict:**
- **Sandbox testing on Windows in one throwaway repository:** ready now. Its purpose is to verify the real-world items in section 5.
- **Sandbox testing in Claude Code web:** blocked until decision **OD-1**.
- **Portfolio rollout:** not ready until the Critical and High backlog items are done (section 9).

## 3. What is already well designed

**GameDevTracker**
- No moving infrastructure. GitHub Issues are free and durable, they're readable without auth, and a fine-grained PAT limited to Issues on one repo keeps the damage small if it leaks.
- One issue per session gives no write contention across machines or concurrent sessions. The per-session `seq`, the publish lock and the re-check loop (`gdt.sh:116-150`, `gdt.ps1:288-315`) correctly stop an older state from landing after a newer one.
- The authority rule in `docs/PROTOCOL.md` is good: owner-created issue, label, marker, schema. It's simple and survives anyone opening a fake issue.
- The publish surface is an explicit allow-list (`pub` / `PublicRecord`) with character filtering. Prompts, paths, logs and tokens are never published. The smoke test checks this.
- Hooks never block. They only touch local state under a short lock and publish from a detached process. Network failure is logged and swallowed, and final states are retried at the next `SessionStart`.
- Heartbeat workers use tokens and re-check state inside the lock. There are no permanent services, and lifetimes are bounded (20 min without activity, 8 h maximum).
- Completion is explicit and is never inferred from `Stop`. `Stop` doesn't overwrite `completed` or build results.
- The two reporters behave the same way, and each has a live smoke test that checks results through the public, unauthenticated API.
- The issue timeline already keeps a free, timestamped status history: label events on #7 show every transition (section 4, D9).

**Unity pack**
- The managed / seed / merge file classes, file hashes in `.frogbox/install.json`, conflict files and `-DryRun` are the right foundation for non-destructive installs and upgrades. They're better than what GameDevTracker has.
- The build scripts are careful:
  - staging, then a move on success
  - failed builds never touch earlier ones
  - pin and rollback
  - a precise `NOT RUN` (exit 3) for a missing editor or an open project
  - log extracts that are cheap on tokens
- The shared guidelines are concise and explicit about reporting NOT RUN in the web.

**FrogBoxGames `/dev`**
- The adapter interface keeps the protocol out of the UI. Demo data can't leak (it's never cached and is always labelled).
- Stale-data marking, refreshing only while visible, CSP `connect-src 'self'` and "never put a token in client code" are exactly right.

## 4. Confirmed defects

Severity is given as in the backlog (section 9).

### D1. Build reporting can be attributed to the wrong session (Atlas #1, confirmed, **Critical**)

- **How identity is resolved:** `resolve_sid` uses `GDT_SESSION_ID`, and otherwise falls back to a pointer file per checkout (`gdt.sh:45`, `gdt.sh:204`, `gdt.ps1:141-146`, `gdt.ps1:407-412`).
- **Every state update rewrites the pointer** (`gdt.sh:81`, `gdt.ps1:180`). That includes updates made by **heartbeat workers** (`gdt.sh:155,166`, `gdt.ps1:333`).
- **Reproduced:** with two working sessions in one checkout, the pointer alternated `B, A, B, A, B` over 12 s. `gdt set completed` or `gdt build` without the variable would mark whichever session happened to be last.
- **When the variable is missing:**
  - **On Windows, if Claude uses the PowerShell tool.** The `export GDT_SESSION_ID=...` line in `CLAUDE_ENV_FILE` (`gdt.ps1:354`, `gdt.sh:177`) is applied to Bash tool commands. Since Claude Code 2.1.296, only *plain assignments* are read for PowerShell commands.
  - When a build is started outside Claude's shell.
- **It also affects concurrent Unity builds in the same project.** The second build gets `NOT RUN` (exit 3) because of the lock file, which D3 then turns into `build_failed` on the wrong session.

### D2. Two interpreters per hook, chained with `;` (Atlas #2, confirmed, **High**)

**Current behaviour:** every hook runs `powershell.exe ... gdt.ps1 ... ; bash ... gdt.sh ...` (`templates/claude-settings.json`). This works:
- On Linux, `powershell.exe: command not found` goes to stderr.
- On Windows, `gdt.sh` exits when it detects MINGW (`gdt.sh:13`).

**Why it's a problem:**
- Every hook on Windows starts three processes (the hook shell, PowerShell, a second bash), and Linux logs a spurious error.
- The behaviour depends on which shell Claude Code picked. Hooks run in Git Bash on Windows by default, and in PowerShell only when Git Bash is missing. In PowerShell 5.1, `;` works but a missing `bash` is an error.
- Under WSL, `powershell.exe` resolves through interop.

**Fix:** see S1.

### D3. "Not run", dry runs and compile checks are reported as build results (Atlas #5, confirmed, **Critical**)

- **The mapping:** `gdt build` maps exit 0 to `build_succeeded` and anything else to `build_failed` (`gdt.sh:224`, `gdt.ps1:449-454`).
- **Exit 3 means "not run":** the Unity pack returns 3 when the editor is missing or the project is open (`build.ps1:91-95`, `check.ps1:47-51`, `BUILD.md` "Exit codes"). Reproduced: exit 3 gives `build_failed / failed`.
- **Dry runs exit 0:** `build.ps1 -DryRun` (`build.ps1:85-89`) and `check.ps1 -DryRun` would be published as `build_succeeded`.
- **Compile checks look like builds:** run through the wrapper, `check.ps1` is indistinguishable from a player build.
- **The schema can't represent the difference:** `last_build.result` only allows `success|failed` (`schema/status.v1.schema.json`).

**Consequences:**
- The dashboard would show red failures for every web session. Unity is never available there, so every build is NOT RUN.
- It would show "build passed" for dry runs.

### D4. `Stop` resets a running build to `idle` (new, confirmed, **High**)

- **The cause:** `Stop` turns `building` into `idle` (`gdt.sh:187`, `gdt.ps1:379`).
- **Why it happens in practice:** Claude's Bash tool can wait at most 10 minutes, so long Unity builds run in the background and the turn ends while the build continues.
- **Reproduced:** `building`, then `Stop`, gives `idle` until the build ends. The heartbeat then stops because the status is no longer active. The dashboard shows "idle" during the most important long operation.
- **Related:** if a timeout kills the wrapper process, the final state is never written. The build result is lost, and the record stays `building` until the next `Stop`.

### D5. A late async `PostToolUse` can bring back `working` after `Stop` (new, confirmed in code, **High**; frequency needs real-world check)

- **The cause:** `PostToolUse` is `async: true` (`templates/claude-settings.json`). It turns `idle` or `interrupted` back into `working` (`gdt.sh:181`, `gdt.ps1:367`).
- **The race:** PowerShell takes a while to start. If the last tool's async hook finishes after the synchronous `Stop`, the session is left `working` with no further activity.
- **The effect:** the heartbeat runs until 20 minutes of inactivity. The consumer then shows **unresponsive** about 35 minutes later, which is false.
- **Background subagents** that keep calling tools after `Stop` make the status flap between idle and working.

### D6. Failures, API errors and interrupts aren't handled correctly (new, confirmed, **High**)

- **`StopFailure` isn't handled.** When a turn ends on an API error, `StopFailure` fires instead of `Stop`. GDT doesn't register it, so the status stays `working` until it's falsely derived as unresponsive.
- **`PostToolUseFailure` isn't handled.** A failed or denied tool doesn't update activity, and `waiting_for_input` isn't cleared.
- **An interrupt closes the issue.** `Interrupt` exists (Claude Code 2.1.335 or later), and GDT handles it. But `interrupted` **closes the issue** (`gdt.sh:129`, `gdt.ps1:267`), and an Esc keypress mid-turn leaves the session alive. So "active sessions = open issues" (`PROTOCOL.md:34`) drops a live session until its next tool call reopens it. Each open and close also adds timeline noise.

### D7. Records that are never ended become permanent ghosts (Atlas #4, orphan part, confirmed, **High**)

- **Only active statuses can be detected as dead.** Consumers derive `unresponsive` only for `working` and `building` (`PROTOCOL.md:33`). A session that dies while `idle`, `waiting_for_input`, `completed` or `build_*` stays open with that status forever.
- **Ways a session can die without `SessionEnd`:**
  - a crash
  - power loss
  - a closed terminal (not documented)
  - **a reclaimed Claude Code web container** (`SessionEnd` isn't documented to fire there)
  - `SessionEnd` itself running out of time: it has a **shared 1.5 s budget**, and the template's `"timeout": 10` doesn't extend it. Cold start of Windows PowerShell 5.1, plus Git Bash, plus Defender scanning, can exceed this. On Linux the whole hook takes about 85 ms (measured).
- **The retry doesn't cover this.** `retry_unpublished` only re-sends states that were *written* locally. A killed hook writes nothing.

### D8. Hooks have to be merged by hand; the installer isn't suitable for bulk retrofit (Atlas #3, confirmed, **High**)

**What the installer can't do** (`tools/install.ps1`):
- If `.claude/settings.json` has any `hooks` key, it stops and asks for a manual merge (`install.ps1:39-40`).
- It doesn't add the CLAUDE.md block, the `.gitattributes` LF rule or a dry run.
- It records only `VERSION`, with no source commit.
- It has no uninstall.

**What else is wrong with it:**
- It defaults the **public** project name to the repository folder name (`install.ps1:27`). See D11.
- It reformats `settings.json` with Windows PowerShell 5.1 `ConvertTo-Json`.

**The overlap:** the Unity pack already has a better merge engine: marker blocks, a JSON merge, hashes, conflicts and `-DryRun` (`install.ps1:123-197` in the pack). That's duplicated effort.

### D9. Session history is only partly preserved (Atlas #6, partly confirmed, **Medium**)

**What's lost:** the body is overwritten, so earlier builds and completions within one session disappear. `last_build` and `completed_at` keep only the most recent.

**What's kept:**
- Status transitions **are** kept with timestamps as label events. Issue #7's timeline shows the full sequence `idle → working → waiting_for_input → closed → interrupted → reopened → build_succeeded → build_failed → working → idle → completed → closed → offline`.
- GitHub also keeps body edit history (via the UI).

So the history exists, but build kinds and results per build don't.

### D10. The website view model doesn't cover tracker statuses (Atlas #7, confirmed, **High** for the adapter)

**Status mismatch:**
- The view model has `running|completed|failed|interrupted|unresponsive` (`adapters/index.js:20`, `app.js:8`).
- The tracker has `idle`, `waiting_for_input`, `building`, `build_succeeded`, `offline`, plus a derived "stale" that the view can't represent.
- `waiting_for_input`, the status the owner most needs to see on a phone, would have to be squeezed into something else.

**Other mismatches:**
- **Build result values:** `passed|failed` against the tracker's `success|failed`, and there's no `not_run` or kind.
- **Machines:** the view has fixed ids (`desktop|laptop|shadow|web`, `config.js:15`). `FROGBOX_MACHINE` is free text (`Desktop`, `ShadowPC`, `ClaudeWeb` in the docs), so everything maps to "Other" unless there's a normalisation map.

**Refresh and rate limits:**
- The refresh is 60 s and the stale threshold is 3 min (`config.js:10-12`).
- Fetching GitHub directly from the browser would use the whole unauthenticated limit of 60 requests per hour per IP with one open tab, and phones on carrier NAT share IPs.
- `connect-src 'self'` (`public/_headers`) correctly forbids it today.

### D11. Public metadata can expose private or unannounced projects (Atlas #8, confirmed, **High**)

- **What's public:** `project` (the display name), `project_id` and the issue title / labels.
- **Where they come from:** the installer defaults to the repo folder name, and many game repos are private.
- **No way to hide or alias:** there's no opt-out (`enabled: false`) and no public alias. The only way to hide a project is not to install GDT in it.
- **Fragile identity:** `project_id` is derived from the display name. Renaming the display name splits a project's history, and two repos with the same name collide.
- **No inventory exists yet:** the "private inventory" isn't implemented anywhere. The only account-wide inventory is the artifact housekeeping report in the private FrogBoxGames branch, which is where it belongs. **It must never move to GameDevTracker or to FrogBoxGames `public/`**, because everything there is served publicly.

### D12. There's nothing to pin distribution to (Atlas #10, confirmed, **Critical** for rollout)

- **No `main` and no tags:** GameDevTracker's and the Unity pack's default branches are Claude session branches. Neither has `main` or tags.
- **The upgrade command is broken:** `update-pack.ps1` defaults to `-Ref main` and runs `git clone --branch main` (`update-pack.ps1:17,39`). It **fails today**, and the documented `-Ref v1.0.0` doesn't exist.
- **No source commit for GDT:** the GDT installer records no source commit, so a repo can't tell which commit of the reporter it vendors.

### D13. Instructions conflict across repositories (confirmed, **Medium**)

**Builds:**
- `templates/CLAUDE.gdt.md` says "build only through the reporter" with a raw Unity command line.
- The Unity pack's shared guidelines and the `frogbox-build` skill say to run `.frogbox/scripts/build.ps1` / `check.ps1` directly.
- Claude will either pick one or nest them (two PowerShell start-ups, a long command, more tokens).

**Integration location:**
- The Unity pack reserves `.frogbox/integrations/` for GameDevTracker, and its maintainer rules say it stays documentation-only "until its protocol exists" (`_StarterUnityPack/CLAUDE.md:10`).
- GameDevTracker installs into `.claude/gdt/`. The Godot pack has no `.frogbox/` at all.

**Godot:** the GDT Godot example uses `--export-release`. The Godot pack forbids creating `export_presets.cfg` or build infrastructure without approval, so "check / test" is the realistic Godot result, not "build".

### D14. Smaller confirmed issues (**Medium / Low**)

- **`gdt.ps1` build wrapper error handling (Medium).** It sets `$ErrorActionPreference = 'Stop'` (`gdt.ps1:28`) and runs `& $exe`. A wrapped `.ps1` would inherit it, so a non-terminating error in the build script would become "failed to start" with code 1. Wrapping `pwsh -File ...` avoids this.
- **Test records in the store (Low).** The seven "Tracker Test" smoke-test issues stay in the public store. Consumers must exclude `gdt-project:tracker-test`, or the smoke tests should use a separate label.
- **Issue lookup fallback (Low).** Mapping recovery scans only the 50 most recently updated issues (`gdt.sh:135`, `gdt.ps1:282`). This is fine while local state is intact, but a lost local state on a busy day creates a duplicate issue.
- **Minimum Claude Code version not stated (Low).** It isn't documented: `Interrupt` needs 2.1.335 or later, and plain-assignment `CLAUDE_ENV_FILE` for PowerShell needs 2.1.296 or later.
- **GNU-specific date parsing (Low).** `gdt.sh` `epoch()` needs GNU `date -d`. This is fine for the targets (Linux and web), but it would break on macOS.

## 5. Risks that need real-world verification

These can't be settled by reading code. Each should be one checkbox in the sandbox test.

| # | Risk | How to verify |
|---|---|---|
| V1 | **Web authentication path.** Evidence: all seven issues show `performed_via_github_app: claude`, and their bodies end with the "Generated by Claude Code" footer that the web proxy appends. So in web sessions the proxy **replaced** the token and wrote as the Claude app, scoped to the session's repositories. The earlier "passed in a web container" result was in a session where GameDevTracker was the attached repo. In a game repo's web session, writes to GameDevTracker are expected to be refused. | Open a web session in a test game repo, with and without GameDevTracker added to the environment's repositories. Check `gdt.log` for HTTP 403/404. |
| V2 | `SessionEnd` finishes within its 1.5 s budget on Windows PowerShell 5.1 (cold start, Defender). | Time `SessionEnd` on each Windows machine, and check that `offline` lands after `/exit`. |
| V3 | Whether `SessionEnd` fires when a terminal window is closed, or a web container is reclaimed. | Close a terminal, and leave a web session idle until it's reclaimed. Then check the record. |
| V4 | How often the D5 race happens (late async `PostToolUse` after `Stop`). | Run 20 short turns that end straight after a tool call, and count records left at `working`. |
| V5 | A console window flashes on Windows for each hook or spawned flush. | Watch during a normal session. |
| V6 | Detached heartbeat and flush processes survive the hook's process tree on Windows (Claude Code may kill the tree), and none are left behind after 20 min idle. | Use Task Manager / `Get-Process powershell` during and after a session. |
| V7 | `CLAUDE_ENV_FILE` reaches both Bash and PowerShell tool commands once both `export X=y` and plain `X=y` lines are written. | Run `gdt show` from each tool. |
| V8 | When the Unity pack hits its build timeout, it kills only `Unity.exe` (`FrogBox.Common.ps1:220-223`). Child processes (shader compiler, bee) may keep running and leave `Temp/UnityLockfile` locked, so the next run reports NOT RUN. | Force a short `-TimeoutMinutes` on a sandbox project. |
| V9 | The `/dev` adapter's data path (Worker plus cache) stays within GitHub limits with several open tabs or phones. | Load-test the preview deployment. |
| V10 | Two sessions in the same checkout, plus a second Unity batch run, give the right attribution after the D1 fix. | Run two terminals in one repo. |

## 6. Cross-repository inconsistencies

| Topic | GameDevTracker | Unity pack | FrogBoxGames `/dev` | Godot pack |
|---|---|---|---|---|
| Build outcome vocabulary | `success`, `failed` | exit `0` / `1` / `3` = succeeded / failed / not run, plus dry run | `passed`, `failed`, `null` | none (tests / checks only) |
| Check vs build | not distinguished | `check.ps1` vs `build.ps1` | not distinguished | tests only |
| Session statuses | 9 published, 1 derived | n/a | 5 | n/a |
| Machine ids | free text `FROGBOX_MACHINE` | n/a | fixed `desktop`/`laptop`/`shadow`/`web` | n/a |
| Integration location | `.claude/gdt/` | `.frogbox/integrations/` (reserved) | n/a | none |
| Installer / merge | refuses to merge hooks | marker blocks, JSON merge, hashes, conflicts | n/a | none |
| Version record in target | `.claude/gdt/VERSION` | `.frogbox/install.json` (version, source, commit, hashes) | n/a | none |
| Release channel | session branch, no tags | session branch, no tags, upgrader expects `main` | `main` | `main` |
| Build instructions to Claude | wrap with `gdt build` | run `build.ps1` / `check.ps1` | n/a | don't build unless approved |
| Line-ending guarantee for `*.sh` | manual step | not installed | n/a | n/a |

## 7. Recommended simplifications

**S1. One hook command line.** Every hook becomes `bash "${CLAUDE_PROJECT_DIR}/.claude/gdt/gdt.sh" hook <Event>`.
- Under MINGW/MSYS, `gdt.sh` `exec`s `powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(cygpath -w .../gdt.ps1)" "$@"`. stdin passes straight through.
- This gives one dispatcher, no `;` chaining, no Linux stderr noise, and the same process count on Windows.
- Git for Windows becomes a stated requirement. It's already recommended in `MACHINE_SETUP.md`, and it's Claude Code's default hook shell.

**S2. One write path for results.** Add `gdt result --kind build|check|test --result succeeded|failed|not_run`.
- `gdt build` becomes a thin wrapper on top of it. It maps exit 0 to succeeded and a **documented reserved exit code 3** to not_run (the Unity pack's convention, which becomes the FrogBox convention). Anything else maps to failed.
- The Unity pack's `build.ps1` / `check.ps1` call `gdt result` themselves when `.claude/gdt/` exists **and** `GDT_SESSION_ID` is set. The script knows the real outcome, so dry runs report nothing, and Claude needs no wrapping instruction.

**S3. Drop the pointer guess.** If `GDT_SESSION_ID` is missing, use the pointer only when exactly one local session in this checkout has had hook activity in the last 30 minutes. Otherwise report nothing and log "unattributed". Only hook events may write the pointer, never workers.

**S4. Default the machine name for web sessions.** When `CLAUDE_CODE_REMOTE` is set (a documented Claude Code variable), the reporter uses machine `Web`. Cloud environments then need no environment variable for it.

**S5. Don't store `FROGBOX_TRACKER_TOKEN` in cloud environments.** In the web the proxy substitutes its own credential anyway (V1), so a plain-text token there brings risk and no benefit.

**S6. One installer.** GameDevTracker keeps its own installer (it serves Unity, Godot and any repo). It should adopt the Unity pack's proven techniques rather than invent its own:
- marker blocks
- a JSON merge that adds only GDT hook entries, identified by the `.claude/gdt/gdt.sh` command path
- `-DryRun`
- recording the version and source commit
- `-Uninstall`

The engine packs *document* it, and optionally call it. They don't vendor GDT files themselves.

**S7. Shorter CLAUDE.md snippet.** With S2, the snippet shrinks to about three lines (the completion command and "never claim a build you didn't run"). That saves tokens in every session of every game.

## 8. Recommended architecture adjustments

**A1. Record schema v2 (breaking, do it now).** The only records are test records and nothing consumes them yet.
- Replace `last_build` with `last_result {kind: build|check|test, result: succeeded|failed|not_run, finished_at}`.
- Add `recent_results` (up to 5) for history within a session.
- Make `project_id` a stable value from config, not derived from the display name.
- Keep `seq`, the authority rule and one issue per session.
- Statuses stay the same, except that `not_run` doesn't change the status (the session stays `working`).

**A2. Lifecycle and liveness rules.**
- **`Interrupt`:** set `interrupted` but **keep the issue open**. Close issues only at `SessionEnd`. Don't let `Stop` override `building` while `build_pid` is alive.
- **`StopFailure` and `PostToolUseFailure`:** register them. `StopFailure` sets `idle`. `PostToolUseFailure` is handled like `PostToolUse`.
- **`PostToolUse`:** may only turn `waiting_for_input` back into `working`. Only `UserPromptSubmit` starts work from `idle` or `interrupted`.
- **`SessionEnd`:** make the path minimal. Write the end state and exit, and publish from the detached flush.
- **Consumers derive `stale`:** for any open record whose `updated_at` and `last_heartbeat` are both older than a threshold (proposed 12 h) and whose status isn't active. Stale records drop out of "active".
- **Optional janitor:** a daily GitHub Action in this repo that closes records stale for more than 7 days, with label `gdt-status:stale`. Defer until real data shows it's needed (OD-4).

**A3. Heartbeat window.** Keep 5 min / 15 min. With S2, every build runs through `gdt` or self-reports, so `building` covers long builds through `build_pid`. Allow `last_activity` to be extended by a running `gdt` child (the wrapper updates activity every heartbeat). Don't raise the global 20-minute idle stop.

**A4. Website data path.** Add a tiny Worker route (`/dev/api/status`) to the existing FrogBoxGames Worker.
- It fetches open records plus records closed in the last 24 h from GitHub, using a read-only token stored as a Worker secret, or unauthenticated with care.
- It applies the authority rule and the staleness derivation.
- It caches for 30–60 s with the Cache API.
- It returns the dashboard view model, same origin, with no change to the CSP.
- The view model gains `idle`, `needs_input`, `building` (shown as running with a sub-label), `ended`, `stale`, `build.result: not_run` and `build.kind`. Machine normalisation lives in the adapter config.

The alternative (OD-6) is a GitHub Action in GameDevTracker that writes `status.json` on each issue event. It's rejected as the default because it means commit churn or Pages setup, and refresh is no faster.

**A5. History.** The label timeline gives a full status history at no cost. `recent_results` (A1) gives build and check history within a session. Closed issues stay queryable through `state=all` / `state=closed&since=` (Atlas #9 confirmed: closed records keep all labels and bodies). Per-event issue comments are **not** recommended now; they're an option only if longer history is needed (OD-9).

**A6. Distribution and rollback.**
- Merge each repo to `main`, and tag releases (`gdt-v0.2.0`, Unity pack `v1.1.0`).
- Installers default to the **latest tag**, never a moving branch, and record the tag and commit in the target.
- Files are vendored into each game repo and committed, so rollback is "re-run the installer with the previous tag" or a `git revert` in the game repo.
- A central Claude Code plugin (hooks shipped as a plugin from this repo) would remove the per-repo upgrades, but it adds auto-update risk across the whole portfolio and uncertainty about web installation. Keep it as a later option (OD-7).

**A7. Public / private split.**
- **Config:** each repo's `.claude/gdt/config.json` gets `enabled` (true/false), `public_name` (required, never defaulted from the folder name) and a stable `project_id`.
- **Private inventory:** the list of repos, which are hidden, lifecycle state and so on, if wanted, lives in a **private** repository and is never published raw.
- **Website hiding:** the Worker (A4) can apply a hide list from a Worker variable. That keeps it server-side and out of `public/`.
- **Retiring a project:** set `enabled: false` (it stops reporting), and the website hides `project_id`s that are on the hide list or haven't reported for N days.

**A8. Godot readiness.** GDT stays engine-agnostic. When the Godot pack gains approved verification scripts, they follow the same convention: exit 0 / 1 / 3 and self-report with `gdt result --kind check|test`. Until then, Godot repos use `gdt build --kind test -- <godot --headless ...>` only when asked. No Godot-specific code is needed in GDT.

## 9. Prioritised remediation backlog

**Critical** (wrong data, or rollout can't be reproduced):

| ID | Item | Repo |
|---|---|---|
| C1 | Schema v2 with result `kind` and `not_run`, and a stable `project_id` (A1). Exit-code convention 0 / 1 / 3. `gdt result` command (S2). Both reporters, schema and docs together. | GameDevTracker |
| C2 | Session attribution: only hooks write the pointer, ambiguous cases aren't attributed (S3), `CLAUDE_ENV_FILE` writes both line forms (V7), and an explicit `--session` flag. | GameDevTracker |
| C3 | Decide and verify the web auth path (OD-1, V1). Update MACHINE_SETUP §3, and drop the plain-text token advice (S5). | GameDevTracker |
| C4 | Create `main` and release tags in GameDevTracker and the Unity pack. Fix the `update-pack.ps1` default ref, and make installers pin tags (A6). | both |

**High** (unreliable status, or blocks bulk retrofit / dashboard):

| ID | Item | Repo |
|---|---|---|
| H1 | Lifecycle fixes: Interrupt keeps the issue open, Stop respects a live build, add `StopFailure` / `PostToolUseFailure`, and PostToolUse can't start work from idle (D4–D6, A2). | GameDevTracker |
| H2 | Orphan handling: minimal `SessionEnd` path (V2), consumer `stale` rule documented in PROTOCOL.md (D7, A2). | GameDevTracker |
| H3 | Single dispatcher hook command (S1, D2). | GameDevTracker |
| H4 | Idempotent installer with hook JSON merge, CLAUDE.md block, `.gitattributes`, `-DryRun`, `-Uninstall`, version and commit record. Plus a bulk-retrofit wrapper that only does dry runs unless `-Apply` is given (D8, S6). | GameDevTracker |
| H5 | `enabled` / `public_name` config, no folder-name default, and a hiding policy (D11, A7). | GameDevTracker |
| H6 | `/dev` adapter: Worker feed plus cache, full status mapping, machine normalisation, test-record exclusion (D10, A4). | FrogBoxGames |

**Medium:**

| ID | Item | Repo |
|---|---|---|
| M1 | Unity `build.ps1` / `check.ps1` self-report through `gdt result` when present. Remove the `.frogbox/integrations/` placeholder or turn it into a pointer. Update the CLAUDE.md maintainer rule and the shared guidelines (D13, S2). | Unity pack |
| M2 | `recent_results` history, and document label-timeline history (A5). | GameDevTracker |
| M3 | Shorten `CLAUDE.gdt.md` (S7). | GameDevTracker |
| M4 | Make the wrapped-command errors in the `gdt.ps1` build wrapper independent of `$ErrorActionPreference` (D14). | GameDevTracker |
| M5 | Document the minimum Claude Code version and `CLAUDE_CODE_REMOTE` machine default (S4). | GameDevTracker |
| M6 | On a Unity timeout, kill the process tree and report a lock left behind as NOT RUN with the reason (V8). | Unity pack |

**Low:**

| ID | Item | Repo |
|---|---|---|
| L1 | Smoke tests use a separate label or are excluded by consumers. Close or label the seven existing test issues through the reporter path, never by hand. | GameDevTracker |
| L2 | Widen the mapping-recovery search (up to 100, or by `gdt-project:` label). | GameDevTracker |
| L3 | Add a WSL guard (prefer `gdt.sh` when the path is Linux). | GameDevTracker |
| L4 | Add a manual live checklist (V1–V10) to `tools/`, since smoke tests only simulate hooks. | GameDevTracker |
| L5 | Optional daily stale janitor Action (OD-4). | GameDevTracker |

## 10. Recommended implementation sequence

1. **Owner decisions** OD-1 to OD-6. About 30 minutes, and nothing else should start without OD-1, OD-2 and OD-5.
2. **GDT 0.2.0** (one milestone): C1, C2, H1, H2, H3, H5, M3–M5, plus both smoke tests updated. Merge to `main` and tag `gdt-v0.2.0` (C4 for this repo).
3. **GDT installer** (H4): run it against a throwaway copy of a real repo with existing hooks. Dry run first.
4. **Sandbox, Windows:** one test Unity repo with the Unity pack and GDT. Run the V2, V4–V8 and V10 checklist. Fix what it finds and tag `gdt-v0.2.x`.
5. **Sandbox, web** (after OD-1): V1, V3, V7.
6. **Unity pack 1.1.0:** `main` and tag, `update-pack` default ref (C4), M1, M6.
7. **Dashboard adapter** (H6), against the real (sandbox) records. Then merge the `/dev` branch.
8. **Pilot rollout** to 2–3 active game repos with the bulk-retrofit wrapper. Watch for a week.
9. **Bulk rollout** to the remaining repos. Then M2, L-items, and Godot (A8) when its verification scripts exist.

## 11. Outstanding design decisions (owner approval needed)

| ID | Decision | Recommendation |
|---|---|---|
| OD-1 | How should Claude Code web sessions report? (a) Add GameDevTracker to every cloud environment's repositories, so the proxy writes as the Claude app and records stay owner-authored. (b) No web reporting. | (a), if V1 confirms it. Otherwise (b). The web status is "NOT RUN" for builds anyway. |
| OD-2 | Make the breaking schema v2 now? | Yes. There are no consumers yet. |
| OD-3 | Should an Esc interrupt close the issue? | No. Only `SessionEnd` closes. |
| OD-4 | Staleness threshold for open, inactive records, and do we want a janitor Action? | 12 h derived on the consumer side. Janitor deferred. |
| OD-5 | Unannounced projects: public alias, or no reporting? | A required `public_name` (an alias is allowed), plus `enabled: false` for full opt-out. |
| OD-6 | Dashboard data path: Worker route with a read-only secret, or an Action-generated `status.json`? | Worker route with a 30–60 s cache. |
| OD-7 | Distribution: vendored files pinned per repo, or a central Claude Code plugin? | Vendored and pinned now. Revisit the plugin after rollout. |
| OD-8 | Build results: pack scripts self-report, or wrapper only? | Self-report for scripted packs. Keep the wrapper for anything else. |
| OD-9 | History depth: label timeline plus `recent_results`, or a comment per event? | Timeline plus `recent_results`. |
| OD-10 | Where the private inventory lives, if one is wanted (private repo; never GameDevTracker or `public/`). | A private repo, read only by the owner and the Worker. |

## 12. Readiness verdict

| Stage | Verdict |
|---|---|
| Sandbox testing, Windows, one throwaway repo | **Ready now.** It's safe: it never blocks, publishes no private content, and is non-destructive when `.claude/settings.json` doesn't exist yet. Use it to settle V2 and V4–V8 before writing GDT 0.2.0. Expect D3 / D4 artefacts in the data. |
| Sandbox testing, Claude Code web | **Blocked** on OD-1 / V1. |
| Pilot rollout (2–3 games) | **Not ready.** It needs C1–C4 and H1–H5. |
| Portfolio rollout and dashboard go-live | **Not ready.** It needs everything above plus H6, and a clean pilot week. |

The canonical roadmap with this outstanding work is [docs/ROADMAP.md](ROADMAP.md).
