# Installs only the standalone authoral module into the isolated client mods directory.
# PowerShell 5.1. Close OTClient first. No server, database, or profile changes.
param([switch]$Rollback)
$ErrorActionPreference = 'Stop'
$client = 'C:\MMORPG\art-lab\client-render'
$profile = 'C:\MMORPG\art-lab\profile-render'
$mods = Join-Path $client 'mods'
$dest = Join-Path $mods 'authoral_anatomy'
$files = @('anatomy.lua','anatomy.otmod','anatomy.otui')
if (Get-Process -Name 'otclient*' -ErrorAction SilentlyContinue) { throw 'Close all OTClient windows before installing or removing the module.' }
foreach ($p in @($client,$profile,$mods)) {
    if (!(Test-Path -LiteralPath $p -PathType Container)) { throw "Missing isolated path: $p" }
    $item = Get-Item -LiteralPath $p
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected link: $p" }
}
if (!(Test-Path -LiteralPath (Join-Path $client 'init.lua') -PathType Leaf)) { throw 'Isolated client init.lua missing.' }
foreach ($name in $files) {
    if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $name) -PathType Leaf)) { throw "Missing staged source: $name" }
}
function Assert-Owned {
    $item = Get-Item -LiteralPath $dest
    if (!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Unexpected destination.' }
    $existing = @(Get-ChildItem -LiteralPath $dest -Force)
    if ($existing.Count -ne $files.Count) { throw 'Unexpected contents; do not overwrite or delete.' }
    foreach ($name in $files) {
        $src = Join-Path $PSScriptRoot $name
        $dst = Join-Path $dest $name
        if (!(Test-Path -LiteralPath $dst -PathType Leaf)) { throw 'Installed file missing.' }
        if ((Get-Item -LiteralPath $dst).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected file link.' }
        if ((Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash) { throw "File differs: $name" }
    }
}
if (Test-Path -LiteralPath $dest) {
    Assert-Owned
    if ($Rollback) {
        foreach ($name in $files) { Remove-Item -LiteralPath (Join-Path $dest $name) }
        Remove-Item -LiteralPath $dest
        Write-Host 'ANATOMY PANEL REMOVED'
    } else { Write-Host 'ANATOMY PANEL ALREADY INSTALLED' }
    exit 0
}
if ($Rollback) { Write-Host 'ANATOMY PANEL ALREADY ABSENT'; exit 0 }
# Build a complete private staging directory before moving into mods.
$temp = Join-Path $client ('anatomy-stage-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    foreach ($name in $files) {
        $src = Join-Path $PSScriptRoot $name
        $dst = Join-Path $temp $name
        [IO.File]::Copy($src,$dst,$false)
        if ((Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash) { throw "Copy verification failed: $name" }
    }
    [IO.Directory]::Move($temp,$dest)
    Assert-Owned
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
Write-Host "ANATOMY PANEL INSTALLED: $dest"
Write-Host 'Client only. Server and combat unchanged.'
