# GameDevTracker design (canonical)

This is the current architecture of the FrogBox status register, and the log of approved decisions. The wire format is in [PROTOCOL.md](PROTOCOL.md), the plan in [ROADMAP.md](ROADMAP.md), and what is and isn't verified in [VERIFICATION.md](VERIFICATION.md). [ARCHITECTURE_REVIEW.md](ARCHITECTURE_REVIEW.md) is the historical review (2026-12-15) that this design answers.

Current version: GDT **0.2.3**, protocol **v2**.

## 1. Shape

```
game repo (.claude/gdt/)                        GameDevTracker (public GitHub Issues)
  Claude Code hooks ─┐                           ┌─ session record   one issue per session (live state)
  gdt run / result ──┼─> local state + outbox ──>├─ project record   one issue per project (latest verified results)
  commission ────────┘    (never blocks)         └─ events           comments on the project record (permanent history)
                                                         │
                                                         └──> cached routes on the FrogBoxGames Worker ──> /dev Dev Center (§13)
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
| `SessionStart` | `idle` (except after `compact`, which changes nothing). Reopens an ended record. Writes `export GDT_SESSION_ID=<id>` to `CLAUDE_ENV_FILE`; that form reaches both Bash and PowerShell tool commands. Emits `session_started` on startup, fork, first sight or after an end. Since 0.2.3, any other hook that sees a session first also emits it, with source `first_seen` (for example, the session that ran the installer). |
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
| `aborted` | the wrapper died before recording an outcome (detected by any later hook or heartbeat), or the wrapped command was interrupted or killed: exit 130/137/143, or `0xC000013A` on Windows (0.2.3) | no |

`gdt result --kind K --result succeeded|failed|not_run [--dry-run]` lets scripts that know their outcome report directly. This is the interface for the Unity and Godot packs (M004).

## 6. History, deduplication and recovery

- Every event gets an `event_id` (`<UTC yyyymmddHHMMSS>-<16 hex>`) when it's queued, in the same locked step as the state change that caused it.
- The outbox holds one file per event until the comment is posted **and** the project record is merged. Order is preserved.
- A write that may have landed without confirmation (timeout, reset, 5xx) marks the event `uncertain`. Before posting again, the reporter searches the project record's comments for that `event_id`. Consumers also deduplicate by `event_id`.
- Issue creation is never blind. Before creating a session or project issue, the reporter looks it up by label. A failed lookup postpones the write.
- Any later hook, heartbeat or `SessionStart` retries everything pending on that machine (the last 7 days of sessions, and the whole outbox). One publisher runs at a time; others leave a mark and exit.
- **History is authoritative; the project record is a recoverable cache** (AD-19). Every event's comment is posted before the record is touched. The record's `latest_results` is then reconciled from history, independently per kind, and verified after each write. Any later event, or `gdt reconcile`, repairs it. Details: [§12, OI-1](#12-resolved-issues).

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
  - **Standard web startup (0.2.2, verified with Pocket Pistons):** the session starts with the game repository only, and its hooks initialize and queue records. On its first turn, Claude attaches GameDevTracker once with push access (`add_repo`) and runs `gdt.sh flush`; later hooks publish directly. The managed `CLAUDE.md` block carries this instruction. If attaching is unavailable or refused, Claude doesn't retry in that session, and the queued records stay local.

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
| AD-16 | *Implementation choice:* a result value `aborted` for operations whose wrapper died, and since 0.2.3 for interrupted or killed commands. This is more honest than `failed`, and it never replaces a verified result. |
| AD-17 | *Implementation choice:* commissions are published without free text. Only an optional milestone id such as `M002` (`^[A-Z]{1,4}[0-9]{1,4}$`) is allowed, so no private title can leak. |
| AD-18 | *Implementation choice:* the project id is opaque (`p-` + 10 hex) by default, so it can never reveal a private repository name. |
| AD-19 | Approved by the owner (2026-12-15, OI-1): permanent event history is the authoritative source of truth for latest results. The project record's `latest_results` is a recoverable cache, reconciled per kind from history by every writer and verified after each write. Readers that need exactness derive from history. |
| AD-20 | Owner (M010, 2026-12-16): the Dev Center administration is private and signed in through Cloudflare Access (free plan; no own password management). The Worker verifies the Access token itself and stays closed when sign-in isn't configured. The public dashboard stays open. |
| AD-21 | Owner (M010): owner decisions (lifecycle, notes, public visibility, portfolio exclusion) live in lightweight Cloudflare persistence, never in GitHub or this repository, and automatic reporting never changes them. *Implementation choice:* Cloudflare D1, one row per project. |
| AD-22 | Owner (M009): history shows authoritative tracker events only, loaded on demand; automatic refreshes never read the full history. Hidden projects are removed from every public response. |
| AD-23 | Owner (M011, 2026-12-16): the portfolio is maintained automatically from GitHub, using the existing Cloudflare infrastructure within the free plan and the existing read-only token. Synchronisation runs on a schedule and on demand, never on page load, in bounded batches with conditional requests. Private repository information stays in the private settings store and the signed-in administration; it is never published. The inventory snapshot remains as a recovery fallback. *Implementation choice:* a Cron Trigger every 15 minutes on the website Worker; GitHub REST for the repository list and Actions, GraphQL for repository details and commit history. |
| AD-24 | Owner (M011): portfolio settings are keyed by the immutable GitHub repository id, so renames keep them. The migration from name keys is idempotent and recoverable. *Implementation choice:* copy, never move: legacy keys stay and every save also writes them, so the previous production version keeps working during the transition. |
| AD-25 | Owner (M011): GitHub-derived history (commits, tags, releases, Actions outcomes, adoption) is kept separate from tracker events and labelled by source. It is never turned into sessions, commission completions, development hours or verified results, and commit history is never a measure of development time. Coverage limits are shown. |
| AD-26 | Owner (M011): classification (Game, Prototype, Non-game application, Asset library, Infrastructure, Unclassified) is independent of lifecycle, visibility and exclusion. It is proposed automatically, the owner's choice always wins, and newly discovered repositories wait for review. Inactivity never sets a lifecycle. |
| AD-27 | Owner (M012, 2026-12-16): commission headlines are private. Public tracker records and APIs never carry them in plaintext. *Implementation choice:* the reporter (GDT 0.2.4) encrypts the headline with the Dev Center's RSA-OAEP public key and publishes only `{kid, ct}` in the session record (optional field, non-breaking); the private key lives only in the Dev Center's private settings store and is generated by the owner's signed-in browser, because RSA key generation exceeds the free plan's Worker CPU limit. No new credential, service or owner step. |
| AD-28 | Owner (M012): statistics are computed only from existing records: tracker events and sessions (measurements) and synchronised GitHub data (history), always labelled apart. Session duration is the recorded span of a session, never working time, and overlapping sessions are never added up as elapsed time. Build success rates count verified results only. No new instrumentation. *Implementation choice:* the Worker returns raw records to the signed-in page, which computes the figures. |
| AD-29 | Owner (M012): upcoming milestones come only from the repository's own authoritative roadmap, read by the existing synchronisation; nothing is invented and there is no separate dashboard roadmap. *Implementation choice:* the `## Current` and `## Planned` sections of `docs/MILESTONES.md` (or `docs/ROADMAP.md`); prose roadmaps are not interpreted. |
| AD-30 | Owner (M012): project artwork is optional, comes from existing material in the repository (`.frogbox/icon.*`, `.frogbox/gameplay.*`), is never generated or captured by launching an engine, and images of private repositories are served only behind sign-in. After M012 the infrastructure is in maintenance mode. |

