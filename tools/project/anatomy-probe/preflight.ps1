# Read-only gate. No container start/restart, file edits, map, DB or secrets output.
$ErrorActionPreference = 'Stop'
$repo = 'C:\MMORPG\canary'
$root = 'C:\MMORPG\art-lab\server-render'
$client = 'C:\MMORPG\art-lab\client-render'
Set-Location -LiteralPath $repo
git status --short --branch
git branch -vv
git rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Git inspection failed.' }
foreach ($p in @("$root\data-render-lab\scripts", "$client\modules", "$client\init.lua")) {
    if (!(Test-Path -LiteralPath $p)) { throw "Missing isolated path: $p" }
}
docker ps -a --format '{{.Names}} {{.Status}} {{.Ports}}'
if ($LASTEXITCODE -ne 0) { throw 'Docker inspection failed.' }
$id = 'mmorpg-render-server-1'
$project = docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' $id
if ($LASTEXITCODE -ne 0 -or $project -ne 'mmorpg-render') { throw 'Expected isolated server not identified.' }
$service = docker inspect --format '{{index .Config.Labels "com.docker.compose.service"}}' $id
if ($LASTEXITCODE -ne 0 -or $service -ne 'server') { throw 'Wrong service.' }
docker inspect --format '{{.Image}} {{.State.Status}}' $id
docker inspect --format '{{range .Mounts}}{{println .Source .Destination}}{{end}}' $id
if ($LASTEXITCODE -ne 0) { throw 'Mount inspection failed.' }
$pack = Join-Path $root 'data-render-lab'
Write-Host '--- Local client and custom datapack opcode candidates ---'
$pattern = '(?i)extended.?opcode|\bopcode\b'
foreach ($dir in @("$client\modules", "$pack\scripts")) {
    Get-ChildItem -LiteralPath $dir -Recurse -File -Filter '*.lua' | ForEach-Object {
        $matchesFound = Select-String -LiteralPath $_.FullName -Pattern $pattern
        if ($matchesFound) {
            $candidate = Select-String -LiteralPath $_.FullName -Pattern '(?i)\b201\b|\b0xc9\b'
            $matchesFound | ForEach-Object { Write-Host "$($_.Path):$($_.LineNumber): $($_.Line.Trim())" }
            $candidate | ForEach-Object { Write-Host "CANDIDATE $($_.Path):$($_.LineNumber): $($_.Line.Trim())" }
        }
    }
}
Write-Host '--- Running server core opcode references (read only) ---'
$state = docker inspect --format '{{.State.Running}}' $id
if ($LASTEXITCODE -ne 0) { throw 'State inspection failed.' }
if ($state -eq 'true') {
    docker exec $id sh -c 'grep -RinE "extended.?opcode|onExtendedOpcode" /canary/data/scripts /canary/data/libs /canary/data-render-lab/scripts 2>/dev/null; rc=$?; if [ "$rc" -gt 1 ]; then exit "$rc"; fi; exit 0'
    if ($LASTEXITCODE -ne 0) { Write-Warning 'Server scan incomplete; do not deploy.' }
} else {
    Write-Warning 'Server stopped. Core collision scan pending; do not deploy.'
}
Write-Host 'PREFLIGHT ONLY: no deployment. Review output before allocating opcode 201.'
