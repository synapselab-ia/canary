# PowerShell 5.1 compatible. Read-only container inspection; temporary core snapshot only.
$ErrorActionPreference = 'Stop'
$repo = 'C:\MMORPG\canary'
$root = 'C:\MMORPG\art-lab\server-render'
$client = 'C:\MMORPG\art-lab\client-render'
Set-Location -LiteralPath $repo
git status --short --branch
git branch -vv
git rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Git inspection failed.' }
$pack = Join-Path $root 'data-render-lab'
foreach ($p in @("$pack\scripts", "$client\modules", "$client\init.lua")) {
    if (!(Test-Path -LiteralPath $p)) { throw "Missing isolated path: $p" }
}
docker ps -a --format '{{.Names}} {{.Status}} {{.Ports}}'
if ($LASTEXITCODE -ne 0) { throw 'Docker inspection failed.' }
$id = 'mmorpg-render-server-1'
# Do not pass Go templates with embedded double quotes to native executables.
# Parse inspect JSON privately; never print raw JSON (may contain credentials).
$json = docker inspect $id
if ($LASTEXITCODE -ne 0 -or !$json) { throw 'Container inspect failed.' }
$meta = (($json -join [Environment]::NewLine) | ConvertFrom-Json)
$meta = @($meta)[0]
if ($meta.Config.Labels.'com.docker.compose.project' -ne 'mmorpg-render' -or
    $meta.Config.Labels.'com.docker.compose.service' -ne 'server') {
    throw 'Expected isolated server not identified.'
}
Write-Host "PROJECT: mmorpg-render / SERVICE: server / STATE: $($meta.State.Status)"
Write-Host "IMAGE: $($meta.Image)"
$meta.Mounts | ForEach-Object {
    Write-Host "MOUNT: $($_.Source) -> $($_.Destination) ($($_.Type))"
}
$mount = @($meta.Mounts | Where-Object { $_.Destination -eq '/canary/data-render-lab' -and $_.Type -eq 'bind' })
if ($mount.Count -ne 1) { throw 'Expected isolated datapack bind mount missing.' }
# Verify common Windows/Docker Desktop host path forms. Unknown forms fail closed.
$expected = ($pack -replace '\\','/').ToLowerInvariant().TrimEnd('/')
$actual = ($mount[0].Source -replace '\\','/').ToLowerInvariant().TrimEnd('/')
$drive = $expected.Substring(0,1)
$suffix = $expected.Substring(2)
$accepted = @($expected, "/run/desktop/mnt/host/$drive$suffix", "/host_mnt/$drive$suffix", "/mnt/$drive$suffix", "/$drive$suffix")
if ($accepted -notcontains $actual) { throw 'Datapack source path differs from expected. Review mount before continuing.' }
Write-Host 'ISOLATED MOUNT VERIFIED'

function Find-OpcodeReferences([string]$Directory, [string]$Label) {
    Write-Host "--- $Label ---"
    $files = @(Get-ChildItem -LiteralPath $Directory -Recurse -File -Filter '*.lua')
    $related = 0
    $candidates = 0
    foreach ($file in $files) {
        $hits = @(Select-String -LiteralPath $file.FullName -Pattern '(?i)extended.?opcode|\bopcode\b')
        if ($hits.Count -eq 0) { continue }
        $related++
        $relative = $file.FullName.Substring($Directory.TrimEnd('\').Length).TrimStart('\')
        $numbers = @($hits | ForEach-Object { $_.LineNumber })
        Write-Host "OPCODE FILE: $relative (lines $($numbers -join ','))"
        $numeric = @(Select-String -LiteralPath $file.FullName -Pattern '(?i)\b201\b|\b0xc9\b')
        foreach ($hit in $numeric) {
            # Report location only, not arbitrary local script text.
            $candidates++
            Write-Host "CANDIDATE 201: $relative line $($hit.LineNumber)"
        }
    }
    Write-Host "SUMMARY: $($files.Count) Lua files / $related opcode-related files / $candidates numeric candidate references"
}
Find-OpcodeReferences "$client\modules" 'CLIENT MODULES'
if (Test-Path -LiteralPath "$client\mods" -PathType Container) {
    Find-OpcodeReferences "$client\mods" 'CLIENT MODS'
}
Find-OpcodeReferences "$pack\scripts" 'CUSTOM DATAPACK SCRIPTS'
if (Test-Path -LiteralPath "$pack\lib" -PathType Container) {
    Find-OpcodeReferences "$pack\lib" 'CUSTOM DATAPACK LIB'
}
# docker cp works for stopped containers too; never start the server for this scan.
# Snapshot only the core script directories into a new private temporary directory.
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ('authoral-opcode-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    foreach ($part in @('scripts','libs')) {
        docker cp "${id}:/canary/data/$part" $temp
        if ($LASTEXITCODE -ne 0) { throw "Core snapshot failed: $part. Do not deploy." }
        $copied = Join-Path $temp $part
        if (!(Test-Path -LiteralPath $copied -PathType Container)) { throw "Missing core snapshot: $part" }
        Find-OpcodeReferences $copied "SERVER CORE $part"
    }
} finally {
    # Delete only the unique temporary directory created by this script.
    Remove-Item -LiteralPath $temp -Recurse -Force
}
Write-Host 'PREFLIGHT COMPLETE: no deployment or server restart. Review candidate references and aliases before reserving opcode 201.'
