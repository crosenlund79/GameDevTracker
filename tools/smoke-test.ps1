<#
  LIVE end-to-end smoke test of gdt.ps1 (protocol v2) against the real tracker, test project "Tracker Test".
  Drives gdt.ps1 exactly as the hooks would (hook JSON on stdin) and checks each step through the public API.
  Creates one session issue (closed at the end) and, the first time, the test project record (label gdt-test).
  Requires FROGBOX_TRACKER_TOKEN (never printed). Uses an isolated temporary state folder.

    powershell -NoProfile -ExecutionPolicy Bypass -File tools/smoke-test.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$exe = (Get-Process -Id $PID).Path
$IsWin = ($env:OS -eq 'Windows_NT')
if (-not $env:FROGBOX_TRACKER_TOKEN -and $env:CLAUDE_CODE_REMOTE -ne 'true') { Write-Host 'FROGBOX_TRACKER_TOKEN is not set.'; exit 1 }
if (-not $env:FROGBOX_MACHINE) { $env:FROGBOX_MACHINE = 'SmokeTest' }
foreach ($v in @('GDT_API_URL', 'GDT_PUBLISH', 'GDT_DISABLE', 'CLAUDE_ENV_FILE')) { Remove-Item "env:$v" -ErrorAction SilentlyContinue }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('gdt-smoke-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
$inst = Join-Path $tmp 'gdt'
New-Item -ItemType Directory -Path $inst -Force | Out-Null
Copy-Item (Join-Path $root 'gdt/gdt.ps1') $inst
'{ "enabled": true, "project_id": "p-tracker-test", "public_name": "Tracker Test", "tracker_repo": "crosenlund79/GameDevTracker", "test": true }' | Set-Content (Join-Path $inst 'config.json')
$commit = ''; try { $commit = (& git -C $root rev-parse HEAD) } catch {}
('{ "gdt_version": "smoke", "source_commit": "' + $commit + '" }') | Set-Content (Join-Path $inst 'install.json')
if ($IsWin) { $env:LOCALAPPDATA = Join-Path $tmp 'state'; $sd = Join-Path $env:LOCALAPPDATA 'FrogBox\gdt\v2' }
else { $env:XDG_STATE_HOME = Join-Path $tmp 'state'; $sd = Join-Path $env:XDG_STATE_HOME 'frogbox-gdt/v2' }
$env:GDT_HEARTBEAT_SECONDS = '6'
$gdt = Join-Path $inst 'gdt.ps1'
$sid = 'smoke-ps-' + [DateTime]::UtcNow.ToString('yyyyMMddHHmmss')
$env:GDT_SESSION_ID = $sid
$repo = 'crosenlund79/GameDevTracker'
$fail = 0

function Hook($evt, $extra) {
  $o = @{ session_id = $sid; hook_event_name = $evt }
  if ($extra) { foreach ($k in $extra.Keys) { $o[$k] = $extra[$k] } }
  ($o | ConvertTo-Json -Compress) | & $exe -NoProfile -ExecutionPolicy Bypass -File $gdt hook $evt
}
function G { & $exe -NoProfile -ExecutionPolicy Bypass -File $gdt @args | Out-Null; return $LASTEXITCODE }
function Settle {
  for ($i = 0; $i -lt 120; $i++) {
    try {
      $s = Get-Content (Join-Path $sd "sessions/$sid.json") -Raw | ConvertFrom-Json
      $p = Get-Content (Join-Path $sd "sessions/$sid.pub.json") -Raw | ConvertFrom-Json
      $pending = @(Get-ChildItem (Join-Path $sd 'outbox') -Filter '*.json').Count
      if ([int]$p.seq -ge [int]$s.seq -and $pending -eq 0 -and -not (Test-Path (Join-Path $sd 'publish.lock'))) {
        $script:n = [int]$p.issue
        $script:pn = [int]((Get-Content (Join-Path $sd 'projects/p-tracker-test.json') -Raw | ConvertFrom-Json).issue)
        return
      }
    } catch {}
    Start-Sleep -Milliseconds 500
  }
  throw 'timed out waiting for publish (see gdt.log in the temporary state folder)'
}
function Api($path) { return Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/$path" -Headers @{ 'User-Agent' = 'gdt-smoke'; Accept = 'application/vnd.github+json' } }
function Block($body) { $m = [regex]::Match([string]$body, '```json\s*\n([\s\S]*?)\n```'); return ($m.Groups[1].Value | ConvertFrom-Json) }
function Rec { $i = Api "issues/$n"; return @{ issue = $i; rec = (Block $i.body) } }
function Check($label, $cond) { if ($cond) { Write-Host "  PASS $label" } else { Write-Host "  FAIL $label"; $script:fail++ } }

Write-Host "Smoke test session $sid in $repo"
try {
  Hook 'SessionStart' @{ source = 'startup' }; Settle; $r = Rec
  Write-Host "Session issue #$n, project record #$pn  $($r.issue.html_url)"
  Check 'idle' ($r.rec.activity -eq 'idle')
  Check 'schema v2' ($r.rec.schema -eq 'frogbox.gdt.session/2')
  Check 'owner-authored' ($r.issue.user.login -eq 'crosenlund79')
  Check 'test label' (@($r.issue.labels.name) -contains 'gdt-test')
  Hook 'UserPromptSubmit' @{ prompt = 'secret prompt text must never be published' }; Settle; $r = Rec; $hb1 = $r.rec.last_heartbeat
  Check 'working' ($r.rec.activity -eq 'working')
  Check 'prompt not published' (-not $r.issue.body.Contains('secret prompt'))
  Start-Sleep -Seconds 9; Settle; $r = Rec
  Check 'heartbeat advanced' ($r.rec.last_heartbeat -ne $hb1)
  Hook 'Notification' @{ notification_type = 'permission_prompt' }; Settle
  Check 'waiting_for_input' ((Rec).rec.activity -eq 'waiting_for_input')
  Hook 'Interrupt' @{ reason = 'stop' }; Settle; $r = Rec
  Check 'interrupted, issue stays open' ($r.rec.activity -eq 'interrupted' -and $r.issue.state -eq 'open')
  Check 'exit 0 passed through' ((G build -- $exe -NoProfile -Command 'exit 0') -eq 0); Settle
  Check 'build succeeded' ((Rec).rec.last_result.result -eq 'succeeded')
  Check 'exit 3 passed through' ((G build -- $exe -NoProfile -Command 'exit 3') -eq 3); Settle
  Check 'exit 3 is not_run' ((Rec).rec.last_result.result -eq 'not_run')
  $null = G build --dry-run -- $exe -NoProfile -Command 'exit 0'; Settle
  Check 'dry run is dry_run' ((Rec).rec.last_result.result -eq 'dry_run')
  $pr = Block (Api "issues/$pn").body
  Check 'project latest build = succeeded from this session' ($pr.latest_results.build.result -eq 'succeeded' -and $pr.latest_results.build.session_id -eq $sid)
  Hook 'UserPromptSubmit' @{ prompt = 'x' }; Hook 'Stop' @{}; Settle
  Check 'Stop -> idle' ((Rec).rec.activity -eq 'idle')
  $null = G commission completed; Settle
  Check 'commission completed' ($null -ne (Rec).rec.completed_at)
  Hook 'SessionEnd' @{ reason = 'prompt_input_exit' }; Settle; $r = Rec
  Check 'ended and closed' ($r.rec.activity -eq 'ended' -and $r.issue.state -eq 'closed')
  $since = [DateTime]::UtcNow.AddMinutes(-15).ToString('yyyy-MM-ddTHH:mm:ssZ')
  $ev = @(Api "issues/$pn/comments?per_page=100&since=$since" | ForEach-Object { Block $_.body } | Where-Object { $_.session_id -eq $sid })
  Check "events ($(($ev | ForEach-Object { $_.type }) -join ','))" ((($ev | ForEach-Object { $_.type }) -join ',') -eq 'session_started,result,result,result,commission_completed,session_ended')
  Check 'event ids unique' (@($ev.event_id | Sort-Object -Unique).Count -eq $ev.Count)
} catch { Write-Host "ERROR: $($_.Exception.Message)"; $fail++ }

$log = Join-Path $sd 'gdt.log'
if (Test-Path $log) { Write-Host '--- gdt.log ---'; Get-Content $log | Select-Object -Last 10 }
Write-Host $(if ($fail -eq 0) { 'SMOKE TEST PASSED' } else { "SMOKE TEST FAILED ($fail)" })
exit $fail
