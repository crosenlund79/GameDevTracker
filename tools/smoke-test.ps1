<#
  Real end-to-end smoke test against GitHub using the explicitly named project "Tracker Test".

  Drives gdt.ps1 exactly as Claude Code hooks would (hook JSON on stdin), then verifies each
  status through the PUBLIC, unauthenticated GitHub API. Ends with SessionEnd, which closes the
  test issue. Requires FROGBOX_TRACKER_TOKEN (never printed). Uses an isolated temp state dir.

    powershell -NoProfile -ExecutionPolicy Bypass -File tools/smoke-test.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$exe = (Get-Process -Id $PID).Path
$IsWin = ($env:OS -eq 'Windows_NT')

if (-not $env:FROGBOX_TRACKER_TOKEN) { Write-Host 'FROGBOX_TRACKER_TOKEN is not set.'; exit 1 }
if (-not $env:FROGBOX_MACHINE) { $env:FROGBOX_MACHINE = 'SmokeTest' }

# Isolated install + state
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("gdt-smoke-" + [Guid]::NewGuid().ToString('N').Substring(0, 8))
$inst = Join-Path $tmp 'gdt'
New-Item -ItemType Directory -Path $inst -Force | Out-Null
Copy-Item (Join-Path $root 'gdt/gdt.ps1') $inst
'{ "project_name": "Tracker Test", "tracker_repo": "crosenlund79/GameDevTracker" }' | Set-Content (Join-Path $inst 'config.json')
if ($IsWin) { $env:LOCALAPPDATA = Join-Path $tmp 'state' } else { $env:XDG_STATE_HOME = Join-Path $tmp 'state' }
$stateDir = $(if ($IsWin) { Join-Path $env:LOCALAPPDATA 'FrogBox\gdt' } else { Join-Path $env:XDG_STATE_HOME 'frogbox-gdt' })
$env:GDT_HEARTBEAT_SECONDS = '6'
$gdt = Join-Path $inst 'gdt.ps1'
$sid = 'smoke-' + [DateTime]::UtcNow.ToString('yyyyMMddHHmmss')
$env:GDT_SESSION_ID = $sid
$repo = 'crosenlund79/GameDevTracker'
$fail = 0

function Hook($evt, $extra) {
  $o = @{ session_id = $sid; hook_event_name = $evt; cwd = 'x' }
  if ($extra) { foreach ($k in $extra.Keys) { $o[$k] = $extra[$k] } }
  ($o | ConvertTo-Json -Compress) | & $exe -NoProfile -ExecutionPolicy Bypass -File $gdt hook $evt
}
function WaitPublished {
  $sp = Join-Path $stateDir "sessions/$sid.json"; $pp = Join-Path $stateDir "sessions/$sid.pub.json"
  for ($i = 0; $i -lt 60; $i++) {
    try {
      $s = Get-Content $sp -Raw | ConvertFrom-Json; $p = Get-Content $pp -Raw | ConvertFrom-Json
      if ([int]$p.seq -ge [int]$s.seq) { return [int]$p.issue }
    } catch {}
    Start-Sleep -Milliseconds 500
  }
  throw 'timed out waiting for publish (see gdt.log in temp state dir)'
}
function PublicGet($n) {
  # Unauthenticated read: proves the record is publicly retrievable.
  $i = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/issues/$n" -Headers @{ 'User-Agent' = 'gdt-smoke'; Accept = 'application/vnd.github+json' }
  $m = [regex]::Match($i.body, '```json\s*([\s\S]*?)```')
  return @{ issue = $i; rec = ($m.Groups[1].Value | ConvertFrom-Json) }
}
function Check($label, $cond) {
  if ($cond) { Write-Host "  PASS $label" } else { Write-Host "  FAIL $label"; $script:fail++ }
}

