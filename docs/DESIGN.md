# GameDevTracker design (canonical)

This is the current architecture of the FrogBox status register, and the log of approved decisions. The wire format is in [PROTOCOL.md](PROTOCOL.md), the plan in [ROADMAP.md](ROADMAP.md), and what is and isn't verified in [VERIFICATION.md](VERIFICATION.md). [ARCHITECTURE_REVIEW.md](ARCHITECTURE_REVIEW.md) is the historical review (2026-12-15) that this design answers.

Current version: GDT **0.2.0**, protocol **v2**.

## 1. Shape

```
game repo (.claude/gdt/)                        GameDevTracker (public GitHub Issues)
  Claude Code hooks ─┐                           ┌─ session record   one issue per session (live state)
  gdt run / result ──┼─> local state + outbox ──>├─ project record   one issue per project (latest verified results)
  commission ────────┘    (never blocks)         └─ events           comments on the project record (permanent history)
                                                         │
                                                         └──> later (M006): cached route on the existing Cloudflare Worker ──> /dev dashboard
```

- **No servers or databases.** GitHub Issues are the store. They're free, durable, readable without authentication, and writable with a fine-grained token limited to Issues on one repository.
- **Local first.** Hooks and commands only write local state under a short lock and queue events in a local outbox. A detached `flush` publishes. Network failures are logged, kept and retried; they never block or fail development.
- **One dispatcher.** Every hook runs `bash "${CLAUDE_PROJECT_DIR}/.claude/gdt/gdt.sh" hook <Event>`. On Linux and in Claude Code on the web `gdt.sh` does the work. Under Git Bash on Windows it `exec`s `gdt.ps1` (Windows PowerShell 5.1), passing stdin through. WSL runs the Linux path.
- **Two reporters, one protocol.** `gdt.sh` (bash, curl, jq) and `gdt.ps1` behave identically and are tested by the same offline suite.

## 2. Records

| Record | Where | Holds | Written when |
|---|---|---|---|
| Session | issue labelled `gdt-session`, one per Claude Code session | Claude activity, the running operation, the session's last result, last commission completion, heartbeat | any public field changes; heartbeat every 5 min while active |
| Project | issue labelled `gdt-project-record`, one per `project_id` | public alias, lifecycle, **latest verified result of each kind** (build, check, test) across all sessions and machines | an event is delivered and changes it |
| Event | comment on the project record | one permanent, structured history entry with a unique `event_id` | session started/ended, commission completed, any result |

Four concerns stay independent, as approved:
- **Claude activity:** `activity` = `idle`, `working`, `waiting_for_input`, `interrupted`, `ended`.
- **Build activity:** `operation` = the kind of operation currently running, or null.
- **Build results:** `last_result` per session, `latest_results` per project, every result as an event.
- **Project lifecycle:** `lifecycle` in config and the project record (`active` by default; managed in M005).

A Stop, an interrupt or a heartbeat can't overwrite a result, and a running build doesn't hide Claude's activity.

## 3. Lifecycle rules

| Hook | Effect |
|---|---|
| `SessionStart` | `idle` (except after `compact`, which changes nothing). Reopens an ended record. Writes `export GDT_SESSION_ID=<id>` to `CLAUDE_ENV_FILE`; that form reaches both Bash and PowerShell tool commands. Emits `session_started` on startup, fork, first sight or after an end. |
| `UserPromptSubmit` | `working`. The only way from `idle` or `interrupted` back to work. |
| `PreToolUse(AskUserQuestion)`, `Notification` (permission or elicitation, while working) | `waiting_for_input` |
| `PostToolUse`, `PostToolUseFailure` (async) | Only `waiting_for_input` → `working`, and not for subagent tool calls (`agent_id`). So a late async hook after `Stop` can't revive a finished turn (review D5). |
| `Stop`, `StopFailure` | `working` / `waiting_for_input` → `idle`. A running operation is untouched (D4). |
| `Interrupt` | `interrupted`. The issue **stays open**; only `SessionEnd` closes it (D6, OD-3). |
| `SessionEnd` | `ended`, `ended_at`, issue closed, `session_ended` event. Minimal path: one local write, then a detached flush. Its 8 s hook timeout raises Claude Code's 1.5 s SessionEnd budget (documented behaviour). |

