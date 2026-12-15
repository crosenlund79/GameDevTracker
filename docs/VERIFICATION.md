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
| V2 SessionEnd within its budget on Windows PowerShell 5.1 | S8 (hook timing) + M9 (`/exit`, ended and closed within ~10 s) | pending | pending | pending |
| V3 closed terminal | optional: close the window while idle; with no `ended`, readers derive `stale` (12 h) | pending | pending | pending |
| V4 no `working` left behind | S1 + M2/M3/M5 (every turn ends `idle`) | pending | pending | pending |
| V5 no console window flashes | M10 | pending | pending | pending |
| V6 workers survive the hook; nothing left behind | S3/S4 (heartbeat worker settles the aborted build) + M10 (no `gdt.ps1` processes 25 min later) | pending | pending | pending |
| V7 `GDT_SESSION_ID` reaches both tools | M11 | pending | pending | pending |
| V10 two sessions in one checkout; plain-terminal run unattributed | S5 + M7 | pending | pending | pending |
| R1 results matrix | S2 (succeeded, failed, not_run via exit 3 and a missing tool, dry_run via flag and auto-detection) + M2 | pending | pending | pending |
| R2 network interruption | S7 (unreachable tracker, delivered exactly once) + M8 (real network off; Desktop and Laptop only) | pending | pending | n/a |
| R3 opt-out | S9 (`GDT_DISABLE=1`). The installer's `-Disable` / `-Enable` is verified offline (test-install). | pending | pending | pending |
| R4 upgrade and rollback | not testable until a second tag exists: run at the first `gdt-v0.2.x` (`install.ps1 -Ref` new, old, new) | n/a | n/a | n/a |
| Aborted operation | S4 + M4 (Esc during a foreground build) | pending | pending | pending |
| OI-1 race (0.2.1 fix) | S6 (two publishers acting as two machines, then `reconcile`; record must equal history) | pending | pending | pending |
| V1 (web, best effort) | ACCEPTANCE.md, optional section | pending (optional) | | |
| V8, V9 | not M003 (M004 and M006) | | | |

Record results here from the machines' result files, fix issues, and release `gdt-v0.2.x`.

## 4. Known limitations (not yet verified, or by design)

- Windows PowerShell 5.1 itself hasn't executed the new code. Compatibility rests on static rules and on PowerShell 7 runs.
- Console-window visibility, detached-process survival and the SessionEnd timing on Windows are unknown (V2, V5, V6).
- **OI-1 (resolved in 0.2.1, verified offline only):** concurrent project-record merges could drop a result from `latest_results`. In 0.2.1, history is authoritative and the record is reconciled and verified ([DESIGN.md §12](DESIGN.md#12-resolved-issues)). The real-GitHub confirmation is S6 of the Windows acceptance run. A stale write landing after all three verification rounds is theoretically possible; the next event or `gdt reconcile` repairs it.
- In web sessions, reporting works only if GameDevTracker is attached to that session; there is no token there by design.
- A session that dies without `SessionEnd` stays open until readers derive `stale` (12 h). There's no janitor.
- Event comments accumulate on one issue per project. GitHub handles thousands, and readers page with `since`. Revisit in M006 if needed.