Write-Host "Smoke test session $sid in $repo"
try {
  Hook 'SessionStart' @{ source = 'startup' }; $n = WaitPublished
  $r = PublicGet $n
  Write-Host "Issue #$n  $($r.issue.html_url)"
  Check 'idle published' ($r.rec.status -eq 'idle')
  Check 'owner-authored' ($r.issue.user.login -eq 'crosenlund79')
  Check 'schema id' ($r.rec.schema -eq 'frogbox.gdt.status/1')
  Check 'project name' ($r.rec.project -eq 'Tracker Test')
  Check 'labels' (@($r.issue.labels.name) -contains 'gdt-status:idle')

  Hook 'UserPromptSubmit' @{ prompt = 'secret prompt text must never be published' }; $null = WaitPublished
  $r = PublicGet $n; $hb1 = $r.rec.last_heartbeat
  Check 'working' ($r.rec.status -eq 'working')
  Check 'prompt not published' (-not $r.issue.body.Contains('secret prompt'))

  Write-Host '  waiting for heartbeat worker...'
  Start-Sleep -Seconds 9; $null = WaitPublished
  $r = PublicGet $n
  Check "heartbeat advanced ($hb1 -> $($r.rec.last_heartbeat))" ($r.rec.last_heartbeat -ne $hb1 -and $r.rec.status -eq 'working')

  Hook 'Notification' @{ notification_type = 'permission_prompt'; message = 'x' }; $null = WaitPublished
  Check 'waiting_for_input' ((PublicGet $n).rec.status -eq 'waiting_for_input')
  Hook 'Interrupt' @{ reason = 'stop' }; $null = WaitPublished
  Check 'interrupted' ((PublicGet $n).rec.status -eq 'interrupted')
  Hook 'PostToolUse' @{ tool_name = 'Bash' }; $null = WaitPublished
  Check 'back to working' ((PublicGet $n).rec.status -eq 'working')

  & $exe -NoProfile -ExecutionPolicy Bypass -File $gdt build $exe -NoProfile -Command 'exit 0' | Out-Null
  Check 'build exit code 0 passed through' ($LASTEXITCODE -eq 0)
  $null = WaitPublished; $r = PublicGet $n
  Check 'build_succeeded' ($r.rec.status -eq 'build_succeeded' -and $r.rec.last_build.result -eq 'success')

  & $exe -NoProfile -ExecutionPolicy Bypass -File $gdt build $exe -NoProfile -Command 'exit 3' | Out-Null
  Check 'build exit code 3 passed through' ($LASTEXITCODE -eq 3)
  $null = WaitPublished; $r = PublicGet $n
  Check 'build_failed' ($r.rec.status -eq 'build_failed' -and $r.rec.last_build.result -eq 'failed')

  Hook 'UserPromptSubmit' @{ prompt = 'x' }; $null = WaitPublished
  Hook 'Stop' @{ stop_hook_active = $false }; $null = WaitPublished
  Check 'Stop -> idle (not completed)' ((PublicGet $n).rec.status -eq 'idle')

  & $exe -NoProfile -ExecutionPolicy Bypass -File $gdt set completed | Out-Null
  $null = WaitPublished; $r = PublicGet $n
  Check 'completed' ($r.rec.status -eq 'completed' -and $r.rec.completed_at)
  Hook 'Stop' @{}; Start-Sleep -Seconds 1; $null = WaitPublished
  Check 'completed survives Stop' ((PublicGet $n).rec.status -eq 'completed')

  Hook 'SessionEnd' @{ reason = 'prompt_input_exit' }; $null = WaitPublished
  $r = PublicGet $n
  Check 'offline' ($r.rec.status -eq 'offline')
  Check 'issue closed' ($r.issue.state -eq 'closed')
} catch { Write-Host "ERROR: $($_.Exception.Message)"; $fail++ }

$log = Join-Path $stateDir 'gdt.log'
if (Test-Path $log) { Write-Host '--- gdt.log ---'; Get-Content $log | Select-Object -Last 15 }
Write-Host $(if ($fail -eq 0) { 'SMOKE TEST PASSED' } else { "SMOKE TEST FAILED ($fail)" })
exit $fail