## 11. Simplifications made in M002

- The v1 session pointer file and its guessing logic were removed.
- The two-interpreter hook chain (`powershell ... ; bash ...`) was replaced by one dispatcher.
- Per-session publish locks and their retry loop were replaced by one machine-wide publisher with a dirty mark.
- The `building`, `build_succeeded`, `build_failed` and `completed` statuses were removed. They mixed four concerns into one field.
- A wrapper exit code no longer means "build". The kind is explicit.
- `.claude/gdt/VERSION` is replaced by `install.json`, which also records the commit.
- Still deliberately absent: a janitor Action (consumers derive `stale`), a central plugin (vendored files are pinned instead), per-event activity history (the issue label timeline already records every activity change at no cost), and any Unity- or Godot-specific code.

## 12. Resolved issues

### OI-1: concurrent project-result merges (resolved in GDT 0.2.1)

**Problem.** `latest_results` lives in one issue body, written read-modify-write: GET the record, merge one event, PATCH the whole body. GitHub's issues API has no conditional update (no `If-Match`), so two publishers that interleave lose an update. For example, machine 1 reads, machine 2 reads, machine 2 writes, machine 1 writes: machine 2's result is gone from the record. This is not limited to the same kind or the same second. A build and a check merged concurrently can drop either one, because the whole body is rewritten. The publisher lock is per machine, so it serialises only one machine's writes.

**What is not affected.** Permanent history. Each event is its own comment (an independent append), posted *before* the merge, and deduplicated by `event_id`. Session records have one writer each.

**The current claim was wrong.** M002 said "the next event repairs the record". It doesn't: a merge applies only its own event. A lost result comes back only if a newer result of the same kind replaces it, and until then the record is wrong.