**Heartbeats** are a detached worker per session that runs while Claude is `working` or an operation's process is alive. It updates `last_heartbeat` on the session record only and **never creates events**. It stops when superseded, when there's nothing active, after 20 min without activity (unless an operation is alive) or after 8 h. There's no permanent service.

**Liveness on the consumer side** (no reporter can report its own death): `unresponsive` = `working`, or an operation present, with `last_heartbeat` older than 15 min. `stale` = an open record whose `last_heartbeat` is older than 12 h. See PROTOCOL.md.

## 4. Attribution (never guessed)

A session update needs a known session id:
1. the hook payload's `session_id` (hooks), or
2. `--session <id>`, or
3. `GDT_SESSION_ID`, which `SessionStart` puts in Claude's tool environment.

The v1 "last active session in this checkout" pointer is gone (review D1). Workers never change which session is current.

A result with no known identity is still recorded honestly at **project** level, with `session_id: null`, and touches no session. A commission without a known identity isn't recorded at all.

## 5. Operations and results

`gdt run --kind build|check|test [--dry-run] -- <command>` (aliases `gdt build|check|test -- ...`) records the operation while it runs and returns the command's exit code. The outcome follows the FrogBox exit-code convention:

| Outcome | When | Updates `latest_results`? |
|---|---|---|
| `succeeded` | exit 0 | yes |
| `failed` | any other exit code | yes |
| `not_run` | exit 3 (the FrogBox "not run" code: tool missing, project locked), 126/127, or the command couldn't start | no |
| `dry_run` | `--dry-run`, or any wrapped argument matching `-DryRun` / `--dry-run` | no, and never a success |
| `aborted` | the wrapper died before recording an outcome (detected by any later hook or heartbeat) | no |

`gdt result --kind K --result succeeded|failed|not_run [--dry-run]` lets scripts that know their outcome report directly. This is the interface for the Unity and Godot packs (M004).

## 6. History, deduplication and recovery

- Every event gets an `event_id` (`<UTC yyyymmddHHMMSS>-<16 hex>`) when it's queued, in the same locked step as the state change that caused it.
- The outbox holds one file per event until the comment is posted **and** the project record is merged. Order is preserved.
- A write that may have landed without confirmation (timeout, reset, 5xx) marks the event `uncertain`. Before posting again, the reporter searches the project record's comments for that `event_id`. Consumers also deduplicate by `event_id`.
- Issue creation is never blind. Before creating a session or project issue, the reporter looks it up by label. A failed lookup postpones the write.
- Any later hook, heartbeat or `SessionStart` retries everything pending on that machine (the last 7 days of sessions, and the whole outbox). One publisher runs at a time; others leave a mark and exit.
- The project record is a read-merge-write keyed by `finished_at` per kind, so an older result never replaces a newer one. Two machines writing within the same second could race. The events still hold the truth, and the next event repairs the record.

## 7. Configuration, aliases and opt-out

`.claude/gdt/config.json` (schema `schema/config.v2.schema.json`):
- `project_id`: stable and opaque (`p-` + 10 hex), generated once by the installer. Renaming the alias never splits history.
- `public_name`: the published alias. It's required and is never defaulted from a folder or repository name.
- `enabled: false`: complete opt-out. Nothing is recorded locally or sent. `GDT_DISABLE=1` does the same per machine.
- `lifecycle`, `test` (adds label `gdt-test`; consumers exclude it), `tracker_repo`.

Published fields are an explicit allow-list filtered to safe characters. No prompts, paths, repository names, logs or credentials. Machine names are normalised to `desktop`, `laptop`, `shadow`, `web` or a slug. The full repository inventory stays private (M005) and never lives in this public repository.

## 8. Authentication

- **Desktop, Laptop, Shadow PC (mandatory):** a fine-grained `FROGBOX_TRACKER_TOKEN` (Issues read/write on GameDevTracker only). It's passed to curl through stdin config, never argv or logs.
- **Claude Code on the web (best effort):** with no token, and `CLAUDE_CODE_REMOTE=true`, the reporter sends requests without credentials and the session's GitHub proxy supplies its own. This works only when GameDevTracker is one of the session's repositories. Records are then owner-authored via the Claude GitHub App, and the proxy appends a footer that parsers ignore. Otherwise writes are refused, logged and ignored. No token is stored in cloud environments and no extra service is used.

