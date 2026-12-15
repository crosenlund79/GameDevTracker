# Machine setup

You set up each machine (Desktop, Laptop, Shadow PC, Claude Code Web) once. Game repos need nothing machine-specific.

## 1. Tracker token (once, shared by all machines)

Create a **fine-grained personal access token** as `crosenlund79` at GitHub → Settings → Developer settings → Fine-grained tokens:

- **Resource owner:** crosenlund79
- **Repository access:** Only select repositories → `GameDevTracker`
- **Permissions:** Repository → **Issues: Read and write**. Metadata: read is added automatically. Nothing else.
- **Expiry:** your choice. When it expires, reporting silently stops; development is never blocked.

Only tokens of the repo owner produce authoritative records (see [PROTOCOL.md](PROTOCOL.md#authority-rule-consumers-must-apply)).

## 2. Windows machines (Desktop, Laptop, Shadow PC)

You need:
- Windows PowerShell 5.1 (built in).
- Git for Windows (Claude Code recommends it anyway).

Nothing else to install. You don't need to change the execution policy, because the hooks pass `-ExecutionPolicy Bypass` per call.

If `FROGBOX_MACHINE` and `FROGBOX_TRACKER_TOKEN` already exist as user environment variables, skip to the check. Otherwise, in PowerShell:

```powershell
[Environment]::SetEnvironmentVariable('FROGBOX_MACHINE', 'Desktop', 'User')   # Laptop, ShadowPC, ...
```

The next block sets the token without echoing it:

```powershell
$s = Read-Host 'Tracker token' -AsSecureString
$b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
[Environment]::SetEnvironmentVariable('FROGBOX_TRACKER_TOKEN', [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b), 'User')
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b); Remove-Variable s, b
```

Open a **new** terminal, then check (this prints only True/False and the machine name, never the token):

```powershell
"$env:FROGBOX_MACHINE / token set: $([bool]$env:FROGBOX_TRACKER_TOKEN)"
```

Optional live check from a clone of this repo. It creates a "Tracker Test" issue, verifies it through the public API and closes it:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/smoke-test.ps1
```

## 3. Claude Code on the web (unverified)

The Linux port `gdt.sh` (bash, curl, jq) passed the same live smoke test in a Claude Code web container. The real web wiring hasn't been verified yet:

- Set `FROGBOX_MACHINE=ClaudeWeb` in the cloud environment's environment variables.
- Environment variables are stored in plain text, so decide deliberately how to supply `FROGBOX_TRACKER_TOKEN`. Options:
  - an environment variable, accepting the plain-text storage
  - a network secret for `api.github.com`, if the environment offers one
- The environment's network policy must allow `api.github.com`.
- Unverified: that project `.claude/settings.json` hooks fire in web sessions, and that the session's GitHub proxy lets the token through. Without a token, reporting is simply off.

## Troubleshooting

The local log contains no token, prompts or other secrets. It lives at:
- Windows: `%LOCALAPPDATA%\FrogBox\gdt\gdt.log`
- Linux: `~/.local/state/frogbox-gdt/gdt.log`

From a game repo, `powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 show` prints the current session's record and its issue number.
