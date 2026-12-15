<#
  Install (or update) GameDevTracker reporting into a game repository.

    powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -ProjectName "My Game"

  Copies gdt.ps1 / gdt.sh into <Target>/.claude/gdt/, writes config.json (kept if present unless
  -ProjectName is given), and adds the hooks to <Target>/.claude/settings.json. If that file already has
  a "hooks" section, nothing is overwritten: merge templates/claude-settings.json by hand.
  Does not commit anything.
#>
param(
  [Parameter(Mandatory = $true)][string]$Target,
  [string]$ProjectName
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$claudeDir = Join-Path $Target '.claude'
$gdtDir = Join-Path $claudeDir 'gdt'
New-Item -ItemType Directory -Path $gdtDir -Force | Out-Null

Copy-Item (Join-Path $root 'gdt/gdt.ps1') $gdtDir -Force
Copy-Item (Join-Path $root 'gdt/gdt.sh') $gdtDir -Force
Copy-Item (Join-Path $root 'VERSION') (Join-Path $gdtDir 'VERSION') -Force

$cfgPath = Join-Path $gdtDir 'config.json'
if ($ProjectName -or -not (Test-Path $cfgPath)) {
  if (-not $ProjectName) { $ProjectName = Split-Path -Leaf (Resolve-Path $Target) }
  $cfg = [ordered]@{ project_name = $ProjectName; tracker_repo = 'crosenlund79/GameDevTracker' }
  [IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json) + "`n", (New-Object Text.UTF8Encoding $false))
}

$settingsPath = Join-Path $claudeDir 'settings.json'
$template = [IO.File]::ReadAllText((Join-Path $root 'templates/claude-settings.json'))
if (-not (Test-Path $settingsPath)) {
  [IO.File]::WriteAllText($settingsPath, $template, (New-Object Text.UTF8Encoding $false))
  Write-Host "Created $settingsPath"
} else {
  $existing = [IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json
  if ($existing.PSObject.Properties.Name -contains 'hooks') {
    Write-Host "NOTE: $settingsPath already has hooks. Merge templates/claude-settings.json manually (check for an older GDT block)."
  } else {
    $existing | Add-Member -NotePropertyName hooks -NotePropertyValue ($template | ConvertFrom-Json).hooks
    [IO.File]::WriteAllText($settingsPath, ($existing | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding $false))
    Write-Host "Added hooks to $settingsPath"
  }
}
Write-Host "Installed GDT $((Get-Content (Join-Path $root 'VERSION')).Trim()) into $gdtDir"
Write-Host 'Next: add the CLAUDE.md snippet (templates/CLAUDE.gdt.md), commit .claude/gdt and .claude/settings.json.'
