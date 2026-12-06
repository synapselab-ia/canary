$ErrorActionPreference = 'Stop'
$pack = 'C:\MMORPG\art-lab\server-render\data-render-lab'
$map = Join-Path $pack 'world\render-lab.otbm'
if (!(Test-Path -LiteralPath $map -PathType Leaf)) { throw 'Prepared render lab map missing.' }
if ((Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash -ne 'ee700df3b6738d259ee470ceb8c6ab8a919099c12e65f6c015ad5cdcf52cf3bb') { throw 'Unexpected render lab map; stop.' }
$storage = @'
-- Minimal compatibility storage definitions for the isolated Render Lab.
-- Preserve Canary example/core identifiers; no global quest content.
Storage = {
    Quest = {
        Key = { ID1000 = 103 },
        ExampleQuest = { Example = 9000, Door = 9001 },
    },
    DelayLargeSeaShell = 30002,
    Imbuement = 30004,
    EmoteSpells = 30008,
    Promotion = 30018,
    RookgaardHints = 30019,
    PlayerWeaponReward = 30061,
}
GlobalStorage = {
    ExampleQuest = { Example = 60000 },
}
'@
$lib = @'
-- Render laboratory: no global datapack content.
dofile(DATA_DIRECTORY .. "/lib/core/storages.lua")
'@
$libPath = Join-Path $pack 'lib\lib.lua'
$storagePath = Join-Path $pack 'lib\core\storages.lua'
$oldLib = '-- Render laboratory: no global datapack content.'
if (!(Test-Path -LiteralPath $libPath -PathType Leaf)) { throw 'Expected render lib/lib.lua missing.' }
$currentLib = [System.IO.File]::ReadAllText($libPath).Trim()
if ($currentLib -ne $oldLib -and $currentLib -ne $lib.Trim()) { throw 'Customized lib/lib.lua found. Do not overwrite.' }
if (Test-Path -LiteralPath $storagePath) {
    if (!(Test-Path -LiteralPath $storagePath -PathType Leaf) -or [System.IO.File]::ReadAllText($storagePath).Trim() -ne $storage.Trim()) { throw 'Customized storages.lua found. Do not overwrite.' }
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
New-Item -ItemType Directory -Path (Split-Path -Parent $storagePath) -Force | Out-Null
if (!(Test-Path -LiteralPath $storagePath)) {
    [System.IO.File]::WriteAllText($storagePath, ($storage+[Environment]::NewLine), $utf8)
}
if ($currentLib -eq $oldLib) {
    [System.IO.File]::WriteAllText($libPath, ($lib+[Environment]::NewLine), $utf8)
}
Write-Host 'RENDER STORAGE READY'
Write-Host 'Only the isolated render datapack was updated. No map, database or other stack changes.'
