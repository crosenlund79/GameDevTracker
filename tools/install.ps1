<#
.SYNOPSIS
  The one canonical GameDevTracker installer: install, upgrade, reconfigure or uninstall GDT reporting
  in a repository. Idempotent: re-running with the same release changes nothing.
.DESCRIPTION
  Managed files   .claude/gdt/gdt.sh, gdt.ps1, install.json (version, source tag and commit, hashes).
                  A locally modified managed file is backed up to .claude/gdt/backup/<stamp>/ first.
  Project config  .claude/gdt/config.json: created once (needs -PublicName; never defaulted from the
                  folder or repo name), then changed only by the options you pass. project_id is
                  generated once and kept, so renaming the public alias never splits history.
  Merged          .claude/settings.json hooks: only GDT handlers (command path .claude/gdt/gdt.*) are
                  replaced; every other hook and setting is kept. CLAUDE.md and .gitattributes get a
                  marked FrogBox GDT block; a block edited by hand is a CONFLICT (kept) unless -Force.
  Pinning         Installs from the checkout it runs from, which must be exactly at release tag
                  gdt-v<VERSION> (use -Ref to fetch one) unless -AllowUntagged is given.
  Never commits, never contacts the tracker, never needs a token.
  Exit codes: 0 = ok, 1 = error, 2 = completed with conflicts.
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -PublicName "My Game" -DryRun
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -PublicName "My Game"
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Ref gdt-v0.2.0
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Disable
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Uninstall
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$Target,
  [string]$PublicName,
  [string]$ProjectId,
  [ValidateSet('', 'active', 'paused', 'released', 'archived')][string]$Lifecycle = '',
  [switch]$Disable,
  [switch]$Enable,
  [switch]$TestProject,
  [string]$Ref,
  [string]$Source = 'https://github.com/crosenlund79/GameDevTracker',
  [switch]$AllowUntagged,
  [switch]$DryRun,
  [switch]$Uninstall,
  [switch]$Force
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 6) { Remove-TypeData -TypeName System.Array -ErrorAction SilentlyContinue }
$Utf8 = New-Object Text.UTF8Encoding $false

# ---------------------------------------------------------------- -Ref: run the installer of that release
if ($Ref) {
  if ($Ref -notmatch '^gdt-v\d+\.\d+\.\d+$') { Write-Host "ERROR: -Ref must be a release tag such as gdt-v0.2.0"; exit 1 }
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ('gdt-src-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  & git clone --quiet --depth 1 --branch $Ref $Source $tmp 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "ERROR: could not fetch $Ref from $Source"; exit 1 }
  $p = @{}; foreach ($k in $PSBoundParameters.Keys) { if ($k -ne 'Ref') { $p[$k] = $PSBoundParameters[$k] } }
  try { & (Join-Path $tmp 'tools/install.ps1') @p; $rc = $LASTEXITCODE } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  exit $rc
}

$Root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $Target -PathType Container)) { Write-Host "ERROR: target folder not found: $Target"; exit 1 }
$T = (Resolve-Path -LiteralPath $Target).ProviderPath
$GdtRel = '.claude/gdt'
$Results = New-Object Collections.ArrayList
$Conflicts = 0
$Stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
function Add([string]$action, [string]$path, [string]$detail) {
  [void]$Results.Add([pscustomobject]@{ Action = $action; Path = $path; Detail = $detail })
  if ($action -eq 'CONFLICT') { $script:Conflicts++ }
}
function TP([string]$rel) { return Join-Path $T ($rel -replace '/', [IO.Path]::DirectorySeparatorChar) }
function Hash([string]$text) {
  $sha = [Security.Cryptography.SHA256]::Create()
  try { $b = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text.Replace("`r`n", "`n"))) } finally { $sha.Dispose() }
  return ([BitConverter]::ToString($b) -replace '-', '').ToLowerInvariant()
}
function ReadText([string]$rel) { $p = TP $rel; if (Test-Path -LiteralPath $p) { return [IO.File]::ReadAllText($p) }; return $null }
function WriteText([string]$rel, [string]$text) {
  if ($DryRun) { return }
  $p = TP $rel; $d = Split-Path -Parent $p
  if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
  [IO.File]::WriteAllText($p, $text, $Utf8)
}
function RemoveFile([string]$rel) { if (-not $DryRun) { Remove-Item -LiteralPath (TP $rel) -Force } }

