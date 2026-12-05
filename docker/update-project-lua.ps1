# Deploy the project-owned Lua smoke test to the isolated development container.
# Run after logging out of the development game. Does not rebuild or remove volumes.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Program failed (exit $LASTEXITCODE). Deployment stopped."
    }
}
Push-Location $repo
try {
    $branch = & git branch --show-current
    if ($LASTEXITCODE -ne 0 -or $branch -ne 'development') {
        throw 'Expected the development branch.'
    }
    $changes = & git status --porcelain
    if ($LASTEXITCODE -ne 0 -or $changes) {
        throw 'Git checkout is not clean. Review git status before deploying.'
    }
    Invoke-Checked -Program git -Arguments @('pull','--ff-only','origin','development')
    $revision = & git rev-parse --short HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read source revision.' }
    Write-Host "Deploying project Lua from $revision"
    Set-Location $PSScriptRoot
    $compose = @('compose','-p','mmorpg-dev','-f','docker-compose.project.yml')
    $container = & docker @compose ps --status running -q server
    if ($LASTEXITCODE -ne 0 -or -not $container) {
        throw 'The mmorpg-dev server must already be running.'
    }
    # Explicit allowlist; extend deliberately as project scripts are added.
    $files = @('data/scripts/talkactions/player/project_probe.lua')
    foreach ($file in $files) {
        if (-not (Test-Path -LiteralPath "../$file" -PathType Leaf)) {
            throw "Missing project script: $file"
        }
        Invoke-Checked -Program docker -Arguments ($compose + @('cp',"../$file","server:/canary/$file"))
    }
    Invoke-Checked -Program docker -Arguments ($compose + @('restart','-t','60','server'))
    Write-Host 'Files copied and restart requested. Verify the online message and !devcheck in game.'
    Invoke-Checked -Program docker -Arguments ($compose + @('logs','--tail=20','server'))
}
finally {
    Pop-Location
}
