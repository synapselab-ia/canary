# Upgrade verified v0.1 to v0.2 in isolated client ONLY. PowerShell 5.1.
# Bot assets stay intact; only its isolated mod-loader entry is disabled.
param([switch]$Rollback)
$ErrorActionPreference = 'Stop'
$lab = 'C:\MMORPG\art-lab'
$client = Join-Path $lab 'client-render'
$mods = Join-Path $client 'mods'
$dest = Join-Path $mods 'authoral_anatomy'
$loader = Join-Path $mods 'client_mods\mods.otmod'
$backup = Join-Path $lab 'anatomy-panel-v2-backup'
$old = Join-Path $backup 'v1'
$originalLoader = Join-Path $backup 'mods.original.otmod'
$ledger = Join-Path $backup 'installed.json'
$files = @('anatomy.lua','anatomy.otmod','anatomy.otui')
if (Get-Process -Name 'otclient*' -ErrorAction SilentlyContinue) { throw 'Close all OTClient windows first.' }
foreach ($p in @($lab,$client,$mods,(Join-Path $lab 'profile-render'),(Split-Path $loader),$dest)) {
    if (!(Test-Path -LiteralPath $p -PathType Container)) { throw "Missing directory: $p" }
    if ((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected link: $p" }
}
if (!(Test-Path -LiteralPath $loader -PathType Leaf) -or ((Get-Item -LiteralPath $loader).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Unexpected mod loader.' }
function Hash([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }
function Get-Inventory([string]$folder) {
    $all = @(Get-ChildItem -LiteralPath $folder -Recurse -Force)
    foreach ($item in $all) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected link: $($item.FullName)" }
    }
    @($all | Where-Object {!$_.PSIsContainer} | Sort-Object FullName | ForEach-Object {
        [pscustomobject]@{path=$_.FullName.Substring($folder.Length+1);hash=(Hash $_.FullName)}
    })
}
function Assert-Inventory([string]$folder,$expected) {
    $actual = @(Get-Inventory $folder)
    if ($actual.Count -ne @($expected).Count) { throw "Unexpected files: $folder" }
    for ($i=0;$i -lt $actual.Count;$i++) {
        if ($actual[$i].path -ne $expected[$i].path -or $actual[$i].hash -ne $expected[$i].hash) { throw "Modified file: $($actual[$i].path)" }
    }
}
if (Test-Path -LiteralPath $backup) {
    if ((Get-Item -LiteralPath $backup).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected backup link.' }
    if (!(Test-Path -LiteralPath $ledger -PathType Leaf)) { throw "Incomplete previous backup. Preserve it and report: $backup" }
    $record = [IO.File]::ReadAllText($ledger) | ConvertFrom-Json
    Assert-Inventory $dest $record.panel
    Assert-Inventory $old $record.oldPanel
    if ((Hash $loader) -ne $record.loader -or (Hash $originalLoader) -ne $record.originalLoader) { throw 'Mod loader changed since install. Stop.' }
    if (!$Rollback) { Write-Host 'ANATOMY PANEL V2 ALREADY INSTALLED'; exit 0 }
    $removed = Join-Path $backup 'v2-removed'
    [IO.Directory]::Move($dest,$removed)
    try {
        [IO.Directory]::Move($old,$dest)
        [IO.File]::Copy($originalLoader,$loader,$true)
    } catch {
        # Leave backup untouched for manual recovery; never delete partially restored files.
        throw "Rollback interrupted; preserve $backup. $($_.Exception.Message)"
    }
    Remove-Item -LiteralPath $removed -Recurse -Force
    Remove-Item -LiteralPath $ledger
    Remove-Item -LiteralPath $originalLoader
    Remove-Item -LiteralPath $backup
    Write-Host 'V1 PANEL AND ORIGINAL BOT LOADER RESTORED'
    exit 0
}
if ($Rollback) { throw 'No v2 backup exists. Nothing removed.' }

# Ensure the old module is exactly the previously staged v1; no overwrites of custom work.
$v1 = Join-Path (Split-Path $PSScriptRoot) 'anatomy-panel'
$expected = @($files | Sort-Object | ForEach-Object {[pscustomobject]@{path=$_;hash=(Hash (Join-Path $v1 $_))}})
Assert-Inventory $dest $expected
$loaderText = [IO.File]::ReadAllText($loader)
$pattern = '(?m)^[ \t]*-[ \t]+game_bot[ \t]*(?:\r?\n|$)'
if ([regex]::Matches($loaderText,$pattern).Count -ne 1) { throw 'Expected exactly one game_bot load-later entry. No changes.' }
$botManifest = Join-Path $mods 'game_bot\bot.otmod'
if (!(Test-Path -LiteralPath $botManifest -PathType Leaf)) { throw 'Bot module missing. No changes.' }
$botText = [IO.File]::ReadAllText($botManifest)
if ($botText -match '(?im)^\s*autoload\s*:\s*true\b') { throw 'Bot autoloads independently. Review before disabling.' }
# Do not disable a module another manifest explicitly depends on.
foreach ($tree in @((Join-Path $client 'modules'),$mods)) {
    foreach ($manifest in @(Get-ChildItem -LiteralPath $tree -Recurse -File -Filter '*.otmod')) {
        if ($manifest.FullName -eq $loader -or $manifest.FullName -eq $botManifest) { continue }
        if ([IO.File]::ReadAllText($manifest.FullName) -match '(?m)^[^#\r\n]*\bgame_bot\b') { throw "Other manifest references game_bot: $($manifest.FullName)" }
    }
}

$stage = Join-Path $lab ('anatomy-v2-stage-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$backed = $false; $movedOld = $false; $movedNew = $false; $loaderChanged = $false; $preserveStage = $false
try {
    foreach ($name in $files) { [IO.File]::Copy((Join-Path $PSScriptRoot $name),(Join-Path $stage $name),$false) }
    & (Join-Path $PSScriptRoot 'build-art.ps1') -OutputDirectory (Join-Path $stage 'art')
    $png = @(Get-ChildItem -LiteralPath (Join-Path $stage 'art') -File -Filter '*.png')
    if ($png.Count -ne 12) { throw 'Expected eleven pieces and one icon.' }
    $newInventory = @(Get-Inventory $stage)
    if ($newInventory.Count -ne 15) { throw 'Unexpected v2 inventory.' }
    New-Item -ItemType Directory -Path $backup | Out-Null
    $backed = $true
    [IO.File]::Copy($loader,$originalLoader,$false)
    $originalHash = Hash $originalLoader
    if ((Hash $loader) -ne $originalHash) { throw 'Mod loader changed during staging.' }
    Assert-Inventory $dest $expected
    [IO.Directory]::Move($dest,$old)
    $movedOld = $true
    [IO.Directory]::Move($stage,$dest)
    $movedNew = $true
    $loaderChanged = $true
    [IO.File]::WriteAllText($loader,[regex]::Replace($loaderText,$pattern,''),[Text.UTF8Encoding]::new($false))
    Assert-Inventory $dest $newInventory
    $record = @{panel=$newInventory;oldPanel=$expected;loader=(Hash $loader);originalLoader=$originalHash}
    [IO.File]::WriteAllText($ledger,($record | ConvertTo-Json -Depth 6),[Text.UTF8Encoding]::new($false))
    Write-Host 'ANATOMY PANEL V2 INSTALLED'
    Write-Host 'Bot loader disabled in client-render only. Original bot files preserved.'
    Write-Host "Rollback backup: $backup"
} catch {
    $failure = $_
    try {
        if ($loaderChanged) { [IO.File]::Copy($originalLoader,$loader,$true) }
        if ($movedNew) { [IO.Directory]::Move($dest,$stage) }
        if ($movedOld) { [IO.Directory]::Move($old,$dest) }
        if ($backed) {
            if (Test-Path -LiteralPath $ledger) { Remove-Item -LiteralPath $ledger }
            if (Test-Path -LiteralPath $originalLoader) { Remove-Item -LiteralPath $originalLoader }
            Remove-Item -LiteralPath $backup
        }
    } catch { $preserveStage = $true; throw "Upgrade failed and recovery interrupted. Preserve backup and stage: $backup / $stage. $($_.Exception.Message)" }
    throw $failure
} finally {
    if (!$preserveStage -and (Test-Path -LiteralPath $stage)) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
