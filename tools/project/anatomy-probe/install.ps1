# PowerShell 5.1. Stage exactly one inert probe file in the verified stopped render server.
# No restart. Use -Rollback to remove only the byte-identical installed file.
param([switch]$Rollback)
$ErrorActionPreference = 'Stop'
$pack = 'C:\MMORPG\art-lab\server-render\data-render-lab'
$client = 'C:\MMORPG\art-lab\client-render'
$source = Join-Path $PSScriptRoot 'server.lua'
$dest = Join-Path $pack 'scripts\authoral_anatomy_probe_v1.lua'
$id = 'mmorpg-render-server-1'
$json = docker inspect $id
if ($LASTEXITCODE -ne 0 -or !$json) { throw 'Cannot inspect render container.' }
$m = @(($json -join [Environment]::NewLine) | ConvertFrom-Json)[0]
if ($m.Config.Labels.'com.docker.compose.project' -ne 'mmorpg-render' -or $m.Config.Labels.'com.docker.compose.service' -ne 'server') { throw 'Wrong project/service.' }
if ($m.State.Status -ne 'exited') { throw 'Render server must be stopped. No automatic stop.' }
if ($m.Image -ne 'sha256:caf9d77cf1332c7a478fc47a59009d11bce9b32339bd5f226b9074752d7185cc') { throw 'Runtime image changed; review first.' }
$bind = @($m.Mounts | Where-Object { $_.Destination -eq '/canary/data-render-lab' -and $_.Type -eq 'bind' })
if ($bind.Count -ne 1 -or ($bind[0].Source -replace '\\','/').TrimEnd('/') -ne ($pack -replace '\\','/')) { throw 'Unexpected pack mount.' }
if (!(Test-Path -LiteralPath "$pack\scripts" -PathType Container)) { throw 'Missing pack scripts.' }
if (!(Test-Path -LiteralPath $source -PathType Leaf)) { throw 'Missing staged probe.' }
$hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
if ($Rollback) {
    if (!(Test-Path -LiteralPath $dest)) { Write-Host 'PROBE ALREADY ABSENT'; exit 0 }
    if ((Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -ne $hash) { throw 'Probe changed locally; do not remove.' }
    Remove-Item -LiteralPath $dest
    Write-Host 'PROBE REMOVED. Server remains stopped.'
    exit 0
}
if (Test-Path -LiteralPath $dest) {
    if ((Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -eq $hash) { Write-Host 'PROBE ALREADY INSTALLED. Server remains stopped.'; exit 0 }
    throw 'Destination exists with different contents. Do not overwrite.'
}
if ([System.IO.File]::ReadAllText($source) -notmatch '(?m)^local OPCODE = 240\b') { throw 'Staged source does not match candidate 240.' }

# Review candidates in Lua files that refer to opcodes, plus the ExtendedIds alias table.
# Ordinary outer packet IDs are a different namespace; allow only the two known quest-log lines.
# This is a conservative heuristic, not a formal proof of dynamic alias allocation.
function Assert-NoConflict([string]$Directory, [bool]$ClientTree) {
    if (!(Test-Path -LiteralPath $Directory -PathType Container)) { throw "Missing scan directory: $Directory" }
    $conflicts = @()
    $files = @(Get-ChildItem -LiteralPath $Directory -Recurse -File -Filter '*.lua')
    foreach ($file in $files) {
        $txt = [System.IO.File]::ReadAllText($file.FullName)
        if ($txt -notmatch '(?i)extended.?opcode|\bopcode\b|ExtendedIds') { continue }
        $hits = @(Select-String -LiteralPath $file.FullName -Pattern '(?i)\b240\b|\b0xf0\b')
        foreach ($hit in $hits) {
            if ($ClientTree -and $file.FullName -like '*\gamelib\protocol.lua' -and
                $hit.Line -match '^\s*(GameServerQuestLog|ClientRequestQuestLog)\s*=\s*240\s*,') { continue }
            $conflicts += "$($file.FullName):$($hit.LineNumber)"
        }
    }
    if ($conflicts.Count -gt 0) {
        $conflicts | ForEach-Object { Write-Host "REVIEW REQUIRED: $_" }
        throw 'Candidate 240 has unresolved local references. Nothing installed.'
    }
    Write-Host "CANDIDATE SCAN OK: $Directory ($($files.Count) Lua files)"
}
Assert-NoConflict "$client\modules" $true
if (Test-Path -LiteralPath "$client\mods" -PathType Container) { Assert-NoConflict "$client\mods" $true }
Assert-NoConflict "$pack\scripts" $false
Assert-NoConflict "$pack\lib" $false
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ('authoral-install-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    foreach ($part in @('scripts','libs')) {
        docker cp "${id}:/canary/data/$part" $temp
        if ($LASTEXITCODE -ne 0) { throw 'Core copy failed. Nothing installed.' }
        Assert-NoConflict (Join-Path $temp $part) $false
    }
    # Actual runtime helper must exist before any packet is sent.
    $helper = Join-Path $temp 'libs\functions\player.lua'
    if (!(Test-Path -LiteralPath $helper -PathType Leaf) -or
        [System.IO.File]::ReadAllText($helper) -notmatch 'function\s+Player\.isUsingOtClient\s*\(') {
        throw 'Runtime OTClient guard not confirmed. Nothing installed.'
    }
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force
}
# Exclusive create prevents overwriting even if another process creates the file.
$bytes = [System.IO.File]::ReadAllBytes($source)
$stream = [System.IO.File]::Open($dest,[System.IO.FileMode]::CreateNew,[System.IO.FileAccess]::Write)
try { $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
if ((Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -ne $hash) { throw 'Installed hash mismatch. Keep server stopped.' }
Write-Host "PROBE INSTALLED: $dest"
Write-Host "SHA256: $hash"
Write-Host 'OPCODE 240 / NO COMBAT EFFECTS / SERVER REMAINS STOPPED'
