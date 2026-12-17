# Verification record

This file separates what has been verified from what has only been implemented. Update it whenever a check is run.

## 1. Automated offline tests (no network, no token)

These run against `tools/mock-github.py`, an in-memory GitHub Issues API with fault injection.

| Suite | Command | Covers | Last result (2026-12-15, GDT 0.2.1) |
|---|---|---|---|
| Reporter, bash | `bash tools/test-offline.sh` | opt-out; no folder-name default; session / project / event records; heartbeat without events; prompt never published; attribution with and without identity (D1); build / check / test with 0 / 3 / other exit codes, `--dry-run`, auto-detected `-DryRun` (D3); Stop during a running build (D4); late async PostToolUse (D5); Interrupt keeps the issue open, StopFailure, PostToolUseFailure, subagent tool calls (D6); killed wrapper → `aborted`; commission with and without identity; offline queueing and recovery; uncertain comment write re-checked, not duplicated; **OI-1: a result dropped by a concurrent writer is restored by the next event of any type; a delayed older result reaches history but never replaces a newer one; duplicate events; `reconcile` rebuilds a lost record across comment pages; a record without `updated_at` is rebuilt; heartbeats make no reads and touch no history**; session lookup among several session issues with a lost local cache; end, close and resume; simulated Git Bash hand-over to `gdt.ps1` (args and stdin); every published record validated against the v2 schemas | **64 passed, 0 failed** (Linux, bash 5.2, jq 1.7). The 0.2.0 reporter fails 3 of the new OI-1 checks (control run). |
| Reporter, PowerShell | `bash tools/test-offline.sh ps1` | the same scenarios against `gdt.ps1` (except the Git Bash hand-over) | **62 passed, 0 failed** (PowerShell 7.4 on Linux) |
| Installer | `bash tools/test-install.sh` | release pinning (untagged refused, `-Ref` must be a tag); required public name; dry run changes nothing; existing hooks, permissions and CLAUDE.md kept; 10 GDT hooks added; LF rule; opaque project id; version and commit recorded; re-run changes nothing; alias rename keeps `project_id`; opt-out; hand-edited block is a conflict / `-Force`; uninstall restores the original content; v1 migration | **40 passed, 0 failed** (PowerShell 7.4 on Linux) |

Static checks: `gdt.ps1`, `install.ps1` and `smoke-test.ps1` are ASCII-only and contain no `??`, `?.`, ternary, `&&` or `||`.

| Other offline check | Command | Last result (2026-12-15) |
|---|---|---|
| Sandbox acceptance runner self-test | in GameDevTrackerTest: `pwsh -File acceptance/Run-Acceptance.ps1 -ApiUrl http://127.0.0.1:PORT` against `tools/mock-github.py` | GDT 0.2.1: **49 passed, 0 failed** (PowerShell 7.4 on Linux; real dispatcher `bash .claude/gdt/gdt.sh` of the installed `gdt-v0.2.1`; S6 two-publisher merges matched history in 3 of 3 rounds, `reconcile` passed). With 0.2.0: 47 passed, 1 informational. |
| OI-1 race reproduction | `bash tools/race-repro.sh ROUNDS LATENCY sh\|ps1\|mixed` (exit 1 on any lost update) | GDT 0.2.0: **reproduced**, 5 of 5 rounds lost a result at 0.5 s and at 0.1 s. GDT 0.2.1: **0 lost updates** in 5 of 5 rounds for each of bash, PowerShell and mixed (bash + PowerShell), at 0.5 s and at 0.1 s latency (30 rounds in total) |

The acceptance scripts in GameDevTrackerTest (`acceptance/*.ps1`, `sim/sim.ps1`) follow the same Windows PowerShell 5.1 rules (static check passed).

## 2. Live checks

