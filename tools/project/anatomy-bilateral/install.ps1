# Windows PowerShell 5.1. Coordinated upgrade of exactly two existing Lua files.
# Existing v1 server and v2 dock must match staged original bytes. Close all clients.
# No automatic stop/start, no bot/asset/profile/map/DB changes.
param([switch]$Rollback)
$ErrorActionPreference = 'Stop'
$lab = 'C:\MMORPG\art-lab'
$client = Join-Path $lab 'client-render'
$pack = Join-Path $lab 'server-render\data-render-lab'
$server = Join-Path $pack 'scripts\authoral_anatomy_probe_v1.lua'
$panel = Join-Path $client 'mods\authoral_anatomy\anatomy.lua'
$backup = Join-Path $lab 'anatomy-bilateral-backup'
$id = 'mmorpg-render-server-1'
if (Get-Process -Name 'otclient*' -ErrorAction SilentlyContinue) { throw 'Close all OTClient windows first.' }
foreach ($p in @($lab,$client,(Join-Path $client 'mods'),(Split-Path $panel),(Join-Path $lab 'server-render'),$pack,(Split-Path $server),$panel,$server)) {
    if (!(Test-Path -LiteralPath $p)) { throw "Missing isolated path: $p" }
    if ((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected link: $p" }
}
$json = docker inspect $id
if ($LASTEXITCODE -ne 0 -or !$json) { throw 'Cannot inspect render container.' }
$m = @(($json -join [Environment]::NewLine) | ConvertFrom-Json)[0]
if ($m.Config.Labels.'com.docker.compose.project' -ne 'mmorpg-render' -or $m.Config.Labels.'com.docker.compose.service' -ne 'server') { throw 'Wrong project/service.' }
if ($m.Image -ne 'sha256:caf9d77cf1332c7a478fc47a59009d11bce9b32339bd5f226b9074752d7185cc') { throw 'Runtime image changed; review first.' }
$bind = @($m.Mounts | Where-Object { $_.Destination -eq '/canary/data-render-lab' -and $_.Type -eq 'bind' })
if ($bind.Count -ne 1 -or ($bind[0].Source -replace '\\','/').TrimEnd('/') -ne ($pack -replace '\\','/')) { throw 'Unexpected pack mount.' }
if ($m.State.Status -ne 'exited') { throw 'Stop ONLY mmorpg-render-server-1 first; no files changed.' }
function Hash([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }
$project = Split-Path $PSScriptRoot
$oldServer = Join-Path $project 'anatomy-probe\server.lua'
$oldPanel = Join-Path $project 'anatomy-panel-v2\anatomy.lua'
$newServer = Join-Path $PSScriptRoot 'server.lua'
$newPanel = Join-Path $PSScriptRoot 'anatomy.lua'
$savedServer = Join-Path $backup 'server.lua'
$savedPanel = Join-Path $backup 'anatomy.lua'
function Assert-Hash([string]$a,[string]$b) {
    if ((Hash $a) -ne (Hash $b)) { throw "Unexpected contents: $a. No overwrite." }
}
function Replace-Verified([string]$from,[string]$to) {
    [IO.File]::Copy($from,$to,$true)
    Assert-Hash $from $to
}
if (Test-Path -LiteralPath $backup) {
    if ((Get-Item -LiteralPath $backup).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected backup link.' }
    foreach ($p in @($savedServer,$savedPanel)) {
        if (!(Test-Path -LiteralPath $p -PathType Leaf) -or ((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Incomplete backup. Preserve it.' }
    }
    Assert-Hash $savedServer $oldServer
    Assert-Hash $savedPanel $oldPanel
    Assert-Hash $server $newServer
    Assert-Hash $panel $newPanel
    if (!$Rollback) { Write-Host 'BILATERAL ANATOMY ALREADY INSTALLED'; exit 0 }
    try {
        Replace-Verified $savedServer $server
        Replace-Verified $savedPanel $panel
    } catch {
        # If either restore fails, keep known new versions together if possible.
        Replace-Verified $newServer $server
        Replace-Verified $newPanel $panel
        throw
    }
    Remove-Item -LiteralPath $savedServer,$savedPanel
    Remove-Item -LiteralPath $backup
    Write-Host 'BILATERAL ROLLBACK COMPLETE'
    exit 0
}
if ($Rollback) { throw 'No bilateral backup exists.' }
Assert-Hash $server $oldServer
Assert-Hash $panel $oldPanel
# Require existing successful v2 upgrade ledger; do not change it. Undo bilateral first before v2 rollback.
$ledger = Join-Path $lab 'anatomy-panel-v2-backup\installed.json'
if (!(Test-Path -LiteralPath $ledger -PathType Leaf)) { throw 'Missing v2 installation ledger.' }
$record = [IO.File]::ReadAllText($ledger) | ConvertFrom-Json
$entry = @($record.panel | Where-Object {$_.path -eq 'anatomy.lua'})
if ($entry.Count -ne 1 -or $entry[0].hash -ne (Hash $panel)) { throw 'V2 ledger does not match panel.' }
New-Item -ItemType Directory -Path $backup | Out-Null
[IO.File]::Copy($server,$savedServer,$false)
[IO.File]::Copy($panel,$savedPanel,$false)
Assert-Hash $savedServer $server
Assert-Hash $savedPanel $panel
try {
    Replace-Verified $newServer $server
    Replace-Verified $newPanel $panel
} catch {
    $failure = $_
    Replace-Verified $savedServer $server
    Replace-Verified $savedPanel $panel
    Remove-Item -LiteralPath $savedServer,$savedPanel
    Remove-Item -LiteralPath $backup
    throw $failure
}
Write-Host 'BILATERAL ANATOMY INSTALLED'
Write-Host 'Protocol v1/v2 server, v2 client, no combat effects. Render server remains stopped.'
Write-Host "Backup: $backup"
