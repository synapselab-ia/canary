$ErrorActionPreference = 'Stop'
$pack = 'C:\MMORPG\art-lab\server-render\data-render-lab'
$map = Join-Path $pack 'world\render-lab.otbm'
if (!(Test-Path -LiteralPath $map -PathType Leaf)) { throw 'Prepared render lab map missing.' }
if ((Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash -ne 'ee700df3b6738d259ee470ceb8c6ab8a919099c12e65f6c015ad5cdcf52cf3bb') { throw 'Unexpected render lab map; stop.' }
$files = [ordered]@{
    'lib\core\quests.lua' = 'return require("data.lib.core.quests.loader").load(DATA_DIRECTORY)'
    'lib\core\quests\catalog\init.lua' = 'return {}'
}
# Preflight both paths before writing either; never replace a customized catalog.
foreach ($rel in $files.Keys) {
    $path = Join-Path $pack $rel
    if (Test-Path -LiteralPath $path) {
        if (!(Test-Path -LiteralPath $path -PathType Leaf) -or [System.IO.File]::ReadAllText($path).Trim() -ne $files[$rel]) {
            throw "Existing custom file: $path. Stop; do not overwrite."
        }
    }
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
foreach ($rel in $files.Keys) {
    $path = Join-Path $pack $rel
    if (!(Test-Path -LiteralPath $path)) {
        New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
        [System.IO.File]::WriteAllText($path, ($files[$rel]+[Environment]::NewLine), $utf8)
    }
}
Write-Host 'RENDER QUEST CATALOG READY (0 quests)'
Write-Host 'Only isolated render datapack files added. No database, map or container changes.'
