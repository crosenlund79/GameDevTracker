# GDT status protocol v1

GameDevTracker is the public status register. **GitHub Issues in `crosenlund79/GameDevTracker` are the data store.** There's no server, database or other service.

## Records

- **One issue per Claude Code session.** Concurrent sessions, whether on different machines or in the same repo, write to different issues, so they can never overwrite each other.
- Title: `[GDT] <project> | <machine> | <first 8 chars of session id>` (for humans only; don't parse it).
- Labels:
  - `gdt-session` on every record.
  - `gdt-status:<status>`, which is replaced on every update.
  - `gdt-project:<project_id>`.
- Body: a marker line `<!-- frogbox-gdt:v1 -->`, then the record as a fenced ```` ```json ```` block, validated by [`schema/status.v1.schema.json`](../schema/status.v1.schema.json).
- Issue state: **open** while the session is alive. **Closed** when the session ends (status `offline` or `interrupted`). It reopens if the session is resumed.

## Statuses

| status | meaning | set by |
|---|---|---|
| `idle` | Connected / Idle: session open, Claude not working | `SessionStart`, `Stop` |
| `working` | Claude is processing a prompt | `UserPromptSubmit`, or `PostToolUse` after waiting |
| `building` | A real build command is running | `gdt build` |
| `waiting_for_input` | Claude is blocked on a permission prompt or a question | `Notification`, or `PreToolUse(AskUserQuestion)` |
| `build_succeeded` / `build_failed` | Exit code of the last real build command | `gdt build` only |
| `completed` | The commission is explicitly finished | `gdt set completed`, run by Claude per CLAUDE.md |
| `interrupted` | The user interrupted, or the session ended mid-work | `Interrupt`, or `SessionEnd` while active |
| `offline` | The session ended normally | `SessionEnd` |

When Claude finishes a response (`Stop`), the status becomes `idle`, never `completed`. A `Stop` doesn't overwrite `completed`, `build_succeeded` or `build_failed`; those stay until the next prompt.

## Derived state (consumers)

- **Unresponsive:** the status is `working` or `building` and `now - last_heartbeat > 15 min`. The reporter never publishes this, because a dead machine can't report it.
- **Active sessions:** open issues with label `gdt-session`.

## Authority rule (consumers MUST apply)

A record is authoritative only if **all** of these hold:
1. `issue.user.login` equals the tracker repo owner (`crosenlund79`). Records are created with the owner's `FROGBOX_TRACKER_TOKEN`.
2. The issue has the `gdt-session` label.
3. The body contains the `<!-- frogbox-gdt:v1 -->` marker and a JSON block that validates against the schema.

Ignore everything else, including comments, issues by anyone else, and malformed bodies. Only the owner and collaborators can edit an issue body or labels, so keep the repo free of collaborators.

## Reading publicly (no auth)

```
GET https://api.github.com/repos/crosenlund79/GameDevTracker/issues?labels=gdt-session&state=open&creator=crosenlund79&per_page=100
```

Parse the ```` ```json ```` block from each `body`. Unauthenticated requests are limited to 60 per hour per IP, so cache.

## Published fields (exhaustive)

`schema, gdt_version, project, project_id, machine, session_id, status, started_at, last_heartbeat, updated_at, completed_at, last_build{result, finished_at}, seq`.

Nothing else is ever published: no prompts, logs, source, paths, repo URLs or credentials. `project` and `machine` are filtered to `[A-Za-z0-9 _.-]`.

## Heartbeat & concurrency (reporter internals)

- Local state lives in `%LOCALAPPDATA%\FrogBox\gdt\sessions\` on Windows and `$XDG_STATE_HOME/frogbox-gdt/sessions/` on Linux. It's never published.
- Hooks only update the local state file under a short lock, then spawn a detached `flush`. This keeps hooks fast and non-blocking.
- `flush` holds a per-session publish lock and always publishes the **latest** local state. After each request it re-checks `seq`, so an older state can never land after a newer one.
- While the status is `working` or `building`, exactly one detached heartbeat worker per session wakes every 5 min.
  - Each worker holds a token. It exits as soon as any of these is true:
    - its token is superseded
    - the status is no longer active
    - there has been no Claude activity for 20 min (unless a build process is alive)
    - it has run for 8 h
  - The token and status are re-checked inside the state lock, so a stale worker can't overwrite a newer state.
  - There's no permanently running service.
- Every failure (no token, no network, GitHub error) is logged to the local `gdt.log` and swallowed. Hooks always exit 0.
- `SessionStart` re-sends any earlier session's unpublished final state (for example, when the network was gone at exit).
