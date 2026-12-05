# One-time install into the existing mmorpg-dev container only. Log out first.
$ErrorActionPreference = 'Stop'
$compose = @('compose','-p','mmorpg-dev','-f','docker-compose.project.yml')
function Invoke-Docker {
    param([string[]]$Arguments)
    & docker @compose @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Docker command failed (exit $LASTEXITCODE). Stop and inspect; do not rerun blindly." }
}
Push-Location $PSScriptRoot
try {
    $branch = & git branch --show-current
    if ($LASTEXITCODE -ne 0 -or $branch -ne 'development') { throw 'Expected development branch.' }
    $changes = & git status --porcelain
    if ($LASTEXITCODE -ne 0 -or $changes) { throw 'Expected clean checkout.' }
    & "$PSScriptRoot\test-dungeon-export.ps1"
    $container = & docker @compose ps --status running -q server
    if ($LASTEXITCODE -ne 0 -or -not $container) { throw 'Development server must be running.' }
    Invoke-Docker -Arguments @('exec','-T','server','grep','-E','^toggleMapCustom[[:space:]]*=[[:space:]]*true','/canary/config.lua')
    $target = '/canary/data-otservbr-global/world/custom'
    Invoke-Docker -Arguments @('exec','-T','server','mkdir','-p',$target)
    $files = @('dungeon-001-house.xml','dungeon-001-monster.xml','dungeon-001-npc.xml','dungeon-001.otbm')
    foreach ($file in $files) {
        Invoke-Docker -Arguments @('exec','-T','server','test','!','-e',"$target/$file")
    }
    foreach ($file in $files) {
        if ($file -eq 'dungeon-001.otbm') { continue }
        Invoke-Docker -Arguments @('cp',"../../map-tests/dungeon-001-v2/$file","server:$target/$file")
    }
    Invoke-Docker -Arguments @('cp','../data/scripts/talkactions/player/project_probe.lua','server:/canary/data/scripts/talkactions/player/project_probe.lua')
    Invoke-Docker -Arguments @('cp','../../map-tests/dungeon-001-v2/dungeon-001.otbm',"server:$target/dungeon-001.otbm")
    Invoke-Docker -Arguments @('restart','-t','60','server')
    Write-Host 'DUNGEON FILES INSTALLED. Restart requested; inspect logs before entering.'
    Invoke-Docker -Arguments @('logs','--tail=40','server')
}
finally { Pop-Location }