**Evidence.**
- `tools/race-repro.sh` reproduces it offline: the mock with GitHub-like latency, two state directories acting as two machines, and simultaneous build and check results. On 2026-12-15 the record lost a result in **5 of 5 rounds at 0.5 s latency and 5 of 5 at 0.1 s**. History-derived results were complete in every round.
- The sandbox acceptance run probes it live (scenario S6, informational).
- Against the zero-latency mock, the window is too small to hit (S6 self-test: 0 of 3 rounds).

**Options considered.**

| Option | Correct? | Cost | Verdict |
|---|---|---|---|
| A. Readers derive the latest result per kind from history (max `finished_at`, then `event_id`, over succeeded / failed result events) | yes, by construction | readers page comments; the M006 Worker caches the result | **adopt for readers** |
| B. Reporters reconcile on every merge: read comments since the record's `updated_at` minus 10 min, merge all of them plus their own event, then re-read after a short random delay and repeat (at most 3 times) if a newer result is missing | self-healing; the window shrinks to a narrow verify gap, and any later event repairs it | one extra GET per event | **adopt for the record cache** |
| C. One issue per kind | still read-modify-write | more issues | rejected: it only removes cross-kind loss |
| D. A single serialised writer (GitHub Action on `issue_comment` with a concurrency group, or the Worker) | yes | a new moving part | rejected for now (no new services; see OD-4) |
| E. Drop `latest_results` from the record | yes | every reader must page history | kept in reserve if B proves insufficient |

**Resolution (approved 2026-12-15, implemented in 0.2.1).** Options A and B were adopted (AD-19).
1. Make permanent history **authoritative** for latest results, and the record's `latest_results` a **self-healing cache** (A + B).
2. B is in both reporters (0.2.1, no record change; one new command, `reconcile`). `tools/race-repro.sh` now passes, and the offline suites cover the repair paths.
3. The M006 Worker derives from history, using the record only as a hint, so even a residual gap never reaches the public view.
4. Readers (Worker, `/dev`, packs) must treat history as the source of truth from now on.

Why B works: every result's comment is posted before its merge, so whenever the record's PATCH happened, the comment is at most a few seconds older. Reading comments since `updated_at` minus a margin therefore sees every result that a concurrent writer could have dropped, and finished_at ordering picks the right one.

**How 0.2.1 implements it** (`merge_project` / `MergeProject`):
- **Read:** the record, then history comments since the earlier of the record's `updated_at` and the issue's server-side `updated_at`, minus 10 minutes. With no `updated_at`, or with `gdt reconcile`, all of history is read. Comments are paged 100 at a time, up to 10,000.
- **Count only verified results:** owner-authored event comments with the v2 marker, `type: result`, this `project_id`, `succeeded` or `failed`, and a valid kind.
- **Pick per kind, independently:** the newest of the cached entry, those events and the writer's own event, by (`finished_at`, `event_id`). Duplicates and delayed events are harmless: a duplicate is the same entry, and a delayed older event loses on `finished_at`. Picking a maximum also means a reconciliation can never move a kind backwards.
- **Write only on change**, then wait 1 to 3 s at random and reconcile again (at most 3 rounds). If a concurrent writer overwrote the record with stale data in between, this repairs it.
- **Cost:** one extra GET for each event, plus a re-read after a write. Heartbeats make no reads and never touch the record or history (offline test).

**Evidence after the fix** (`tools/race-repro.sh`, 2026-12-15): 0 lost updates in all 30 rounds, run as 5 rounds each of bash, PowerShell, and mixed bash and PowerShell, at 0.5 s and 0.1 s latency.

Before the fix it was 5 of 5. Remaining theoretical gap: a stale write that lands after all three of a writer's verification rounds. Any later event, or `gdt reconcile`, repairs it, and history-deriving readers never see it.

## 13. Dev Center (website)

The FrogBox Dev Center is the `/dev` part of the FrogBoxGames website: static pages plus one Cloudflare Worker. Since M009 and M010 it has three areas; M011 keeps the administration up to date from GitHub automatically; M012 adds statistics, commission headlines, upcoming milestones and artwork.