# ---------------------------------------------------------------- JSON helpers (same output on PS 5.1 and 7)
function ToTree($o) {
  if ($null -eq $o) { return $null }
  if ($o -is [DateTime]) { return $o.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
  if ($o -is [Management.Automation.PSCustomObject]) { $h = [ordered]@{}; foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = ToTree $p.Value }; return $h }
  if ($o -is [Collections.IList]) { $l = New-Object Collections.ArrayList; foreach ($i in $o) { [void]$l.Add((ToTree $i)) }; return ,$l }
  return $o
}
function ReadJson([string]$rel) { $t = ReadText $rel; if ($null -eq $t -or -not $t.Trim()) { return $null }; return ToTree ($t | ConvertFrom-Json) }
function FormatJson($tree) {
  # Re-indent compact JSON with two spaces; undo PS 5.1's needless \u escapes of & < > '.
  $c = ($tree | ConvertTo-Json -Depth 30 -Compress) -replace '\\u0026', '&' -replace '\\u003c', '<' -replace '\\u003e', '>' -replace '\\u0027', "'"
  $sb = New-Object Text.StringBuilder; $ind = 0; $inStr = $false; $esc = $false
  for ($i = 0; $i -lt $c.Length; $i++) {
    $ch = $c[$i]
    if ($inStr) { [void]$sb.Append($ch); if ($esc) { $esc = $false } elseif ($ch -eq '\') { $esc = $true } elseif ($ch -eq '"') { $inStr = $false }; continue }
    switch ($ch) {
      '"' { $inStr = $true; [void]$sb.Append($ch) }
      { $_ -eq '{' -or $_ -eq '[' } {
        $close = '}'; if ($ch -eq '[') { $close = ']' }
        if ($i + 1 -lt $c.Length -and $c[$i + 1] -eq $close) { [void]$sb.Append($ch).Append($close); $i++ }
        else { $ind++; [void]$sb.Append($ch).Append("`n").Append('  ' * $ind) }
      }
      { $_ -eq '}' -or $_ -eq ']' } { $ind--; [void]$sb.Append("`n").Append('  ' * $ind).Append($ch) }
      ',' { [void]$sb.Append(",`n").Append('  ' * $ind) }
      ':' { [void]$sb.Append(': ') }
      default { [void]$sb.Append($ch) }
    }
  }
  return $sb.ToString() + "`n"
}
function Canon($tree) { return ($tree | ConvertTo-Json -Depth 30 -Compress) }

# ---------------------------------------------------------------- source release
$Version = ([IO.File]::ReadAllText((Join-Path $Root 'VERSION'))).Trim()
$Commit = $null; $SrcRef = $null; $Dirty = $false
try {
  $Commit = (& git -C $Root rev-parse HEAD 2>$null); if ($LASTEXITCODE -ne 0) { $Commit = $null }
  $SrcRef = (& git -C $Root describe --tags --exact-match HEAD 2>$null); if ($LASTEXITCODE -ne 0) { $SrcRef = $null }
  $Dirty = [bool](& git -C $Root status --porcelain -- gdt templates VERSION 2>$null)
} catch {}
$Tagged = ($SrcRef -eq "gdt-v$Version") -and -not $Dirty
if (-not $Uninstall -and -not $Tagged -and -not $AllowUntagged) {
  Write-Host "ERROR: this checkout is not release gdt-v$Version (ref: $SrcRef, modified: $Dirty)."
  Write-Host '       Use -Ref gdt-vX.Y.Z to install a release, or -AllowUntagged for sandbox testing.'
  exit 1
}
if (-not $SrcRef) { $SrcRef = 'untagged' }

# ---------------------------------------------------------------- blocks (CLAUDE.md, .gitattributes)
$Install = ReadJson "$GdtRel/install.json"
$OldBlocks = @{}; if ($Install -and $Install.Contains('blocks') -and $Install.blocks) { foreach ($k in @($Install.blocks.Keys)) { $OldBlocks[$k] = $Install.blocks[$k] } }
$NewBlocks = [ordered]@{}
function SetBlock([string]$rel, [string]$body, [string]$open, [string]$close, [switch]$Remove) {
  $text = ReadText $rel
  $nl = "`n"; if ($text -and $text.Contains("`r`n")) { $nl = "`r`n" }
  $lines = @(); if ($null -ne $text) { $lines = @($text -split '\r?\n') }
  $b = -1; $e = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($b -lt 0 -and $lines[$i].Trim() -eq $open) { $b = $i; continue }
    if ($b -ge 0 -and $lines[$i].Trim() -eq $close) { $e = $i; break }
  }
  $want = ($body.TrimEnd() -split '\r?\n') -join "`n"
  if ($b -ge 0 -and $e -gt $b) {
    $cur = ''; if ($e - $b -gt 1) { $cur = ($lines[($b + 1)..($e - 1)] -join "`n") }
    $curHash = Hash $cur.TrimEnd()
    $edited = $OldBlocks.ContainsKey($rel) -and ($OldBlocks[$rel] -ne $curHash)
    if (-not $Remove -and $curHash -eq (Hash $want)) { $NewBlocks[$rel] = $curHash; Add 'unchanged' $rel 'GDT block'; return }
    if ($edited -and -not $Force) {
      if (-not $Remove) { $NewBlocks[$rel] = $OldBlocks[$rel] }
      Add 'CONFLICT' $rel 'GDT block was edited by hand; kept. Move edits outside the markers, then re-run with -Force'; return
    }
    $before = @(); if ($b -gt 0) { $before = $lines[0..($b - 1)] }
    $after = @(); if ($e -lt $lines.Count - 1) { $after = $lines[($e + 1)..($lines.Count - 1)] }
    if ($Remove) {
      while ($before.Count -gt 0 -and -not $before[-1].Trim()) { $before = @($before | Select-Object -SkipLast 1) }
      $rest = @($before + $after)
      if (-not (($rest -join '').Trim())) { RemoveFile $rel; Add 'removed' $rel 'file contained only the GDT block' }
      else { WriteText $rel (($rest -join $nl).TrimEnd() + $nl); Add 'removed' $rel 'GDT block removed; other content kept' }
      return
    }
    WriteText $rel ((@($before + @($open) + @($want -split "`n") + @($close) + $after)) -join $nl)
    $NewBlocks[$rel] = Hash $want; Add 'updated' $rel 'GDT block'; return
  }
  if ($Remove) { return }
  $blk = ((@($open) + @($want -split "`n") + @($close)) -join $nl) + $nl
  if ($null -eq $text -or -not $text.Trim()) { WriteText $rel $blk; Add 'added' $rel 'created with GDT block' }
  else { $sep = $nl; if (-not $text.EndsWith("`n")) { $sep = $nl + $nl }; WriteText $rel ($text + $sep + $blk); Add 'merged' $rel 'GDT block appended; existing content kept' }
  $NewBlocks[$rel] = Hash $want
}

# ---------------------------------------------------------------- hooks merge
function IsGdtHandler($h) { return ($h -is [Collections.IDictionary]) -and $h.Contains('command') -and ([string]$h['command'] -match '\.claude[\\/]+gdt[\\/]+gdt\.(sh|ps1)') }
function MergeHooks([switch]$Remove) {
  $rel = '.claude/settings.json'
  $raw = ReadText $rel
  $cur = $null
  if ($null -ne $raw -and $raw.Trim()) {
    try { $cur = ToTree ($raw | ConvertFrom-Json) } catch { Add 'CONFLICT' $rel 'not valid JSON; left untouched (merge templates/claude-settings.json by hand)'; return }
    if (-not ($cur -is [Collections.IDictionary])) { Add 'CONFLICT' $rel 'not a JSON object; left untouched'; return }
  }
  if ($null -eq $cur) { if ($Remove) { return }; $cur = [ordered]@{} }
  $before = Canon $cur
  if (-not $cur.Contains('hooks') -or -not ($cur['hooks'] -is [Collections.IDictionary])) { if ($Remove) { return }; $cur['hooks'] = [ordered]@{} }
  $hooks = $cur['hooks']
  foreach ($evt in @($hooks.Keys)) {   # drop every existing GDT handler (v1 or v2), keep everything else
    $groups = New-Object Collections.ArrayList
    foreach ($g in @($hooks[$evt])) {
      if (-not ($g -is [Collections.IDictionary]) -or -not $g.Contains('hooks')) { [void]$groups.Add($g); continue }
      $kept = New-Object Collections.ArrayList
      foreach ($h in @($g['hooks'])) { if (-not (IsGdtHandler $h)) { [void]$kept.Add($h) } }
      if ($kept.Count -gt 0) { $g['hooks'] = $kept; [void]$groups.Add($g) }
    }
    if ($groups.Count -gt 0) { $hooks[$evt] = $groups } else { $hooks.Remove($evt) }
  }
  if (-not $Remove) {
    $tpl = ToTree ([IO.File]::ReadAllText((Join-Path $Root 'templates/claude-settings.json')) | ConvertFrom-Json)
    foreach ($evt in @($tpl.hooks.Keys)) {
      if (-not $hooks.Contains($evt)) { $hooks[$evt] = New-Object Collections.ArrayList }
      foreach ($g in @($tpl.hooks[$evt])) { [void]$hooks[$evt].Add($g) }
    }
  }
  if ($hooks.Count -eq 0) { $cur.Remove('hooks') }
  if ((Canon $cur) -eq $before) { Add 'unchanged' $rel 'GDT hooks'; return }
  if ($Remove -and $cur.Count -eq 0) { RemoveFile $rel; Add 'removed' $rel 'contained only GDT hooks'; return }
  WriteText $rel (FormatJson $cur)
  if ($Remove) { Add 'removed' $rel 'GDT hooks removed; other settings kept' } else { Add 'merged' $rel 'GDT hooks set; other hooks and settings kept' }
}

$ClaudeOpen = '<!-- >>> FrogBox GDT (managed by the GameDevTracker installer; edits inside are replaced) -->'
$ClaudeClose = '<!-- <<< FrogBox GDT -->'
$AttrOpen = '# >>> FrogBox GDT'; $AttrClose = '# <<< FrogBox GDT'
$AttrBody = '.claude/gdt/*.sh text eol=lf'

# ---------------------------------------------------------------- uninstall
if ($Uninstall) {
  $cfg = ReadJson "$GdtRel/config.json"
  MergeHooks -Remove
  SetBlock 'CLAUDE.md' '' $ClaudeOpen $ClaudeClose -Remove
  SetBlock '.gitattributes' '' $AttrOpen $AttrClose -Remove
  if (Test-Path -LiteralPath (TP $GdtRel)) {
    if (-not $DryRun) { Remove-Item -LiteralPath (TP $GdtRel) -Recurse -Force }
    Add 'removed' "$GdtRel/" 'reporter, config and install record'
  }
  $Results | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
  if ($cfg -and $cfg.Contains('project_id')) { Write-Host "project_id was '$($cfg.project_id)'. Reinstall with -ProjectId $($cfg.project_id) to keep its history." }
  if ($DryRun) { Write-Host 'DRY RUN: nothing was changed.' }
  if ($Conflicts -gt 0) { exit 2 }; exit 0
}

# ---------------------------------------------------------------- config
$cfgRel = "$GdtRel/config.json"
$cfg = ReadJson $cfgRel
$isNew = ($null -eq $cfg)
if ($isNew) { $cfg = [ordered]@{} }
$before = Canon $cfg
if (-not $cfg.Contains('schema')) { $cfg['schema'] = 'frogbox.gdt.config/2' }
if (-not $cfg.Contains('enabled')) { $cfg['enabled'] = $true }
if ($Disable) { $cfg['enabled'] = $false }
if ($Enable) { $cfg['enabled'] = $true }
if ($PublicName) {
  $clean = ($PublicName -replace '[^A-Za-z0-9 _.\-]', '').Trim()
  if (-not $clean -or $clean.Length -gt 60) { Write-Host 'ERROR: -PublicName must be 1-60 characters of A-Z a-z 0-9 space _ . -'; exit 1 }
  $cfg['public_name'] = $clean
}
if (-not $cfg.Contains('public_name') -or -not $cfg['public_name']) {
  Write-Host 'ERROR: -PublicName is required (the public alias shown on the dashboard; it is never taken from the folder or repository name).'
  if ($cfg.Contains('project_name')) { Write-Host '       This is a v1 install: pass -PublicName to migrate it.' }
  exit 1
}
if ($cfg.Contains('project_name')) { $cfg.Remove('project_name') }   # v1 field
if ($ProjectId) {
  if ($ProjectId -cnotmatch '^[a-z0-9][a-z0-9-]{1,39}$') { Write-Host 'ERROR: -ProjectId must match ^[a-z0-9][a-z0-9-]{1,39}$'; exit 1 }
  if ($cfg.Contains('project_id') -and $cfg['project_id'] -ne $ProjectId) { Write-Host "WARNING: changing project_id from $($cfg['project_id']) starts a separate history." }
  $cfg['project_id'] = $ProjectId
}
if (-not $cfg.Contains('project_id') -or -not $cfg['project_id']) { $cfg['project_id'] = 'p-' + [Guid]::NewGuid().ToString('N').Substring(0, 10) }
if (-not $cfg.Contains('tracker_repo')) { $cfg['tracker_repo'] = 'crosenlund79/GameDevTracker' }
if ($Lifecycle) { $cfg['lifecycle'] = $Lifecycle }
if ($TestProject) { $cfg['test'] = $true }
if ((Canon $cfg) -ne $before) { WriteText $cfgRel (FormatJson $cfg); if ($isNew) { Add 'added' $cfgRel "project_id $($cfg['project_id'])" } else { Add 'updated' $cfgRel 'options applied' } }
else { Add 'unchanged' $cfgRel '' }

# ---------------------------------------------------------------- managed files
$files = [ordered]@{}
$oldFiles = @{}; if ($Install -and $Install.Contains('files') -and $Install.files) { foreach ($k in @($Install.files.Keys)) { $oldFiles[$k] = $Install.files[$k] } }
foreach ($name in @('gdt.sh', 'gdt.ps1')) {
  $rel = "$GdtRel/$name"
  $src = [IO.File]::ReadAllText((Join-Path $Root "gdt/$name")).Replace("`r`n", "`n")
  $want = Hash $src; $files[$rel] = $want
  $cur = ReadText $rel
  if ($null -eq $cur) { WriteText $rel $src; Add 'added' $rel ''; continue }
  $curHash = Hash $cur
  if ($curHash -eq $want) { Add 'unchanged' $rel ''; continue }
  if ($oldFiles.ContainsKey($rel) -and $oldFiles[$rel] -ne $curHash) {
    if (-not $DryRun) { $bk = TP "$GdtRel/backup/$Stamp"; New-Item -ItemType Directory -Path $bk -Force | Out-Null; Copy-Item -LiteralPath (TP $rel) -Destination $bk -Force }
    Add 'updated' $rel "was modified locally; previous copy in $GdtRel/backup/$Stamp/"
  } else { Add 'updated' $rel '' }
  WriteText $rel $src
}
if (-not (Test-Path -LiteralPath (TP "$GdtRel/.gitignore"))) { WriteText "$GdtRel/.gitignore" "backup/`n"; Add 'added' "$GdtRel/.gitignore" 'ignores backup/' }
if (Test-Path -LiteralPath (TP "$GdtRel/VERSION")) { RemoveFile "$GdtRel/VERSION"; Add 'removed' "$GdtRel/VERSION" 'v1 file; replaced by install.json' }

MergeHooks
SetBlock 'CLAUDE.md' ([IO.File]::ReadAllText((Join-Path $Root 'templates/CLAUDE.gdt.md'))) $ClaudeOpen $ClaudeClose
SetBlock '.gitattributes' $AttrBody $AttrOpen $AttrClose

# ---------------------------------------------------------------- install record (rewritten only when something it records changed)
$rec = [ordered]@{ schema = 'frogbox.gdt.install/1'; gdt_version = $Version; source_ref = $SrcRef; source_commit = $Commit; source = $Source
  installed_at = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ'); files = $files; blocks = $NewBlocks }
$same = $false
if ($Install -and $Install.Contains('installed_at')) {
  $cmp = [ordered]@{}; foreach ($k in @($rec.Keys)) { $cmp[$k] = $rec[$k] }; $cmp.installed_at = $Install.installed_at
  $same = ((Canon $cmp) -eq (Canon $Install))
}
if ($same) { Add 'unchanged' "$GdtRel/install.json" "GDT $Version ($SrcRef)" }
else { WriteText "$GdtRel/install.json" (FormatJson $rec); Add 'updated' "$GdtRel/install.json" "GDT $Version ($SrcRef, $Commit)" }

$Results | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
if ($cfg['enabled'] -eq $false) { Write-Host 'Reporting is DISABLED for this repository (enabled=false): nothing is recorded or sent.' }
if ($DryRun) { Write-Host 'DRY RUN: nothing was changed.' }
else { Write-Host 'Next: review and commit .claude/gdt/, .claude/settings.json, CLAUDE.md and .gitattributes in the target repository.' }
if ($Conflicts -gt 0) { exit 2 }
exit 0
