# Verification record

This file separates what has been verified from what has only been implemented. Update it whenever a check is run.

## 1. Automated offline tests (no network, no token)

These run against `tools/mock-github.py`, an in-memory GitHub Issues API with fault injection.

| Suite | Command | Covers | Last result (2026-12-15, GDT 0.2.0) |
|---|---|---|---|
| Reporter, bash | `bash tools/test-offline.sh` | opt-out; no folder-name default; session / project / event records; heartbeat without events; prompt never published; attribution with and without identity (D1); build / check / test with 0 / 3 / other exit codes, `--dry-run`, auto-detected `-DryRun` (D3); Stop during a running build (D4); late async PostToolUse (D5); Interrupt keeps the issue open, StopFailure, PostToolUseFailure, subagent tool calls (D6); killed wrapper → `aborted`; commission with and without identity; offline queueing and recovery; uncertain comment write re-checked, not duplicated; end, close and resume; simulated Git Bash hand-over to `gdt.ps1` (args and stdin); every published record validated against the v2 schemas | **54 passed, 0 failed** (Linux, bash 5.2, jq 1.7) |
| Reporter, PowerShell | `bash tools/test-offline.sh ps1` | the same scenarios against `gdt.ps1` (except the Git Bash hand-over) | **52 passed, 0 failed** (PowerShell 7.4 on Linux) |
| Installer | `bash tools/test-install.sh` | release pinning (untagged refused, `-Ref` must be a tag); required public name; dry run changes nothing; existing hooks, permissions and CLAUDE.md kept; 10 GDT hooks added; LF rule; opaque project id; version and commit recorded; re-run changes nothing; alias rename keeps `project_id`; opt-out; hand-edited block is a conflict / `-Force`; uninstall restores the original content; v1 migration | **40 passed, 0 failed** (PowerShell 7.4 on Linux) |

Static checks: `gdt.ps1`, `install.ps1` and `smoke-test.ps1` are ASCII-only and contain no `??`, `?.`, ternary, `&&` or `||`.

## 2. Live checks

| Check | Result |
|---|---|
| `tools/smoke-test.sh` from a Claude Code **web** session with GameDevTracker attached, **no token** (proxy path) | **Passed**, 20/20 (2026-12-15). Session issue #8 (closed), test project record #9. Records are `user.login = crosenlund79` via the Claude GitHub App. The proxy appends a footer after the JSON block; parsing is unaffected. |
| `tools/smoke-test.ps1` with a token on Windows | **Not run** (needs the owner's machine). M003. |
| Any Unity or Godot build, compile check or test | **Not run**, by scope. Nothing reports or claims an engine result. |

## 3. M003 checklist (real world)

Run in `GameDevTrackerTest` after installing a tagged release. Tick each item on each Windows machine (Desktop, Laptop, Shadow PC) unless marked web.

**Preparation (once per machine)**
- [ ] Git for Windows installed. `FROGBOX_MACHINE` and `FROGBOX_TRACKER_TOKEN` set ([MACHINE_SETUP.md](MACHINE_SETUP.md)). Claude Code 2.1.335 or later.
- [ ] `powershell -NoProfile -ExecutionPolicy Bypass -File tools/smoke-test.ps1` passes from a GameDevTracker clone.
- [ ] `tools/install.ps1 -Target <GameDevTrackerTest clone> -PublicName "Tracker Sandbox" -TestProject -Ref gdt-v0.2.0 -DryRun`, then without `-DryRun`. Re-running reports everything `unchanged`. Commit.

**Behaviour** (V-numbers from the review)

| # | Check | How |
|---|---|---|
| V2 | SessionEnd lands within its budget on Windows PowerShell 5.1 | `/exit`; the session issue shows `ended` and is closed within ~10 s |
| V3 | A closed terminal or a reclaimed web container | close the window / leave a web session to expire; the record becomes `stale` by rule (12 h) if no `ended` arrives |
| V4 | No `working` left behind after a turn | 20 short turns ending right after a tool call; none stays `working` |
| V5 | No console window flashes | watch a normal session |
| V6 | Workers survive the hook, and nothing is left behind | `Get-Process powershell` during work and 25 min after the last prompt |
| V7 | `GDT_SESSION_ID` reaches both tools | `gdt.sh show` from the Bash tool and `gdt.ps1 show` from the PowerShell tool show the same session |
| V10 | Two sessions in one checkout | two terminals; `gdt run` in each is attributed to its own session; a run from a plain terminal is `session_id: null` |
| R1 | Results | `gdt run --kind check -- cmd /c exit 0`, `exit 3`, `exit 1`, `--dry-run`: succeeded / not_run / failed / dry_run, and the project's latest check is right |
| R2 | Network interruption | disconnect, do a turn and a result, reconnect, do another turn: everything arrives once |
| R3 | Opt-out | `-Disable`: nothing new appears; `-Enable` restores |
| R4 | Upgrade and rollback | install `-Ref` of the current tag, then the previous tag, then current again; hooks and own settings stay intact |
| V1 (web) | Web reporting | a web session in GameDevTrackerTest **without** GameDevTracker in its repositories: `gdt.log` shows HTTP 403/404 and development is unaffected. **With** it: records appear. |
| V8, V9 | Unity timeout, Worker load | not M003 (M004 and M006) |

Record the results in this file, fix issues, and tag `gdt-v0.2.x`.

## 4. Known limitations (not yet verified, or by design)

- Windows PowerShell 5.1 itself hasn't executed the new code. Compatibility rests on static rules and on PowerShell 7 runs.
- Console-window visibility, detached-process survival and the SessionEnd timing on Windows are unknown (V2, V5, V6).
- The project record merge can race when two machines record the same kind within about a second. History stays correct, and the next event repairs the record.
- In web sessions, reporting works only if GameDevTracker is attached to that session; there is no token there by design.
- A session that dies without `SessionEnd` stays open until readers derive `stale` (12 h). There's no janitor.
- Event comments accumulate on one issue per project. GitHub handles thousands, and readers page with `since`. Revisit in M006 if needed.
