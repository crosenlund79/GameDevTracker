# Changelog

## Unreleased (documentation and test tooling; no reporter change)

- M003 preparation: GameDevTrackerTest sandbox installed from `gdt-v0.2.0`, with acceptance scripts in that repository.
- OI-1 documented and reproduced: concurrent project-record merges can drop a result. `tools/race-repro.sh`; a `latency` option in `tools/mock-github.py`. Readers derive latest results from history (PROTOCOL.md).
- `tools/test-install.sh` runs the installer from an untagged copy of the working tree, so it no longer fails when the checkout sits on a release tag.
- Corrected: release status (the tag push and default-branch switch are owner steps) and the "next event repairs the record" claim.

## 0.2.0 (2026-12-15), M002 architecture hardening

Breaking: protocol v2. v1 records and v1 installs need the installer (`-PublicName` migrates a v1 config).

- Records: session (live state), project (latest verified result per kind), event comments (permanent history, deduplicated by `event_id`). Schemas `session`, `project`, `event`, `config` v2.
- Claude activity, operation, results and lifecycle are separate fields. The `building`, `build_*` and `completed` statuses are removed.
- Attribution only from a known session id (hook payload, `--session`, `GDT_SESSION_ID`). The v1 pointer guess is removed. Unknown identity: project-level result, `session_id: null`.
- Results: `build` / `check` / `test`, with `succeeded` / `failed` / `not_run` (exit 3) / `dry_run` / `aborted`. Dry runs are auto-detected and never count as success.
- Lifecycle: Interrupt keeps the session open; Stop doesn't touch a running operation; `StopFailure`, `PostToolUseFailure`; late async `PostToolUse` can't revive a finished turn; minimal `SessionEnd` with an 8 s hook timeout.
- Heartbeats update the session record only, never history.
- Recovery: durable outbox, uncertain writes re-checked before retry, no blind issue creation, retry on any hook.
- One hook command (`bash .claude/gdt/gdt.sh hook <Event>`); Windows hand-over to `gdt.ps1`; WSL-safe.
- Config: stable opaque `project_id`, required `public_name`, `enabled: false` opt-out, `lifecycle`, `test`; `GDT_DISABLE=1`.
- Web: best effort through the session's GitHub proxy when no token is set (`CLAUDE_CODE_REMOTE`); machine `web`.
- Installer: idempotent, `-DryRun`, `-Uninstall`, `-Ref <tag>`, release pinning, non-destructive merge of hooks, CLAUDE.md and `.gitattributes`, `install.json` with version and source commit.
- Tests: offline suites with a mock GitHub (`tools/test-offline.sh [ps1]`, `tools/test-install.sh`); live smoke tests updated to v2.

## 0.1.0 (M001)

Status protocol v1, `gdt.ps1` / `gdt.sh`, hook template, installer, live smoke tests.
