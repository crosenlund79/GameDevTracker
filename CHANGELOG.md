# Changelog

## 0.2.4 (2026-12-16), encrypted commission headline

- **New command `headline`.** `gdt headline "M008 - Gunships and aerial combat"` sets the session's commission headline; `gdt headline --clear` removes it (`--session ID` as for the other commands). The headline is **never published in plaintext**: the reporter encrypts it with the FrogBox Dev Center public key (RSA-OAEP, SHA-1, 2048-bit) and publishes only `headline: {kid, ct}` in the session record. The Dev Center alone holds the private key. The text is cleaned (whitespace collapsed, control characters removed) and cut to 100 characters (fewer if multi-byte text would not fit one RSA block). It's never logged, stored locally, queued or turned into a history event. A change bumps `seq` and republishes the record. Always exits 0; without a key (or without `openssl` in `gdt.sh`) the headline is simply not reported.
- The key comes from `https://frogbox.games/api/gdt/key` (`frogbox.gdt.key/1`), is validated, and is cached locally for 24 h, with the stale cache as fallback. `GDT_KEY_URL` overrides the URL for testing (`file://` allowed).
- Schema: optional `headline` property in `session.v2` (non-breaking; older reporters omit it, `$id` unchanged). PROTOCOL documents the field, the published-fields list and the key endpoint.
- The managed `CLAUDE.md` block asks Claude to set the headline at the start of every commission (id and title only).
- Tests: offline cases for set, round-trip decryption, non-ASCII text, truncation, clear, missing key, stale-cache fallback, no plaintext anywhere, and no history event (both reporters).

## 0.2.3 (2026-12-15), operational readiness (M008)

- **Interrupted commands no longer count as failures.** `gdt run` records `aborted` instead of `failed` when the wrapped command exits with `130`, `137` or `143` (interrupted or killed), or with `0xC000013A` (Ctrl+C) on Windows. Like `not_run` and `dry_run`, `aborted` never changes the project's latest verified results. No schema change: `aborted` already existed; its description now covers this case.
- **A session's start is always recorded.** A session first seen by a hook other than `SessionStart` now emits `session_started` with source `first_seen`, as DESIGN.md intended ("first sight"). Typically this is the session that ran the installer. Found in the M008 review: two first sessions after installation had an end but no start.
- New docs:
  - [OPERATIONS.md](docs/OPERATIONS.md): the handover;
  - [DEVELOPMENT_CONVENTION.md](docs/DEVELOPMENT_CONVENTION.md): the mandatory GitHub convention, with a short form for `CLAUDE.md`;
  - [ADOPTION.md](docs/ADOPTION.md): the adoption prompt for existing games.
- Tests: offline cases for exit codes 130 and 143, and for first sight outside `SessionStart`.

## 0.2.2 (2026-12-15), standard web startup

- The managed `CLAUDE.md` block adds the standard Claude Code on the web procedure, verified with Pocket Pistons. Once the session has started, Claude attaches the tracker repository once with push access (`add_repo`) and runs `gdt.sh flush` to publish the queued records; later hooks publish on their own. If attaching is unavailable or refused, Claude doesn't retry in that session. Reporting stays best-effort.
- No reporter, protocol or schema change. The scripts change only their version number.
- Docs: INTEGRATION (web startup section, `flush` command), DESIGN §8.

## 0.2.1 (2026-12-15), OI-1 fix and M003 preparation

- **Concurrent result merges fixed (OI-1).** Permanent event history is authoritative, and the project record's `latest_results` is a recoverable cache (AD-19).
  - Every event reconciles the record from history, per kind, by (`finished_at`, `event_id`), from comments since the record's `updated_at` minus 10 min, paged.
  - Each write is verified and repaired up to 3 times.
  - Duplicate and delayed events can't regress a kind. Heartbeats make no extra requests.
- New command `reconcile`: rebuilds the project record from the whole history.
- Issue lookups page beyond 100 results.
- PowerShell: GitHub list responses are flattened. In 0.2.0, a list could arrive as one item: comment paging silently stopped at the first page, and a session lookup with a lost local cache could fail once several session issues matched.
- Tests:
  - offline cases for a dropped result, a delayed older result, a duplicate event, a multi-page rebuild, a record without `updated_at`, and heartbeat request economy;
  - `tools/race-repro.sh` (bash, PowerShell or mixed) now must pass;
  - mock `latency` option and issue-list paging;
  - `test-install.sh` runs from an untagged source copy.
- Docs:
  - OI-1 analysis and resolution (DESIGN §12, PROTOCOL);
  - release status corrected (tag pushes and the default-branch switch are owner steps);
  - the incorrect "next event repairs the record" claim removed;
  - GameDevTrackerTest sandbox and Windows acceptance (ROADMAP, VERIFICATION).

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