| Check | Result |
|---|---|
| `tools/smoke-test.sh` from a Claude Code **web** session with GameDevTracker attached, **no token** (proxy path) | **Passed**, 20/20 (2026-12-15). Session issue #8 (closed), test project record #9. Records are `user.login = crosenlund79` via the Claude GitHub App. The proxy appends a footer after the JSON block; parsing is unaffected. |
| `tools/smoke-test.ps1` with a token on Windows | **Not run** (needs the owner's machine). M003. |
| GameDevTrackerTest installed from tag `gdt-v0.2.0` (clean tag checkout, `-TestProject`), then upgraded to `gdt-v0.2.1` | **Done** (2026-12-15). The upgrade changed only `gdt.sh`, `gdt.ps1` and `install.json`; config, hooks and managed blocks were unchanged. `install.json` records `gdt-v0.2.1` / `6e392cf`. Project "Tracker Sandbox", opaque `project_id`, `gdt-test`. Sandbox commit `de1e480`. |
| Any Unity or Godot build, compile check or test | **Not run**, by scope. Nothing reports or claims an engine result. |

## 3. M003 checklist (real world)

Run in GameDevTrackerTest, step by step as in its `ACCEPTANCE.md`, on each Windows machine (Desktop, Laptop, Shadow PC):
1. `acceptance\Setup-Machine.ps1 -Machine <name>`;
2. `acceptance\Run-Acceptance.ps1` (automated S0–S9);
3. the manual checks M1–M11 with Claude Code;
4. commit `acceptance/results/<machine>.md`.

The sandbox is already installed from `gdt-v0.2.1`, so no installer step is needed on the machines.

| Review check | Covered by | Desktop | Laptop | Shadow PC |
|---|---|---|---|---|
| V2 SessionEnd within its budget on Windows PowerShell 5.1 | S8 (hook timing) + M9 (`/exit`, ended and closed within ~10 s) | pending | **passed** (S8.3: see below) | pending |
| V3 closed terminal | optional: close the window while idle; with no `ended`, readers derive `stale` (12 h) | pending | pending | pending |
| V4 no `working` left behind | S1 + M2/M3/M5 (every turn ends `idle`) | pending | **passed** | pending |
| V5 no console window flashes | M10 | pending | pending (M10) | pending |
| V6 workers survive the hook; nothing left behind | S3/S4 (heartbeat worker settles the aborted build) + M10 (no `gdt.ps1` processes 25 min later) | pending | S part passed; M10 pending | pending |
| V7 `GDT_SESSION_ID` reaches both tools | M11 | pending | **passed** | pending |
| V10 two sessions in one checkout; plain-terminal run unattributed | S5 + M7 | pending | **passed** | pending |
| R1 results matrix | S2 (succeeded, failed, not_run via exit 3 and a missing tool, dry_run via flag and auto-detection) + M2 | pending | **passed** | pending |
| R2 network interruption | S7 (unreachable tracker, delivered exactly once) + M8 (real network off; Desktop and Laptop only) | pending | **passed** | n/a |
| R3 opt-out | S9 (`GDT_DISABLE=1`). The installer's `-Disable` / `-Enable` is verified offline (test-install). | pending | **passed** | pending |
| R4 upgrade and rollback | not testable until a second tag exists: run at the first `gdt-v0.2.x` (`install.ps1 -Ref` new, old, new) | n/a | n/a | n/a |
| Aborted operation | S4 + M4 (Esc during a foreground build) | pending | **passed** | pending |
| OI-1 race (0.2.1 fix) | S6 (two publishers acting as two machines, then `reconcile`; record must equal history) | pending | **passed** | pending |
| V1 (web, best effort) | ACCEPTANCE.md, optional section | pending (optional) | | |
| V8, V9 | not M003 (M004 and M006) | | | |

Record results here from the machines' result files, fix issues, and release `gdt-v0.2.x`.

**Laptop** (2026-12-15, owner's run; Windows PowerShell 5.1, Claude Code 2.1.347, GDT 0.2.1): automated 48 passed and 1 failed; manual M1–M9 and M11 passed; M10 pending. The failure was S8.3: it counted `session_ended` events before their asynchronous publication had finished, and all three arrived afterwards. That was a fault in the check, not in GDT; it is fixed to poll (GameDevTrackerTest `018bd40`). The owner's reviewer independently inspected the live GitHub records and confirmed correct attribution and history. The S6 pass is the first real-GitHub confirmation of the OI-1 fix. Also fixed: `Status.ps1` showed every session in one row on Windows PowerShell 5.1 (a display defect in the sandbox tool). V3 (closed terminal) was not reported.

## 4. Known limitations (not yet verified, or by design)

- Windows PowerShell 5.1 itself hasn't executed the new code. Compatibility rests on static rules and on PowerShell 7 runs.
- Console-window visibility, detached-process survival and the SessionEnd timing on Windows are unknown (V2, V5, V6).
- **OI-1 (resolved in 0.2.1, verified offline only):** concurrent project-record merges could drop a result from `latest_results`. In 0.2.1, history is authoritative and the record is reconciled and verified ([DESIGN.md §12](DESIGN.md#12-resolved-issues)). The real-GitHub confirmation is S6 of the Windows acceptance run. A stale write landing after all three verification rounds is theoretically possible; the next event or `gdt reconcile` repairs it.
- In web sessions, reporting works only if GameDevTracker is attached to that session; there is no token there by design. The standard startup (GDT 0.2.2) has Claude attach it once and flush; where attaching isn't available, that session's records stay local.
- A session that dies without `SessionEnd` stays open until readers derive `stale` (12 h). There's no janitor.
- Event comments accumulate on one issue per project. GitHub handles thousands, and readers page with `since`. Revisit in M006 if needed.

## 5. M006A live dashboard

FrogBoxGames branch `claude/dev-dashboard`, commit `ea761dd` (the FrogBoxGames repository is private; its docs/DEV-DASHBOARD.md describes the API). Production (`frogbox.games`, branch `main`) is **not** deployed.

| Check | Result |
|---|---|
| Worker API against a fake GitHub (`npm run test:worker`): authority and schema validation, rejection of foreign, unmarked, v1 and PR records, project-record authority, test-record separation, `event_id` dedupe, per-kind latest results (delayed, tied, non-verified), every derived state, pagination, ETags and incremental reads, failure, unavailable and rate-limit handling, token never returned | **Passed** 46/46 (2026-12-15) |
| Dashboard in Chromium at 360×700 against Worker-generated view models (`npm run test:dev`): live, sandbox, demo, empty, unavailable and stale states; attention ordering; filters; both views; no overflow; per-mode caches; service worker and offline start | **Passed** 57/57 |
| Website smoke test (`npm test`) and `wrangler deploy --dry-run` | **Passed** 70/70; dry run clean |
| Worker code reading the real GameDevTracker records (Node, through this session's GitHub proxy) | **Passed**: sandbox view shows the Tracker Sandbox and Tracker Test projects, 7 sessions, and latest build succeeded / check failed / test failed, equal to the project record's cache. The live view is empty (no non-test records exist). |
| Cloudflare preview build (Workers Builds, version `1c365f78`) | **Passed** (build succeeded; `/dev/` and assets serve) |
| Preview API with real data, **no token** | **Intermittent**: some requests returned the real sandbox records; most returned an honest `503` "GitHub rate limit reached (no GITHUB_TOKEN configured)", because GitHub's anonymous limit is shared per Cloudflare egress IP. Needs the `GITHUB_TOKEN` Worker secret (owner step). |
| Preview API **with the `GITHUB_TOKEN` secret** (owner added it; branch rebuilt at FrogBoxGames `a1189dd`, version `70ea83b6`) | **Passed** (2026-12-15): every request reports `auth: token` with the authenticated limit (about 5,000/h). Live and sandbox data match GitHub directly, including a Laptop session and build that happened minutes earlier. A smoke-test session (`tools/smoke-test.sh`, `gdt-test`) appeared after the auto refresh and the manual refresh once the 30 s Worker cache had expired. Each Worker instance keeps its own cache (about 3 GitHub requests per cold instance). The secret reached the preview only after the rebuild: versions keep the secrets they were built with. |
| Production unchanged | Verified at 15:39 UTC (`/api/gdt/status` returned 404). **No longer true at 16:26 UTC**: `frogbox.games` serves the dashboard code (`/dev/`, and `/api/gdt/status` with `auth: token`, live mode). FrogBoxGames `main` is unchanged (`c4d29a6`), and branch builds only upload preview versions. The likely cause is the dashboard secret change deploying the latest uploaded version; not confirmed (no access to Cloudflare's deployment history). Not merged or rolled back from here; the owner decides. |
| Owner's check on the Galaxy S21 | **Pending** |

## 6. M004 first real project integration

GDT itself is unchanged (0.2.1, tag `gdt-v0.2.1`). Nothing here ran Unity or Godot, and nothing ran on Windows.

| Check | Result |
|---|---|
| Unity pack 1.1.0 `tools/Test-Pack.ps1` (PowerShell 7, Linux), with `FROGBOX_TEST_GDT_SOURCE` pointing at a clone that has the tag. Covers: the 1.0.0 checks; self-reporting only with a session id and `.claude/gdt/config.json`; kinds check, test and build with their arguments; exit codes kept; dry runs not reported; no recursion; tracker dry run writes nothing; tracker install keeps existing plugins, hooks and `CLAUDE.md`; the pinned version is recorded; an upgrade at the same pin changes nothing; `tracker.ps1` re-run is idempotent | **Passed** 109/109 (2026-12-15) |
| Unity pack end to end: install with `-TrackerName` from the GitHub tag, then a tracked `check.ps1` with the real reporter (`GDT_PUBLISH=dry-run`, no Unity) | **Passed**: exit 3, recorded as check `not_run`; `build.ps1 -DryRun` not recorded |
| Godot pack 1.3.0 `tools/tracker.ps1` (PowerShell 7): refuses the pack itself and a folder without `project.godot`; installs into a scratch game; re-run idempotent (clean `git status`) | **Passed** |
| Stronghold and the legacy Godot The Architects: installer from a clean `gdt-v0.2.1` checkout; re-run reports 7 items unchanged; existing settings, instructions and attributes kept | **Passed** |
| Legacy Godot The Architects: test command through `gdt run --kind test` in a container without Godot (publishing in dry-run mode) | Exit 127 kept, recorded as `not_run` |
| Pilot change: The Architects (Unity) and Pocket Pistons installed from the same clean tag checkout; re-run reports 7 items unchanged; existing plugin setting, instructions and attributes kept | **Passed** |
| Stronghold and legacy The Architects excluded: `-Disable` changes only `enabled` in `config.json`; `gdt show` reports "reporting disabled". Neither had published a record (the tracker held only the two `gdt-test` projects). | **Passed** |
| Pushes with `[skip ci]` to the Godot repositories' development branches | **Passed**: no workflow runs |
| Dashboard preview (FrogBoxGames `claude/dev-dashboard`, unchanged): `auth: token`; live mode has no test records; sandbox mode shows Tracker Sandbox and Tracker Test; Worker 46/46; UI 57/57 (local `wrangler dev`) | **Passed** |
| Windows PowerShell 5.1: the packs' `tracker.ps1` and self-reporting (`powershell.exe` and `gdt.ps1` path) | **Pending** (owner's first sessions) |
| Real sessions in The Architects (Unity) and Pocket Pistons shown in live mode; recorded outcomes match reality | **Pending** (owner) |

## 7. Web reporting and GDT 0.2.2

| Check | Result |
|---|---|
| Web session on Pocket Pistons (owner, 2026-12-15): single-repository session, hooks initialized normally, GameDevTracker attached with push access afterwards, queued records flushed, later hooks published | **Passed**: tracker issues 21 (session, machine `web`) and 22 (project record, 2 event comments), including session activity and commission completion |
| GDT 0.2.2 (release commit `2267a21`): only the managed `CLAUDE.md` block (web startup) and the version numbers change | Offline suites **passed**: sh 64/0, ps1 62/0, install 40/0 |
| Pocket Pistons upgraded from a clean `gdt-v0.2.2` checkout: only the scripts' version line, `install.json` and the block change; config and hooks unchanged; re-run 7 unchanged; `gdt.sh flush` exits 0 | **Passed**; pushed with `[skip ci]` |
| Unity pack 1.1.1 Test-Pack with the local `gdt-v0.2.2` tag; Godot pack 1.3.1 bootstrap into a scratch game (block contains the web startup) | **Passed** (109/109; install verified) |
| Claude following the 0.2.2 block on its own in a new web session (attach once, flush, no retry when unavailable) | **Pending** (next web session) |
| Pack installs from GitHub at `gdt-v0.2.2` | **Pending**: the tag is not pushed yet (owner). Until it is, a pack install or upgrade that reaches the tracker step fails with a warning; the pack itself still installs |

## 8. M007 operational rollout

Production deployment approved by the owner (2026-12-15). FrogBoxGames `main` was fast-forwarded to the verified dashboard commit; Workers Builds deployed it to https://frogbox.games.

| Check | Result |
|---|---|
| Both pilots report to the live dashboard: The Architects (Shadow PC), Pocket Pistons (Claude Code on the web) | **Passed** (owner, on a phone) |
| Worker (46), dev UI (57) and site smoke (70) suites against a local `wrangler dev` of the merged commit | **Passed** (46/46, 57/57, 70/70) |
| Workers Builds production build of the merge | **Passed** (build succeeded; new Worker version deployed) |
| `https://frogbox.games/dev/` returns 200 and is byte-identical to `public/dev/index.html` | **Passed** |
| `/api/gdt/status`: `mode: live`, `test_records: excluded`, `source.auth: token`, `stale: false`, `history_complete: true` | **Passed** |
| Real projects in live mode: The Architects, Pocket Pistons, Stronghold, with the pilots' session and commission events | **Passed** |
| `?scope=sandbox` shows only the sandbox projects (Tracker Sandbox, Tracker Test); live mode shows none of them | **Passed** |
| Existing public website unaffected: 12 public paths (home, 404, robots, manifest, favicons, CSS, JS, brand images) byte-identical before and after the deployment | **Passed** |
| Phone-size check (Playwright, 360x700): three projects, no sandbox names, no horizontal overflow, no page errors | **Passed** |
| Production smoke suite (70 checks) before and after the merge | **64/70 both times.** The same 6 checks fail before and after the merge: the site's CSP blocks the Cloudflare Web Analytics beacon that the zone injects. The merge didn't cause them, and they are a Cloudflare zone setting (owner). |
| Later docs-only commit (not deployed assets): redeploy succeeded; the 12 public paths and `/dev/` were still byte-identical, and the API checks above passed again | **Passed** |
| Unity pack 1.1.2 Test-Pack (local `gdt-v0.2.2`); Godot pack 1.3.2 docs-only | **Passed** (all checks) |
| The Architects (Unity) upgraded to 0.2.2 from a clean `gdt-v0.2.2` checkout: only the scripts' version line, `install.json` and the managed block change; config and hooks unchanged | **Passed** |
| Portfolio inventory read only small text files through shallow, blob-less fetches; no game repository was changed | **Done** (private plan; see ROADMAP M007) |
| Pack and tracker installs from GitHub at the pinned tags | **Pending**: tags not pushed yet (owner) |
| A new web session following the standard startup unprompted | **Pending** (next web session) |

## 9. M008 operational readiness

| Check | Result |
|---|---|
| Production `/api/gdt/status`: `mode: live`, `test_records: excluded`, `auth: token`, `stale: false`; real projects only (Chicago 1932, Pocket Pistons, Stronghold, The Architects, Unwritten Memories); `?scope=sandbox` only Tracker Sandbox and Tracker Test | **Passed** |
| Status accuracy against the tracker issues: Chicago 1932 B and C passed (real laptop runs), and its build dry run was recorded as `dry_run` without changing B; Pocket Pistons commission completed (web); machines laptop, shadow, web attributed correctly | **Passed** |
| The installing session's start missing in two games (record and end event present). Cause: its hooks first fired after `SessionStart` | **Found and fixed** in 0.2.3 (`first_seen`); offline test added. Existing records aren't rewritten. |
| GDT 0.2.3 offline suites | **Passed**: sh 68/0, ps1 66/0, install 40/0 (new: exit 130/143 → `aborted`, B unchanged; first sight emits `session_started`) |
| Adoption install from a depth-1 clone at `gdt-v0.2.3` into a repository with its own `CLAUDE.md`; re-run | **Passed**: own content kept, block added, re-run unchanged |
| Unity pack 1.2.0 Test-Pack (local `gdt-v0.2.3`): existing-project install, upgrade, re-run, tracker pin | **Passed** (all checks) |
| Godot pack 1.4.0: tracker at 0.2.2, upgrade to 0.2.3 (only reporter files and `install.json` change, `project_id` kept), re-run unchanged | **Passed** |
| Dashboard legend and accessible badges: UI suite and smoke against local `wrangler dev`; phone width (360 px) on the built version: legend opens, six entries, no overflow, no page errors, live data synced | **Passed** (57/57, 70/70) |
| The new dashboard version live on https://frogbox.games/dev/ | **Pending (owner):** the build succeeded but Cloudflare did not promote it; production still serves the M007 version. Public site paths unchanged. |
| GitHub convention in both packs and the canonical docs | **Implemented** (documentation; followed in ordinary use) |
| Web startup unprompted, Windows session identity in tool commands, Unity `gdt result` and Godot GUT results, Windows aborted mapping, PowerShell 5.1 execution | **Pending** (ordinary use; see ROADMAP M008) |

## 10. M009 + M010 history and portfolio administration

Implementation: FrogBoxGames branch `claude/dev-center`, Cloudflare preview build (Workers Builds, 2026-12-16); merged into FrogBoxGames `main` on 2026-12-16.

| Check | Result |
|---|---|
| History API offline (fake GitHub): paging returns every event exactly once, newest first; filters project, machine, event type, date range; sandbox only in sandbox scope; full published details; unchanged records not re-read; new events read incrementally; status refreshes never read per-record history | **Passed** (part of 82 offline checks) |
| Administration sign-in offline: closed (503) without configuration; no token, garbage, foreign key, wrong audience, wrong issuer, expired → 401; service token without e-mail and e-mail outside `ADMIN_EMAILS` → 403; valid token (header or cookie) → 200; local bypass only on localhost | **Passed** |
| Settings offline (fake D1): lifecycle, note (newline normalised, timestamp, stale edit → 409), hide, exclude; persist across refreshes and cold Worker instances; new activity never changes them; cross-origin, cross-site and header-less writes refused; database down → public responses closed on a cold instance, administration reports it, writes refused | **Passed** |
| Visibility offline: a hidden project is absent from status (projects, sessions, events) and history (events, options, direct requests); notes never appear in public responses; restore works | **Passed** |
| Browser (Chromium 360×700, local `wrangler dev`): compact history, day headers, Show more from status then older events, expandable events, History page, filters, Load all, navigation; administration counts, search, lifecycle, note save and cancel, hide, persistence across reloads, quick filters; no horizontal overflow, no errors | **Passed** (UI suite 90/90; worker 46/46; smoke 70/70) |
| Cloudflare preview: build succeeded; `/dev/` and the site load; status live with `auth: token`; history returns the real events (all 25 live events, complete); Show more and History page work at 360 px without errors; administration page and API answer 503 (sign-in not configured) and refuse writes and forged tokens | **Passed** |
| Settings database created by the build | **Verified by the owner** (settings saved and still present after a browser refresh) |
| Administration with real Cloudflare Access sign-in; lifecycle change; note saved and kept after a browser refresh | **Verified by the owner** on the preview (2026-12-16); not repeatable from here (no sign-in) |
| Merge into `main`: earlier `main` fully contained; merge tree identical to the approved branch; only later change the refreshed inventory snapshot | **Passed** |
| Tests on the merged `main`: worker 46/46, history and administration 82/82, UI 90/90 (local `wrangler dev`, Chromium 360×700), smoke 70/70; deploy dry run binds the settings database by name | **Passed** |
| Inventory refresh: 52 repositories; tracker installed 21, not installed 29, unknown 2; versions 0.2.3 ×15, 0.2.2 ×2, 0.2.1 ×4 (counts only; the list stays private) | **Passed** (generator run against the repositories) |
| `main` build (Workers Builds) | **Passed**: version uploaded with a preview URL, not deployed (as in M008) |
| Production public endpoints: `/dev/` and every public asset identical to `main`; `/api/gdt/status` and `/api/gdt/history` answer with tracker fields only (project id, published name, machine, events); no notes, owner lifecycles, inventory, settings keys or repository metadata; unknown query parameters ignored | **Passed** (2026-12-16). Published project names come from the public tracker records, not from the administration |
| Production administration protected: `/dev/admin`, `/dev/admin/`, its files, `/api/admin/portfolio` and encoded, doubled-slash and upper-case variants redirect to Cloudflare Access sign-in; forged token (header or cookie) and writes without sign-in never reach the Worker; preview URLs are behind Access entirely | **Passed** (2026-12-16) |
| Production runs the latest `main` version (refreshed inventory) | **Not verifiable from here**: production already serves the M009/M010 code (likely deployed by the owner's variable changes, which deploy the latest uploaded version, as observed in M006A; not confirmed), and the inventory is only visible after sign-in. **Pending** (owner: deploy the latest `main` version) |


## 11. M011 the living portfolio

Implementation: a website preview branch, Cloudflare preview build (Workers Builds, 2026-12-16); approved by the owner and merged into the website's `main` on 2026-12-16. Repository names and counts from the real account are not recorded here (private).

| Check | Result |
|---|---|
| GraphQL queries (detail phases 1 to 3, commit history) validated against GitHub's published GraphQL schema | **Passed** (offline, with the reference `graphql` validator) |
| Synchronisation offline (real SQLite, fake GitHub REST and GraphQL): discovery of public and private repositories; at most 8 detail scans per run and a bounded number of requests; ETags (unchanged list costs no data); new, renamed, archived, missing and re-listed repositories; private repositories not judged missing when the token can't read them; engine, version, packs and tracker per branch; releases, assets, Actions runs and artifacts; commit history deduplicated across branches, incremental, with coverage; lock against overlapping runs; rate limit stops cleanly and the next run continues; a stopped run makes the next one smaller; cron trigger; no token: public list only | **Passed** (75 checks) |
| Identity migration offline: legacy name keys copied to GitHub-id keys; lifecycle, note, timestamps, visibility, exclusion and tracker id preserved; repeated runs change nothing; a rename keeps settings; saves keep the legacy keys in step for the previous version | **Passed** |
| Privacy offline: public status and history responses contain no synchronised repository data, classifications, notes or GitHub history; admin endpoints and Sync now refused without sign-in and cross-site | **Passed** |
| Earlier suites after the change: worker 46/46, history and administration 82/82, website smoke 70/70 | **Passed** |
| Browser (Chromium 360×700, local `wrangler dev`, fake GitHub): account bar and sign-out link, sync panel and Sync now, classification and review filter, Total games excluding non-game repositories, releases and builds, timeline with source labels, filters and Load older; no horizontal overflow, no errors | **Passed** (UI suite 107/107) |
| Deploy dry run: settings database bound by name, Cron Trigger configured | **Passed** |
| Preview build | **Passed** (Workers Builds succeeded; version uploaded with a preview URL) |
| Preview protected: page, every admin endpoint (including Sync now) and the public pages redirect to Cloudflare Access sign-in | **Passed** (2026-12-16) |
| Production: the new admin endpoints redirect to Access sign-in (production still runs M010) | **Passed** (2026-12-16) |
| Real synchronisation against GitHub, migration of the real settings, timeline with real data, real sign-out | **Verified by the owner** on the preview (2026-12-16: preview reviewed, new functionality verified); not repeatable from here (no sign-in) |
| Merge into `main`: earlier `main` fully contained (it had not moved since the branch was cut); merge tree identical to the approved preview | **Passed** |
| Tests on the merged `main`: worker 46/46, history and administration 82/82, synchronisation 75/75, UI 107/107 (local `wrangler dev`, Chromium 360×700), smoke 70/70; deploy dry run binds the settings database by name and carries the Cron Trigger | **Passed** |
| Backward compatibility with the M010 code still in production: it reads only `repo:` and `gdt:` keys (its key pattern rejects `id:` rows) and never touches the new tables; M011 keeps those keys in step on every save and never deletes rows, so either version reads correct settings from the shared database | **Passed** (code review of both versions; dual-write and merge covered offline) |
| `main` build (Workers Builds) | **Passed**: version uploaded with a preview URL, not deployed (production still serves M010) |
| Production public endpoints after the merge: `/api/gdt/status` and `/api/gdt/history` contain tracker fields only (the protocol's own project `lifecycle` field, not owner settings); no notes, classifications, settings keys, synchronised repository data or GitHub history | **Passed** (2026-12-16) |
| Production administration protected: page, portfolio, sync (GET, also with a trailing slash, and POST) and timeline redirect to Cloudflare Access sign-in | **Passed** (2026-12-16) |
| Production runs M011; Cron Trigger running every 15 minutes | **Verified by the owner** (2026-12-16: in production, 15-minute synchronisation, private repository access and saved settings working) |

## 12. M012 development and project intelligence

Implementation: GDT 0.2.4 (commit `1e10eca`), a website preview branch with a Cloudflare preview build (Workers Builds, 2026-12-16), and starter pack branches for Unity 1.3.0 and Godot 1.5.0. Nothing here is in production yet. Repository names, counts and headline text from the real account are not recorded here (private).

### Implemented and verified offline

| Check | Result |
|---|---|
| GDT suites: `tools/test-offline.sh` (bash reporter), `tools/test-offline.sh ps1` (PowerShell reporter under PowerShell 7 on Linux), `tools/test-install.sh` | **Passed** (86, 84 and 41 checks) |
| Headline: no key or wrong key algorithm, not reported, exit 0; set, published as `kid` + ciphertext only, `seq` bumped; ciphertext decrypts to the headline; non-ASCII text; 100-character limit; multi-byte text cut to what the key can encrypt; blank and session-less calls exit 0; `--clear`; key cache refreshed when stale | **Passed** (both reporters) |
| No plaintext: the headline appears in no state file, outbox, log or published record | **Passed** (both reporters) |
| Cross-check: a key generated and installed the way the Dev Center does it, a headline set by the bash reporter in a scratch game installed from a local `gdt-v0.2.4` tag (dry-run publishing), decrypted by the Dev Center's own code | **Passed** (text matched exactly) |
| PowerShell 5.1 rules: `gdt.ps1` and `tools/*.ps1` are ASCII-only, with no `??`, `?.`, `&&` or `\|\|` | **Passed** (static check) |
| Dev Center, offline (real SQLite, fake GitHub): branches ordered by latest commit, not by name; empty and uninspectable repositories told apart; roadmap headlines read only from a `## Current` / `## Planned` section, none when the section is missing or says nothing is planned; artwork found under `.frogbox/`, size limits, served only after sign-in; headline key installed once (the first key stays), refused cross-site, invalid keys rejected; decryption; statistics response | **Passed** (synchronisation 103/103, worker 46/46, history and administration 82/82, smoke 70/70) |
| GraphQL queries validated against GitHub's published schema after the change | **Passed** |
| Browser (Chromium 360×700, local `wrangler dev`, fake GitHub): Statistics page (filters, figures, chart, table view, machines, calendar, tooltips); headlines in the administration page and on the live view only after sign-in; artwork and placeholders; Upcoming roadmap; key installed from the browser; no horizontal overflow, no errors | **Passed** (UI suite 141/141) |
| Starter packs: Unity pack self-test with the tracker installed from a local `gdt-v0.2.4` tag; Godot pack tracker install into a scratch game from the same tag | **Passed** |
| Preview build | **Passed** (Workers Builds succeeded; version uploaded with a preview URL) |
| Preview protected: pages and every new endpoint redirect to Cloudflare Access sign-in | **Passed** (2026-12-16) |
| Production: the new admin endpoints already redirect to Access sign-in (production still runs M011) | **Passed** (2026-12-16) |

### Pending

| Check | Status |
|---|---|
| `gdt.ps1` under Windows PowerShell 5.1 on Windows (headline encryption uses .NET Framework RSA) | **Not tested** (no Windows machine here); first real Windows session will show it |
| Headline key created by the owner's browser on first sign-in to the administration | **Done** (production serves the public key) |
| Real statistics, roadmap and artwork with the real account | **Pending** (owner review of the preview) |
| Real headlines from real sessions | **Pending**: needs the `gdt-v0.2.4` tag (owner), production, and repositories that adopt 0.2.4 at their next normal update |
| Production promotion | **Done** (approved, merged and deployed 2026-12-16; see below) |
| Starter packs merged and tagged (`v1.3.0`, `v1.5.0`) | **Pending** (owner) |

### Production merge (2026-12-16)

| Check | Result |
|---|---|
| Merged into the website's latest `main` without conflicts; the iPhone expandable-section hotfix (one tap handler for every expandable header; per-project sections kept open across automatic refreshes) and the footer link are kept | **Passed** |
| Configuration unchanged: `wrangler.jsonc` identical (settings database bound by name, `keep_vars`, Cron Trigger every 15 minutes, routes); no variable, secret or Access change | **Passed** (diff and deploy dry run) |
| Regression suites on the merged tree: worker 46/46, history and administration 82/82, synchronisation 103/103, UI 141/141 (local `wrangler dev`, Chromium 360×700), smoke 70/70 | **Passed** |
| `main` build (Workers Builds) | **Passed**: version uploaded, not deployed (Version ID in the M012 handover) |
| Production runs M012: public headline key served, new Statistics page and assets live, every admin page and endpoint (including the key upload) redirects to Access sign-in; public status and history contain tracker fields only (no headline, roadmap, artwork or GitHub data) | **Passed** (2026-12-16, after the owner deployed) |

## 13. Privacy hotfix

Website `main` (2026-12-17). Offline and local browser checks; production after the owner deploys.

| Check | Result |
|---|---|
| Public status: only current sessions (no ended), no events, no history counts; latest build/check/test kept | **Passed** (offline) |
| Old public history URL answers 404 without data, on the custom domain and on a `workers.dev`-style host | **Passed** (offline) |
| Signed-in history refused without sign-in (401), with a token for another Access application (401), without Access configured (503), and the local development bypass never applies off localhost; History page refused without sign-in and not cached | **Passed** (offline) |
| Signed-in history complete (every event, ended sessions) and `no-store, private` | **Passed** (offline and in the browser) |
| Browser (Chromium 360×700, local `wrangler dev`): Live page without history or ended sessions and never requesting history; History entry marked as sign-in; old `/dev/#history` link opens the signed-in page; filters, details, Load all | **Passed** (UI suite 138/138) |
| Regression suites: worker 47/47, history and administration 97/97, synchronisation 104/104, smoke 70/70; footer link kept | **Passed** |
| Version and branch preview addresses redirect to Access sign-in | **Passed** (2026-12-17) |
| Website `main` build (Workers Builds); its preview address behind Access | **Passed** (2026-12-17) |
| Production deployment and public re-check | **Passed** (2026-12-17: the public history API answers 404 on frogbox.games) |
| Raw tracker records on GitHub | **Open**: awaiting the owner's decision on this repository's visibility ([ROADMAP](ROADMAP.md#privacy-hotfix-2026-12-17)) |

## 14. Public build sharing

Website `main` (2026-12-17, on top of the privacy hotfix). Offline and local browser checks; production after the owner deploys.

| Check | Result |
|---|---|
| Off by default; no public link while off; the toggle refused without sign-in and a refused toggle changes nothing | **Passed** (offline) |
| Owner enables: setting persisted; public status gets only `{url, file, version}` for the newest Windows build (a pre-release here); no notes, other releases, other assets or repository id in public; never in the sandbox view | **Passed** (offline) |
| Private repository with sharing on: not shared; hidden project: not shared | **Passed** (offline) |
| A newer release found by the synchronisation replaces the link; turning sharing off removes it while the Administration still lists the build | **Passed** (offline) |
| Browser (Chromium 360×700, local `wrangler dev`): Windows build link and sharing state in the Administration, toggle on and off; Live Download button only when shared; non-GitHub links dropped; no overflow | **Passed** (UI suite 146/146) |
| Regression suites: worker 47/47, history and administration 97/97, synchronisation 120/120, smoke 70/70 | **Passed** |
| Website `main` build (Workers Builds); its preview address behind Access | **Passed** (2026-12-17) |
| Production deployment and public re-check | **Passed** (2026-12-17: shared projects carry only `{url, file, version}`) |
| Download availability fix: newer release file still uploading keeps the previous build with `updating`; failed repository scan keeps it; switch once downloadable; running tracker build shows `updating`; failed build keeps it; never in the sandbox view (the old code fails these checks) | **Passed** (offline, synchronisation 128/128) |
| Browser: "Update in progress" beside the kept Download button | **Passed** (UI suite 147/147); regression suites worker 47/47, history and administration 97/97, smoke 70/70 |
| Fix: website `main` build; production deployment | Build **passed**, preview behind Access; deployment **pending** (owner) |

