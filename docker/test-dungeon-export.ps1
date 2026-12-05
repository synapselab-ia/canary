# Read-only validation of the exact Dungeon 001 v2 export; Windows PowerShell 5.1+.
param([string]$Folder = 'C:\MMORPG\map-tests\dungeon-001-v2')
$ErrorActionPreference = 'Stop'
function Assert-Map($Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}
$base = 'dungeon-001'
$bytes = [IO.File]::ReadAllBytes((Join-Path $Folder "$base.otbm"))
Assert-Map ($bytes.Length -ge 24 -and $bytes.Length -lt 1000000 -and [Text.Encoding]::ASCII.GetString($bytes,0,4) -eq 'OTBM') 'Invalid OTBM signature or size.'
# FE starts a node, FF ends it, FD escapes the following byte.
$stack = New-Object 'System.Collections.Generic.List[object]'
$root = $null
for ($i=4; $i -lt $bytes.Length; $i++) {
    $b = $bytes[$i]
    if ($b -eq 254) {
        $node = @{ Data = (New-Object 'System.Collections.Generic.List[byte]'); Children = (New-Object 'System.Collections.Generic.List[object]') }
        if ($stack.Count) { $stack[$stack.Count-1].Children.Add($node) }
        else { Assert-Map ($null -eq $root) 'Multiple roots.'; $root = $node }
        $stack.Add($node)
    } elseif ($b -eq 255) {
        Assert-Map ($stack.Count -gt 0) 'Unexpected end node.'
        $stack.RemoveAt($stack.Count-1)
    } else {
        Assert-Map ($stack.Count -gt 0) 'Data outside node.'
        if ($b -eq 253) { $i++; Assert-Map ($i -lt $bytes.Length) 'Truncated escape.'; $b = $bytes[$i] }
        $stack[$stack.Count-1].Data.Add($b)
    }
}
Assert-Map ($null -ne $root -and $stack.Count -eq 0) 'Incomplete node tree.'
$h = $root.Data.ToArray()
Assert-Map ($h.Length -eq 17 -and $h[0] -eq 0) 'Invalid root header.'
$version = [BitConverter]::ToUInt32($h,1)
$width = [BitConverter]::ToUInt16($h,5)
$height = [BitConverter]::ToUInt16($h,7)
$major = [BitConverter]::ToUInt32($h,9)
Assert-Map ($version -eq 2 -and $major -ge 3 -and $width -eq 40032 -and $height -eq 40032) "Unexpected header: version=$version major=$major size=$width x $height."
Assert-Map ($root.Children.Count -eq 1) 'Expected exactly one map data node.'
$map = $root.Children[0]
$d = $map.Data.ToArray()
Assert-Map ($d[0] -eq 2) 'Invalid map data.'
$refs = @{}
for ($i=1; $i -lt $d.Length;) {
    $attr = [int]$d[$i]; $i++
    Assert-Map ($attr -in @(1,11,13,23)) "Unexpected map attribute: $attr"
    Assert-Map ($i+2 -le $d.Length) 'Truncated map attribute.'
    $len = [BitConverter]::ToUInt16($d,$i); $i += 2
    Assert-Map ($i+$len -le $d.Length) 'Truncated map string.'
    $value = [Text.Encoding]::UTF8.GetString($d,$i,$len); $i += $len
    if ($attr -ne 1) { Assert-Map (-not $refs.ContainsKey($attr)) 'Duplicate map reference.'; $refs[$attr]=$value }
}
Assert-Map ($refs[11] -eq "$base-monster.xml" -and $refs[13] -eq "$base-house.xml" -and $refs[23] -eq "$base-npc.xml") 'Wrong sidecar references.'
$expected = @{}
$sector = Join-Path (Split-Path -Parent $PSScriptRoot) 'maps/project/dungeon-001/sectors/1250_1250.sector'
foreach ($line in Get-Content -LiteralPath $sector) {
    if ($line -match '^(\d+) (\d+) 7 (\[pz\] )?416( 373)?$') {
        $expected["$($Matches[1]),$($Matches[2])"] = @{ Pz = [bool]$Matches[3]; Wall = [bool]$Matches[4] }
    }
}
Assert-Map ($expected.Count -eq 468) 'Unexpected source tile count.'
$seen = @{}; $walls=0; $pz=0
foreach ($area in $map.Children) {
    $a = $area.Data.ToArray()
    if ($a[0] -eq 12) { Assert-Map ($area.Children.Count -eq 0) 'Unexpected town records.'; continue }
    if ($a[0] -eq 15) { continue }
    Assert-Map ($a[0] -eq 4 -and $a.Length -eq 6 -and $a[5] -eq 7) 'Unexpected tile area.'
    $bx = [BitConverter]::ToUInt16($a,1); $by = [BitConverter]::ToUInt16($a,3)
    foreach ($tile in $area.Children) {
        $t = $tile.Data.ToArray()
        Assert-Map ($t.Length -ge 6 -and $t[0] -eq 5) 'Unexpected tile node.'
        $key = "$($bx+[int]$t[1]),$($by+[int]$t[2])"
        Assert-Map ($expected.ContainsKey($key) -and -not $seen.ContainsKey($key)) "Unexpected/duplicate tile: $key"
        $seen[$key] = $true
        $offset = 3; $safe = $false
        if ($t[$offset] -eq 3) {
            $flags = [BitConverter]::ToUInt32($t,$offset+1)
            Assert-Map ($flags -eq 1) "Unexpected tile flags: $key"
            $safe = $true; $offset += 5
        }
        Assert-Map ($t.Length -eq $offset+3 -and $t[$offset] -eq 9 -and [BitConverter]::ToUInt16($t,$offset+1) -eq 416) "Unexpected ground: $key"
        $wall = $tile.Children.Count -eq 1
        Assert-Map ($tile.Children.Count -le 1 -and $wall -eq $expected[$key].Wall -and $safe -eq $expected[$key].Pz) "Tile differs from source: $key"
        if ($wall) {
            $w = $tile.Children[0].Data.ToArray()
            Assert-Map ($w.Length -eq 3 -and $w[0] -eq 6 -and [BitConverter]::ToUInt16($w,1) -eq 373 -and $tile.Children[0].Children.Count -eq 0) "Unexpected wall: $key"
            $walls++
        }
        if ($safe) { $pz++ }
    }
}
Assert-Map ($seen.Count -eq 468 -and $walls -eq 132 -and $pz -eq 96) 'Tile counts differ.'
[xml]$mon = Get-Content -Raw -LiteralPath (Join-Path $Folder "$base-monster.xml")
$areas = @($mon.SelectNodes('/monsters/monster'))
Assert-Map ($areas.Count -eq 2) 'Expected two monster areas.'
$centers = @('40008,40015','40023,40016')
foreach ($area in $areas) {
    $center = "$($area.centerx),$($area.centery)"
    Assert-Map ($center -in $centers -and $area.centerz -eq '7' -and $area.radius -eq '2') "Unexpected spawn: $center"
    $creatures = @($area.SelectNodes('monster'))
    Assert-Map ($creatures.Count -eq 1 -and $creatures[0].name -eq 'Rat' -and $creatures[0].x -eq '0' -and $creatures[0].y -eq '0' -and $creatures[0].z -eq '7' -and $creatures[0].spawntime -eq '60') "Unexpected creature: $center"
    $centers = @($centers | Where-Object { $_ -ne $center })
}
Assert-Map ($centers.Count -eq 0) 'Missing spawn center.'
foreach ($suffix in @('house','npc')) {
    [xml]$xml = Get-Content -Raw -LiteralPath (Join-Path $Folder "$base-$suffix.xml")
    Assert-Map ($xml.DocumentElement.Name -eq ($suffix+'s') -and $xml.DocumentElement.SelectNodes('*').Count -eq 0) "Unexpected $suffix records."
}
Write-Host "OTBM OK | Version $version | Items major $major | Size $width x $height"
Write-Host "MAP OK | $($seen.Count) tiles | $walls walls | $pz PZ | 2 Rat spawns | no towns, houses or NPCs"
Write-Host 'EXPORT VALIDATED (read-only). No server files changed.'