## 9. Distribution and installation

- **One canonical installer:** `tools/install.ps1`. It's idempotent, has a dry run and an uninstall, and merges non-destructively:
  - Only GDT hook handlers (identified by the `.claude/gdt/gdt.*` command path) are replaced. Every other hook and setting is kept.
  - CLAUDE.md and `.gitattributes` get a marked block. Hand edits inside it are a conflict (kept) unless `-Force` is given.
  - A locally modified managed file is backed up before it's replaced.
  - It records version, source tag, source commit and hashes in `.claude/gdt/install.json`, which the reporter publishes as `gdt_commit`.
- **Pinned releases:** the installer refuses to install from anything but a clean checkout of tag `gdt-v<VERSION>` (`-Ref gdt-vX.Y.Z` fetches one). `-AllowUntagged` exists for sandbox testing only.
- **Rollback:** files are vendored and committed in each repo. Re-run the installer with the previous tag, or `git revert` in the game repo.

Release steps are in [RELEASING.md](RELEASING.md).

## 10. Decision log

Approved by the owner in the M002 commission (2026-12-15) unless marked *implementation choice*. Implementation choices are reversible; ask to change them.

| # | Decision |
|---|---|
| AD-01 | Keep the GitHub Issues architecture. No new services. Local-first reporting. |
| AD-02 | Desktop, Laptop and Shadow PC reporting are mandatory. Web reporting is best-effort and not a rollout blocker. |
| AD-03 | Breaking protocol v2 (schema ids `frogbox.gdt.session/2`, `event/2`, `project/2`). v1 records are test-only and closed. |
| AD-04 | Attribute session updates only with a known session id. Never guess. |
| AD-05 | Claude activity, build activity, build results and project lifecycle are independent fields. |
| AD-06 | Keep the latest verified result of each kind across sessions (the project record). |
| AD-07 | Results distinguish build, check and test, plus succeeded, failed, not_run and dry_run. Dry runs never produce successful build records. |
| AD-08 | Permanent structured commission and result history, not just the latest five. Heartbeats never create history. |
| AD-09 | An interrupt never closes a living session. |
| AD-10 | Reporting failures never interrupt development. Every hook exits 0. |
| AD-11 | One canonical, idempotent installer. Distribution is pinned to versioned release tags on `main`. |
| AD-12 | A required public alias, complete opt-out, and a private full repository inventory (M005). |
| AD-13 | Public dashboard viewing needs no authentication; administration does. Use a cached route on the existing Cloudflare Worker. Keep the approved website interface. No production deployment yet (M006). |
| AD-14 | *Implementation choice:* the history lives as comments on one project record per project. Comments are append-only, so concurrent sessions never contend. It's one place per project for M006 statistics. |
| AD-15 | *Implementation choice:* a result without a known session is recorded at project level with `session_id: null`, rather than dropped. |
| AD-16 | *Implementation choice:* a result value `aborted` for operations whose wrapper died. This is more honest than `failed`, and it never replaces a verified result. |
| AD-17 | *Implementation choice:* commissions are published without free text. Only an optional milestone id such as `M002` (`^[A-Z]{1,4}[0-9]{1,4}$`) is allowed, so no private title can leak. |
| AD-18 | *Implementation choice:* the project id is opaque (`p-` + 10 hex) by default, so it can never reveal a private repository name. |

## 11. Simplifications made in M002

- The v1 session pointer file and its guessing logic were removed.
- The two-interpreter hook chain (`powershell ... ; bash ...`) was replaced by one dispatcher.
- Per-session publish locks and their retry loop were replaced by one machine-wide publisher with a dirty mark.
- The `building`, `build_succeeded`, `build_failed` and `completed` statuses were removed. They mixed four concerns into one field.
- A wrapper exit code no longer means "build". The kind is explicit.
- `.claude/gdt/VERSION` is replaced by `install.json`, which also records the commit.
- Still deliberately absent: a janitor Action (consumers derive `stale`), a central plugin (vendored files are pinned instead), per-event activity history (the issue label timeline already records every activity change at no cost), and any Unity- or Godot-specific code.
