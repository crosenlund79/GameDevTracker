<#
  FrogBox GameDevTracker (GDT) reporter - Windows PowerShell 5.1+ / PowerShell 7+.

  Publishes approved session status metadata to GitHub Issues in the tracker repo.
  One issue per Claude Code session, so concurrent sessions never overwrite each other.

  Usage (from a consuming repo, path relative to repo root):
    powershell -NoProfile -ExecutionPolicy Bypass -File .claude/gdt/gdt.ps1 <command> [args]

  Commands:
    hook <Event>          Called by Claude Code hooks (reads hook JSON on stdin).
    set <status>          Manually set status (e.g. completed). Uses $env:GDT_SESSION_ID
                          or the most recently active session for this repo.
    build <exe> [args..]  Run a real build command; reports building -> build_succeeded/failed
                          from its exit code. Returns the build's exit code.
    show                  Print the local state of the current session (no secrets).
    flush <sessionId>     (internal) publish latest local state.
    heartbeat <sid> <tok> (internal) heartbeat worker.

  Environment: FROGBOX_MACHINE, FROGBOX_TRACKER_TOKEN (never printed or logged).
  Reporting failures never block development: every path exits 0 except 'build',
  which returns the build command's own exit code.
#>
# No param() block on purpose: build arguments such as -Command or -quit must pass through untouched.
$Command = 'help'; $Rest = @()
if ($args.Count -gt 0) { $Command = [string]$args[0]; $Rest = @($args | Select-Object -Skip 1 | ForEach-Object { [string]$_ }) }

$ErrorActionPreference = 'Stop'
$GDT_VERSION = '0.1.0'
$GDT_SCHEMA = 'frogbox.gdt.status/1'
$HEARTBEAT_SECONDS = 300
if ($env:GDT_HEARTBEAT_SECONDS -match '^\d+$' -and [int]$env:GDT_HEARTBEAT_SECONDS -ge 5) { $HEARTBEAT_SECONDS = [int]$env:GDT_HEARTBEAT_SECONDS }  # testing only
$IDLE_STOP_MINUTES = 20      # heartbeat worker stops if no Claude activity for this long
$WORKER_MAX_HOURS = 8
$ACTIVE = @('working', 'building')
$ALL_STATUSES = @('idle', 'working', 'building', 'waiting_for_input', 'build_succeeded', 'build_failed', 'completed', 'interrupted', 'offline')

$IsWin = ($env:OS -eq 'Windows_NT')

# ---------------------------------------------------------------- utilities