| Area | Access | Reads | Endpoint |
|---|---|---|---|
| **Live** (`/dev/`) | public | session issues (last 7 days), project records, the newest event comments; refreshed at most every 30 s per Worker instance. Since the privacy hotfix (2026-12-17) it returns only current sessions and the latest build/check/test per project: no ended sessions or events | `GET /api/gdt/status` |
| **History** (`/dev/admin/history/`; the old `/dev/#history` redirects) | owner only (since the privacy hotfix, 2026-12-17) | all event comments of each project record, only when asked, then only new comments | `GET /api/admin/history` (filters, cursor paging); the public `/api/gdt/history` is removed |
| **Administration** (`/dev/admin/`) | owner only: Cloudflare Access, verified by the Worker (AD-20) | synchronised GitHub repository data, the inventory snapshot (fallback), the tracker data above, the settings store | `GET /api/admin/portfolio`, `PUT /api/admin/portfolio/<key>`, `GET`/`POST /api/admin/sync`, `GET /api/admin/timeline` |
| **Statistics** (`/dev/admin/stats/`, M012) | owner only | every non-test tracker event and session; synchronised commits per repository and day; Actions runs | `GET /api/admin/stats` (raw records; the page computes) |
| **Headlines** (M012) | key public; text owner only | encrypted `headline` of session records | `GET /api/gdt/key`, `POST /api/admin/key` (install once), `GET /api/admin/now` |
| **Synchronisation** (M011) | none (scheduled), or the owner's *Sync now* | GitHub REST and GraphQL with the Worker's token | Cron Trigger every 15 minutes |

**One source of truth per fact.**
- *Activity, results, sessions, commissions*: tracker records in this repository (unchanged protocol v2; the Dev Center only reads them).
- *Repository facts* (id, name, visibility, engine, branches, commits, starter pack and tracker installation, releases, Actions builds): GitHub, synchronised into the private settings store (AD-23). Where synchronisation can't see a repository, the private inventory snapshot in FrogBoxGames is the fallback; each project says which source it shows.
- *GitHub history* (commits, tags, releases, adoption, Actions outcomes): synchronised, stored separately from tracker events and labelled as GitHub (AD-25).
- *Owner decisions* (classification, lifecycle, note, dashboard visibility, portfolio exclusion, review): the settings store (AD-21, AD-26), with a private change log. Detected activity never changes them.

**Identity.** A repository is keyed by its immutable GitHub id (`id:<number>`, AD-24). The M010 keys `repo:<owner>/<name>` and `gdt:<project_id>` remain and are written on every save; reading merges all keys of a project. A tracker project without a repository keeps its `gdt:` key. Classification, lifecycle, visibility, tracker installation and portfolio inclusion are independent.

**Synchronisation** (M011). Each run takes a lock in the store and does one bounded batch: list repositories (ETags; up to 3 pages), scan up to 8 new or changed repositories (or any not scanned for a day), read Actions runs and artifacts for up to 4, read commit history for up to 3 (newest commits per changed branch, then older ones until complete; deduplicated by commit), migrate settings keys, and save everything in one database batch. Rate limits stop a run and keep what it read; a run stopped before saving makes the next one smaller. Repositories missing from a complete list are marked missing, never deleted; private repositories the token can't read are marked not visible. Latest pack versions are read from each pack repository's VERSION file.

**Public visibility.** The Worker removes hidden projects (by `project_id`) from status and history responses, including the filter options. If the settings can't be read and none were read before, public responses fail closed. Hiding never deletes anything: the tracker records stay public GitHub issues.

**Not public.** Notes, lifecycles, classifications, exclusions, synchronised repository data, GitHub history and the inventory never appear in public pages or APIs, tracker events or this repository. Writes and *Sync now* need the Access token, the same origin, a JSON body or custom header (no cross-site requests).

**Statistics (M012, AD-28).** Computed in the signed-in page from raw records, never stored or estimated. Tracker: session time is the recorded start-to-end span (sessions without a recorded end are counted, not timed); *time with a session open* merges overlapping sessions; build success rate and durations use verified results only. GitHub: commits per UTC day, Actions outcomes, with the synchronisation's coverage. GitHub records carry no machine, so a machine filter hides them.

**Commission headlines (M012, AD-27).** Reporter: `gdt headline "<id> - <title>"` encrypts with the public key from `/api/gdt/key` (RSA-OAEP, SHA-1, 2048 bit; cached 24 h) and publishes `{kid, ct}`. Dev Center: the key pair is created once by the owner's browser (`POST /api/admin/key`, same-origin, signed in; the first key stays), stored in the private store's `dc_keys` table, and used only by `GET /api/admin/now`. Public status and history responses never carry the field.

**Roadmap and artwork (M012, AD-29, AD-30).** The detail scan also reads the roadmap file's `## Current` and `## Planned` sections (first three entries) and the `.frogbox` folder's image entries (blob id and size). Images are fetched from GitHub's blob API only when the signed-in page asks, size-limited and cached by blob id.

**Detection (M012).** GitHub's GraphQL API lists branches by name regardless of the requested order, so branches are read unordered and the development branch is the one with the newest commit. A repository with no branches and no default branch is *empty*; one with a default branch but no readable branches is a scan error. A scan version forces one rescan after detection changes.

**Further views** are not planned: after M012 the Dev Center is in maintenance mode.
