# Machine setup

Set up each machine once. Game repositories need nothing machine-specific.

## Requirements

| Machine | Reporting | Needs |
|---|---|---|
| Desktop, Laptop, Shadow PC | **mandatory** | Windows PowerShell 5.1 (built in), **Git for Windows** (Claude Code runs hooks in its Git Bash), Claude Code **2.1.335 or later** (`Interrupt` hook; 2.1.296 or later for `GDT_SESSION_ID` in the PowerShell tool), `FROGBOX_MACHINE`, `FROGBOX_TRACKER_TOKEN` |
| Claude Code on the web | best effort | nothing to configure; see §3 |

## 1. Tracker token (once, shared by the Windows machines)

Create a **fine-grained personal access token** as `crosenlund79` at GitHub → Settings → Developer settings → Fine-grained tokens:
- **Repository access:** only `GameDevTracker`.
- **Permissions:** Repository → **Issues: Read and write**. Metadata read is added automatically. Nothing else.
- **Expiry:** your choice. When it expires, reporting stops quietly; development is never blocked.

Only the repository owner's writes are authoritative (see [PROTOCOL.md](PROTOCOL.md#authority-rule-readers-must-apply)).

## 2. Windows machines

If `FROGBOX_MACHINE` and `FROGBOX_TRACKER_TOKEN` already exist as user environment variables, skip to the check. The machine name is normalised: `Desktop`, `Laptop`, `ShadowPC` / `Shadow PC` become `desktop`, `laptop`, `shadow`.

```powershell
[Environment]::SetEnvironmentVariable('FROGBOX_MACHINE', 'Desktop', 'User')   # Laptop, ShadowPC
```

Set the token without echoing it:

```powershell
$s = Read-Host 'Tracker token' -AsSecureString
$b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
[Environment]::SetEnvironmentVariable('FROGBOX_TRACKER_TOKEN', [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b), 'User')
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b); Remove-Variable s, b
```

Open a **new** terminal and check. This prints only the machine name and True/False:

```powershell
"$env:FROGBOX_MACHINE / token set: $([bool]$env:FROGBOX_TRACKER_TOKEN)"
```

Optional live check from a clone of this repository. It creates a "Tracker Test" session issue (labelled `gdt-test`), checks it through the public API and closes it:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/smoke-test.ps1
```

## 3. Claude Code on the web (best effort)

- **Don't store `FROGBOX_TRACKER_TOKEN` in cloud environments.** Environment variables there are plain text, and the token isn't needed.
- Without a token, the reporter relies on the session's GitHub proxy. Writes succeed only when **GameDevTracker is one of the session's repositories** (verified 2026-12-15). Otherwise they're refused, logged and ignored.
- **Standard startup (GDT 0.2.2+):** start a single-repository session on the game. Its hooks initialize and queue records. On its first turn, Claude attaches GameDevTracker once (push access) and runs `gdt.sh flush`; later hooks publish automatically. You don't need to ask: the `FrogBox GDT` block in the game's `CLAUDE.md` tells Claude to do it, and not to retry where attaching is unavailable. Verified with Pocket Pistons. Details: [INTEGRATION.md](INTEGRATION.md#claude-code-on-the-web-standard-startup).
- The machine is reported as `web` automatically (`CLAUDE_CODE_REMOTE`); `FROGBOX_MACHINE` isn't needed.
- A web session can end without `SessionEnd` when its container is reclaimed. Readers then mark it `stale` after 12 h.

## Troubleshooting

The local log contains no token, prompts or paths:
- Windows: `%LOCALAPPDATA%\FrogBox\gdt\v2\gdt.log`
- Linux and web: `~/.local/state/frogbox-gdt/v2/gdt.log`

From a game repository, `bash .claude/gdt/gdt.sh show` (or `gdt.ps1 show`) prints the current session's record, the auth mode and the number of pending events. `GDT_DISABLE=1` turns reporting off on a machine.