function NowUtc { [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ') }
function ParseUtc([string]$s) {
  if (-not $s) { return [DateTime]::MinValue }
  return [DateTime]::Parse($s, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AdjustToUniversal,AssumeUniversal')
}

function StateDir {
  if ($IsWin -and $env:LOCALAPPDATA) { $d = Join-Path $env:LOCALAPPDATA 'FrogBox\gdt' }
  elseif ($env:XDG_STATE_HOME) { $d = Join-Path $env:XDG_STATE_HOME 'frogbox-gdt' }
  else { $d = Join-Path $HOME '.local/state/frogbox-gdt' }
  if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
  return $d
}

function Log([string]$msg) {
  # Local diagnostic log only. Never contains the token.
  try {
    $p = Join-Path (StateDir) 'gdt.log'
    if ((Test-Path $p) -and ((Get-Item $p).Length -gt 512KB)) { Move-Item $p "$p.1" -Force }
    [IO.File]::AppendAllText($p, "$(NowUtc) [$PID] $msg`n")
  } catch {}
}

function Clean([string]$s, [int]$max) {
  # Approved metadata only: restrict to a safe character set.
  if (-not $s) { return '' }
  $c = ($s -replace '[^A-Za-z0-9 _.\-]', '').Trim()
  if ($c.Length -gt $max) { $c = $c.Substring(0, $max) }
  return $c
}

function Slug([string]$s) { return (($s.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')) }

function WriteJsonFile([string]$path, $obj) {
  $tmp = "$path.$PID.tmp"
  [IO.File]::WriteAllText($tmp, ($obj | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false))
  Move-Item -LiteralPath $tmp -Destination $path -Force
}

function ToHash($o) {
  if ($null -eq $o) { return $null }
  if ($o -is [Collections.IDictionary]) { return $o }
  $h = [ordered]@{}
  foreach ($p in $o.PSObject.Properties) {
    if ($p.Value -is [Management.Automation.PSCustomObject]) { $h[$p.Name] = ToHash $p.Value }
    elseif ($p.Value -is [DateTime]) { $h[$p.Name] = $p.Value.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }  # PS7 auto-converts dates
    else { $h[$p.Name] = $p.Value }
  }
  return $h
}

function ReadJsonFile([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  try { return ToHash ([IO.File]::ReadAllText($path) | ConvertFrom-Json) } catch { return $null }
}

function TakeLock([string]$path, [int]$timeoutMs) {
  $deadline = [DateTime]::UtcNow.AddMilliseconds($timeoutMs)
  while ($true) {
    try { return New-Object IO.FileStream($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None, 1, [IO.FileOptions]::DeleteOnClose) } catch {}
    try { if (([DateTime]::UtcNow - (Get-Item -LiteralPath $path).LastWriteTimeUtc).TotalSeconds -gt 120) { Remove-Item -LiteralPath $path -Force } } catch {}
    if ([DateTime]::UtcNow -gt $deadline) { return $null }
    Start-Sleep -Milliseconds 100
  }
}
function DropLock($fs, [string]$path) {
  if ($fs) { try { $fs.Dispose() } catch {}; try { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue } catch {} }
}

function ProcAlive($procId) {
  if (-not $procId) { return $false }
  return [bool](Get-Process -Id ([int]$procId) -ErrorAction SilentlyContinue)
}

# ---------------------------------------------------------------- config

function LoadConfig {
  $cfg = ReadJsonFile (Join-Path $PSScriptRoot 'config.json')
  if (-not $cfg) { $cfg = [ordered]@{} }
  $name = Clean ([string]$cfg['project_name']) 60
  if (-not $name) { $name = 'Unnamed Project' }
  $repo = [string]$cfg['tracker_repo']
  if ($repo -notmatch '^[A-Za-z0-9_.\-]+/[A-Za-z0-9_.\-]+$') { $repo = 'crosenlund79/GameDevTracker' }
  $machine = Clean $env:FROGBOX_MACHINE 40
  if (-not $machine) { $machine = 'unknown' }
  return @{ project = $name; project_id = (Slug $name); repo = $repo; machine = $machine }
}

function SessionPaths([string]$sid) {
  $d = Join-Path (StateDir) 'sessions'
  if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
  return @{
    state     = Join-Path $d "$sid.json"
    statelock = Join-Path $d "$sid.lock"
    pub       = Join-Path $d "$sid.pub.json"
    publock   = Join-Path $d "$sid.publock"
  }
}

function CurrentPointer {
  # Fallback for 'set' when GDT_SESSION_ID is not in the environment: last active session per repo.
  $key = Slug ([string]$PSScriptRoot)
  if ($key.Length -gt 80) { $key = $key.Substring($key.Length - 80) }
  return Join-Path (StateDir) "current-$key.txt"
}

function ValidSid([string]$sid) { return ($sid -match '^[A-Za-z0-9_\-]{1,80}$') }

# ---------------------------------------------------------------- state changes

# Apply $mutator (scriptblock receiving the state hashtable) under the state lock.
# The local state file is always saved; seq is bumped and the state returned only when a
# PUBLIC field changed (so activity-only updates never cause a network call).
# Locals use a __ prefix because mutator scriptblocks see caller variables via dynamic scope.
function UpdateState([string]$__sid, [scriptblock]$__mut) {
  $__p = SessionPaths $__sid
  $__lock = TakeLock $__p.statelock 3000
  try {
    $__cfg = LoadConfig
    $__s = ReadJsonFile $__p.state
    $__new = $false
    if (-not $__s) {
      $__new = $true
      $__t = NowUtc
      $__s = [ordered]@{
        session_id = $__sid; status = 'idle'; started_at = $__t; last_heartbeat = $__t; updated_at = $__t
        completed_at = $null; last_build = $null; seq = 0; last_activity = $__t
        hb_token = $null; hb_pid = $null; build_pid = $null
      }
    }
    $__s.project = $__cfg.project; $__s.project_id = $__cfg.project_id; $__s.machine = $__cfg.machine
    $__pubBefore = (PublicRecord $__s | ConvertTo-Json -Depth 6 -Compress)
    $__allBefore = ($__s | ConvertTo-Json -Depth 6 -Compress)
    $__s.repo = $__cfg.repo
    & $__mut $__s
    $__pubChanged = $__new -or ((PublicRecord $__s | ConvertTo-Json -Depth 6 -Compress) -ne $__pubBefore)
    if ($__pubChanged) { $__s.seq = [int]$__s.seq + 1 }
    if ($__pubChanged -or (($__s | ConvertTo-Json -Depth 6 -Compress) -ne $__allBefore)) { WriteJsonFile $__p.state $__s }
    try { [IO.File]::WriteAllText((CurrentPointer), $__sid) } catch {}
    if ($__pubChanged) { return $__s }
    return $null
  } finally { DropLock $__lock $__p.statelock }
}

function SetStatus($s, [string]$status) {
  if ($s.status -ne $status) {
    $s.status = $status
    $s.updated_at = NowUtc
    $s.last_heartbeat = $s.updated_at
    if ($status -eq 'completed') { $s.completed_at = $s.updated_at }
  }
}

function Spawn([string[]]$argv) {
  # Start a detached, hidden copy of this script. No inherited stdio, so the hook returns at once.
  $exe = (Get-Process -Id $PID).Path
  $all = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath) + $argv
  $quoted = ($all | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
  if ($IsWin) {
    $pr = Start-Process -FilePath $exe -ArgumentList $quoted -WindowStyle Hidden -PassThru
  } else {
    $d = StateDir
    $pr = Start-Process -FilePath $exe -ArgumentList $quoted -PassThru -RedirectStandardInput '/dev/null' `
      -RedirectStandardOutput (Join-Path $d 'spawn.out') -RedirectStandardError (Join-Path $d 'spawn.err')
  }
  return $pr.Id
}

function AfterChange([string]$sid, $s) {
  if (-not $s) { return }
  # Keep exactly one heartbeat worker per session while it is active.
  if (($ACTIVE -contains $s.status) -and -not (($s.hb_token) -and (ProcAlive $s.hb_pid))) {
    $tok = [Guid]::NewGuid().ToString('N').Substring(0, 12)
    $null = UpdateState $sid { param($x) $x.hb_token = $tok; $x.hb_pid = $null }
    $hp = Spawn @('heartbeat', $sid, $tok)
    $null = UpdateState $sid { param($x) if ($x.hb_token -eq $tok) { $x.hb_pid = $hp } }
  }
  $null = Spawn @('flush', $sid)
}

# ---------------------------------------------------------------- GitHub publishing

function Gh([string]$method, [string]$path, $body) {
  $tok = $env:FROGBOX_TRACKER_TOKEN
  if (-not $tok) { throw 'FROGBOX_TRACKER_TOKEN not set; reporting disabled' }
  try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
  $h = @{ Authorization = "Bearer $tok"; Accept = 'application/vnd.github+json'; 'X-GitHub-Api-Version' = '2022-11-28'; 'User-Agent' = "frogbox-gdt/$GDT_VERSION" }
  $args2 = @{ Method = $method; Uri = "https://api.github.com$path"; Headers = $h; TimeoutSec = 15 }
  if ($null -ne $body) {
    $args2.Body = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Depth 6 -Compress))
    $args2.ContentType = 'application/json; charset=utf-8'
  }
  try { return Invoke-RestMethod @args2 }
  catch {
    $code = $null
    try { $code = [int]$_.Exception.Response.StatusCode } catch {}
    throw "GitHub $method $path failed (HTTP $code): $($_.Exception.Message)"
  }
}

function PublicRecord($s) {
  # The ONLY fields ever published. Keep in sync with schema/status.v1.schema.json.
  $lb = $null
  if ($s.last_build) { $lb = [ordered]@{ result = $s.last_build.result; finished_at = $s.last_build.finished_at } }
  return [ordered]@{
    schema         = $GDT_SCHEMA
    gdt_version    = $GDT_VERSION
    project        = $s.project
    project_id     = $s.project_id
    machine        = $s.machine
    session_id     = $s.session_id
    status         = $s.status
    started_at     = $s.started_at
    last_heartbeat = $s.last_heartbeat
    updated_at     = $s.updated_at
    completed_at   = $s.completed_at
    last_build     = $lb
    seq            = [int]$s.seq
  }
}

function IssuePayload($s) {
  $rec = PublicRecord $s
  $json = $rec | ConvertTo-Json -Depth 6
  $short = $s.session_id; if ($short.Length -gt 8) { $short = $short.Substring(0, 8) }
  $closed = @('offline', 'interrupted') -contains $s.status
  $body = "<!-- frogbox-gdt:v1 -->`n**$($s.status)** - $($s.project) on $($s.machine)`n`n``````json`n$json`n```````n`n<sub>Machine-generated by FrogBox GameDevTracker $GDT_VERSION. Do not edit.</sub>`n"
  $p = [ordered]@{
    title  = "[GDT] $($s.project) | $($s.machine) | $short"
    body   = $body
    labels = @('gdt-session', "gdt-status:$($s.status)", "gdt-project:$($s.project_id)")
    state  = $(if ($closed) { 'closed' } else { 'open' })
  }
  if ($closed) { $p.state_reason = 'completed' }
  return $p
}

function FindExistingIssue($repo, $sid) {
  # Recovery when local publish state is lost: look for this session's owner-created issue.
  $owner = $repo.Split('/')[0]
  $list = Gh 'GET' "/repos/$repo/issues?labels=gdt-session&state=all&creator=$owner&per_page=50&sort=updated&direction=desc" $null
  $rx = '"session_id"\s*:\s*"' + [Regex]::Escape($sid) + '"'
  foreach ($i in @($list)) { if ($i.body -and ($i.body -match $rx)) { return [int]$i.number } }
  return $null
}

function Flush([string]$sid) {
  $p = SessionPaths $sid
  $lock = TakeLock $p.publock 20000
  if (-not $lock) { return }   # another flusher holds the lock and re-checks seq before releasing
  try {
    for ($i = 0; $i -lt 10; $i++) {
      $s = ReadJsonFile $p.state
      if (-not $s) { return }
      $pub = ReadJsonFile $p.pub
      if (-not $pub) { $pub = [ordered]@{ issue = $null; seq = 0; repo = $s.repo } }
      if ([int]$s.seq -le [int]$pub.seq -and $pub.repo -eq $s.repo) { return }
      if ($pub.repo -ne $s.repo) { $pub.issue = $null; $pub.repo = $s.repo }
      $payload = IssuePayload $s
      if (-not $pub.issue) { $pub.issue = FindExistingIssue $s.repo $sid }
      if (-not $pub.issue) {
        $created = Gh 'POST' "/repos/$($s.repo)/issues" ([ordered]@{ title = $payload.title; body = $payload.body; labels = $payload.labels })
        $pub.issue = [int]$created.number
        Log "created issue #$($pub.issue) for session $sid"
        if ($payload.state -eq 'closed') { $null = Gh 'PATCH' "/repos/$($s.repo)/issues/$($pub.issue)" $payload }
      } else {
        $null = Gh 'PATCH' "/repos/$($s.repo)/issues/$($pub.issue)" $payload
      }
      $pub.seq = [int]$s.seq
      WriteJsonFile $p.pub $pub
    }
  } catch { Log "flush $sid : $($_.Exception.Message)" }
  finally { DropLock $lock $p.publock }
}

# ---------------------------------------------------------------- heartbeat worker

function HeartbeatWorker([string]$sid, [string]$tok) {
  $p = SessionPaths $sid
  $born = [DateTime]::UtcNow
  while ($true) {
    Start-Sleep -Seconds $HEARTBEAT_SECONDS
    $s = ReadJsonFile $p.state
    if (-not $s -or $s.hb_token -ne $tok) { Log "heartbeat $sid : superseded, exit"; return }
    if ($ACTIVE -notcontains $s.status) { Log "heartbeat $sid : status $($s.status), exit"; return }
    if (([DateTime]::UtcNow - $born).TotalHours -gt $WORKER_MAX_HOURS) { Log "heartbeat $sid : max lifetime, exit"; return }
    $buildRunning = ($s.status -eq 'building') -and (ProcAlive $s.build_pid)
    if (-not $buildRunning -and (([DateTime]::UtcNow - (ParseUtc $s.last_activity)).TotalMinutes -gt $IDLE_STOP_MINUTES)) {
      Log "heartbeat $sid : no activity, exit"; return
    }
    # Re-check token and status inside the lock so a stale worker can never overwrite a newer state.
    $n = UpdateState $sid { param($x) if ($x.hb_token -eq $tok -and ($ACTIVE -contains $x.status)) { $x.last_heartbeat = NowUtc } }
    if ($n) { Flush $sid }
  }
}

# ---------------------------------------------------------------- hook handling

function Hook([string]$evt) {
  $raw = ''
  try { $raw = [Console]::In.ReadToEnd() } catch {}
  $in = $null
  try { if ($raw) { $in = ToHash ($raw | ConvertFrom-Json) } } catch {}
  if (-not $in) { $in = @{} }
  $sid = [string]$in['session_id']
  if (-not (ValidSid $sid)) { Log "hook $evt : missing/invalid session_id"; return }
  $now = NowUtc
  $s = $null

  switch ($evt) {
    'SessionStart' {
      $src = [string]$in['source']
      if ($env:CLAUDE_ENV_FILE) { try { [IO.File]::AppendAllText($env:CLAUDE_ENV_FILE, "export GDT_SESSION_ID=$sid`n") } catch {} }
      $s = UpdateState $sid { param($x)
        $x.last_activity = $now
        if ($src -ne 'compact' -or -not $x.status -or @('offline', 'interrupted') -contains $x.status) { SetStatus $x 'idle' }
      }
      RetryUnpublished $sid
    }
    'UserPromptSubmit' { $s = UpdateState $sid { param($x) $x.last_activity = $now; SetStatus $x 'working' } }
    'PreToolUse' { $s = UpdateState $sid { param($x) $x.last_activity = $now; SetStatus $x 'waiting_for_input' } }  # matcher: AskUserQuestion
    'PostToolUse' {
      # Async hook. Local activity is always recorded; network only on a status change or a due heartbeat.
      $s = UpdateState $sid { param($x)
        $x.last_activity = $now
        if (@('waiting_for_input', 'idle', 'interrupted') -contains $x.status) { SetStatus $x 'working' }
        elseif (($ACTIVE -contains $x.status) -and ([DateTime]::UtcNow - (ParseUtc $x.last_heartbeat)).TotalSeconds -gt $HEARTBEAT_SECONDS) { $x.last_heartbeat = $now }
      }
    }
    'Notification' {
      $t = [string]$in['notification_type']
      if (@('permission_prompt', 'elicitation_dialog', 'elicitation_url_dialog', 'agent_needs_input') -contains $t) {
        $s = UpdateState $sid { param($x) SetStatus $x 'waiting_for_input' }
      }
    }
    'Stop' {
      # Claude finished a response. This is NOT commission completion and NOT a build result.
      $s = UpdateState $sid { param($x) $x.last_activity = $now; if (@('working', 'waiting_for_input', 'building') -contains $x.status) { SetStatus $x 'idle' } }
    }
    'Interrupt' { $s = UpdateState $sid { param($x) if (@('working', 'waiting_for_input', 'building') -contains $x.status) { SetStatus $x 'interrupted' } } }
    'SessionEnd' {
      $s = UpdateState $sid { param($x)
        if (@('working', 'waiting_for_input', 'building') -contains $x.status) { SetStatus $x 'interrupted' } else { SetStatus $x 'offline' }
      }
    }
    default { return }
  }
  AfterChange $sid $s
}

function RetryUnpublished([string]$current) {
  # Re-send final states that never reached GitHub (e.g. network gone at SessionEnd). Last 7 days only.
  try {
    $d = Join-Path (StateDir) 'sessions'
    Get-ChildItem -Path $d -Filter '*.json' | Where-Object { $_.Name -notlike '*.pub.json' -and $_.LastWriteTimeUtc -gt [DateTime]::UtcNow.AddDays(-7) } | ForEach-Object {
      $osid = $_.BaseName
      if ($osid -ne $current -and (ValidSid $osid)) {
        $st = ReadJsonFile $_.FullName; $pb = ReadJsonFile (Join-Path $d "$osid.pub.json")
        $pseq = 0; if ($pb) { $pseq = [int]$pb.seq }
        if ($st -and [int]$st.seq -gt $pseq) { $null = Spawn @('flush', $osid) }
      }
    }
  } catch { Log "retry: $($_.Exception.Message)" }
}

function ResolveSid {
  $sid = $env:GDT_SESSION_ID
  if (-not (ValidSid $sid)) { try { $sid = ([IO.File]::ReadAllText((CurrentPointer))).Trim() } catch { $sid = $null } }
  if (ValidSid $sid) { return $sid }
  return $null
}

# ---------------------------------------------------------------- main

switch ($Command) {
  'hook' { try { Hook ($Rest | Select-Object -First 1) } catch { Log "hook error: $($_.Exception.Message)" }; exit 0 }
  'flush' { try { Flush ($Rest | Select-Object -First 1) } catch { Log "flush error: $($_.Exception.Message)" }; exit 0 }
  'heartbeat' { try { HeartbeatWorker $Rest[0] $Rest[1] } catch { Log "heartbeat error: $($_.Exception.Message)" }; exit 0 }
  'set' {
    try {
      $st = [string]($Rest | Select-Object -First 1)
      if ($ALL_STATUSES -notcontains $st -or @('build_succeeded', 'build_failed', 'building') -contains $st) {
        Write-Host "gdt: unsupported status '$st' (build results come only from 'gdt build')"; exit 0
      }
      $sid = ResolveSid
      if (-not $sid) { Write-Host 'gdt: no active session found'; exit 0 }
      $s = UpdateState $sid { param($x) $x.last_activity = NowUtc; SetStatus $x $st }
      AfterChange $sid $s
      Write-Host "gdt: status=$st"
    } catch { Log "set error: $($_.Exception.Message)" }
    exit 0
  }
  'build' {
    $argv = @($Rest | Where-Object { $_ -ne $null })
    if ($argv.Count -gt 0 -and $argv[0] -eq '--') { $argv = @($argv | Select-Object -Skip 1) }
    if ($argv.Count -eq 0) { Write-Host 'gdt: build requires a command'; exit 2 }
    $sid = $null
    try {
      $sid = ResolveSid
      if ($sid) { $s = UpdateState $sid { param($x) $x.last_activity = NowUtc; $x.build_pid = $PID; SetStatus $x 'building' }; AfterChange $sid $s }
    } catch { Log "build start: $($_.Exception.Message)" }
    $exe = $argv[0]; $bargs = @($argv | Select-Object -Skip 1)
    $code = 1
    try { & $exe @bargs; $code = $LASTEXITCODE; if ($null -eq $code) { $code = $(if ($?) { 0 } else { 1 }) } }
    catch { Write-Host "gdt: build command failed to start: $($_.Exception.Message)"; $code = 1 }
    try {
      if ($sid) {
        $res = $(if ($code -eq 0) { 'success' } else { 'failed' })
        $s = UpdateState $sid { param($x)
          $t = NowUtc
          $x.build_pid = $null; $x.last_activity = $t
          $x.last_build = [ordered]@{ result = $res; finished_at = $t }
          SetStatus $x $(if ($code -eq 0) { 'build_succeeded' } else { 'build_failed' })
        }
        AfterChange $sid $s
      }
    } catch { Log "build end: $($_.Exception.Message)" }
    exit $code
  }
  'show' {
    $sid = ResolveSid
    if (-not $sid) { Write-Host 'gdt: no active session found'; exit 0 }
    $s = ReadJsonFile (SessionPaths $sid).state
    $pub = ReadJsonFile (SessionPaths $sid).pub
    if ($s) { PublicRecord $s | ConvertTo-Json -Depth 6 }
    if ($pub) { Write-Host "published issue: #$($pub.issue) (seq $($pub.seq)) in $($s.repo)" }
    Write-Host "token configured: $([bool]$env:FROGBOX_TRACKER_TOKEN)"
    exit 0
  }
  'version' { Write-Host $GDT_VERSION; exit 0 }
  default { Write-Host "FrogBox GDT $GDT_VERSION. Commands: hook <Event> | set <status> | build <cmd> [args] | show | version"; exit 0 }
}
