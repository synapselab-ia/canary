param(
    [string]$Catalog = 'C:\MMORPG\art-lab\catalog',
    [string]$IndexRoot = 'C:\MMORPG\art-lab\index',
    [string]$OutputRoot = 'C:\MMORPG\art-lab\previews',
    [ValidateSet('item','outfit','effect','missile')]
    [string]$Category = 'item',
    [string[]]$Flag = @(),
    [long]$MinId = 0,
    [long]$MaxId = 4294967295,
    [long[]]$Id = @(),
    [ValidateRange(1,2147483647)][int]$Page = 1,
    [ValidateRange(1,64)][int]$PageSize = 48
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
if ($MinId -gt $MaxId) { throw 'MinId exceeds MaxId.' }
$root = (Resolve-Path -LiteralPath $Catalog).Path.TrimEnd('\') + '\'
$run = Get-ChildItem -LiteralPath $IndexRoot -Directory |
    Where-Object { (Test-Path -LiteralPath (Join-Path $_.FullName 'summary.json')) -and (Test-Path -LiteralPath (Join-Path $_.FullName 'objects.jsonl')) } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($null -eq $run) { throw 'No completed index found.' }
$summary = Get-Content -LiteralPath (Join-Path $run.FullName 'summary.json') -Raw | ConvertFrom-Json
if ($summary.errors -ne 0 -or $summary.indexed -ne $summary.files) { throw 'Latest index contains errors or is incomplete.' }
$matches = @(Get-Content -LiteralPath (Join-Path $run.FullName 'objects.jsonl') -Encoding UTF8 | ForEach-Object {
    $o = $_ | ConvertFrom-Json
    if ($o.category -eq $Category -and $o.id -ge $MinId -and $o.id -le $MaxId -and ($Id.Count -eq 0 -or $o.id -in $Id)) {
        $valid = $true
        foreach ($f in $Flag) {
            if ($null -eq $o.flags -or $null -eq $o.flags.PSObject.Properties[$f] -or $o.flags.$f -ne $true) { $valid = $false; break }
        }
        if ($valid) { $o }
    }
} | Sort-Object { [long]$_.id })
if ($matches.Count -eq 0) { throw 'No objects match the query.' }
$pages = [int][Math]::Ceiling($matches.Count / [double]$PageSize)
if ($Page -gt $pages) { throw "Page outside range 1-$pages." }
$selected = @($matches | Select-Object -Skip (($Page - 1) * $PageSize) -First $PageSize)
$cols = 8
$cellW = 152
$cellH = 150
$rows = [int][Math]::Ceiling($selected.Count / [double]$cols)
$header = 48
$bitmap = [System.Drawing.Bitmap]::new($cols * $cellW, $header + $rows * $cellH)
$graphics = $null
$font = $null
$titleFont = $null
$bg = $null
$ink = $null
$muted = $null
$errorInk = $null
$failures = 0
$report = @()
try {
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([System.Drawing.Color]::FromArgb(25,28,32))
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
    $font = [System.Drawing.Font]::new('Segoe UI',9)
    $titleFont = [System.Drawing.Font]::new('Segoe UI',13)
    $bg = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(53,56,61))
    $ink = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::White)
    $muted = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::LightGray)
    $errorInk = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::Salmon)
    $graphics.DrawString("Asset Explorer | $Category | page $Page / $pages | $($matches.Count) matches", $titleFont, $ink, [single]10, [single]10)
    for ($i = 0; $i -lt $selected.Count; $i++) {
        $o = $selected[$i]
        $x = ($i % $cols) * $cellW
        $y = $header + [int][Math]::Floor($i / $cols) * $cellH
        $graphics.FillRectangle($bg, [int]($x + 4), [int]($y + 2), [int]($cellW - 8), 112)
        $graphics.DrawString("$($o.category) #$($o.id)", $font, $ink, [single]($x + 7), [single]($y + 116))
        $zip = $null
        $stream = $null
        $image = $null
        try {
            $path = [System.IO.Path]::GetFullPath((Join-Path $root ([string]$o.relativePath)))
            if (!$path.StartsWith($root,[System.StringComparison]::OrdinalIgnoreCase)) { throw 'Archive path outside catalog.' }
            $zip = [System.IO.Compression.ZipFile]::OpenRead($path)
            $g = @($o.frameGroups)[0]
            $entry = $zip.GetEntry([string]$g.sheet)
            if ($null -eq $entry -or $entry.Length -gt 67108864) { throw 'Missing or oversized PNG.' }
            $stream = $entry.Open()
            $memory = [System.IO.MemoryStream]::new()
            try {
                $stream.CopyTo($memory)
                $memory.Position = 0
                $image = [System.Drawing.Image]::FromStream($memory, $false, $true)
                try {
                    $w = [int]$g.width * [int]$o.spriteSize
                    $h = [int]$g.height * [int]$o.spriteSize
                    $expectedW = $w * [int]$g.patternX * [int]$g.patternZ * [int]$g.layers
                    $expectedH = $h * [int]$g.patternY * [int]$g.frames
                    if ($image.Width -ne $expectedW -or $image.Height -ne $expectedH) { throw 'PNG dimensions do not match indexed layout.' }
                    $mode = 'first'
                    $sw = $w; $sh = $h
                    if ($o.category -eq 'item' -and $o.flags.ground -eq $true -and $g.layers -eq 1 -and $g.patternZ -eq 1) {
                        $sw = $w * [int]$g.patternX
                        $sh = $h * [int]$g.patternY
                        $mode = 'ground'
                    }
                    $scale = [Math]::Min(128.0 / $sw, 104.0 / $sh)
                    if ($scale -ge 1) { $scale = [Math]::Floor($scale) }
                    $dw = [Math]::Max(1,[int][Math]::Floor($sw * $scale))
                    $dh = [Math]::Max(1,[int][Math]::Floor($sh * $scale))
                    $dest = [System.Drawing.Rectangle]::new([int]($x + ($cellW-$dw)/2), [int]($y + 6 + (104-$dh)/2), $dw, $dh)
                    $graphics.DrawImage($image, $dest, 0, 0, $sw, $sh, [System.Drawing.GraphicsUnit]::Pixel)
                    $graphics.DrawString(("{0}x{1} | {2}" -f $sw,$sh,$mode), $font, $muted, [single]($x+7), [single]($y+131))
                    $report += [pscustomobject]@{id=$o.id; category=$o.category; mode=$mode; error=$null}
                } finally {
                    if ($null -ne $image) { $image.Dispose(); $image = $null }
                }
            } finally { $memory.Dispose() }
        } catch {
            $failures++
            $graphics.DrawString('Preview error', $font, $errorInk, [single]($x+7), [single]($y+40))
            $report += [pscustomobject]@{id=$o.id; category=$o.category; mode=$null; error=$_.Exception.Message}
        } finally {
            if ($null -ne $stream) { $stream.Dispose() }
            if ($null -ne $zip) { $zip.Dispose() }
        }
    }
    New-Item -ItemType Directory -Path $OutputRoot -Force | Out-Null
    $name = "preview-$Category-p$Page-" + [guid]::NewGuid().ToString('N').Substring(0,8)
    $png = Join-Path $OutputRoot ($name + '.png')
    $bitmap.Save($png,[System.Drawing.Imaging.ImageFormat]::Png)
    $report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $OutputRoot ($name + '.json')) -Encoding UTF8
    Write-Host "Matches: $($matches.Count) | Page: $Page/$pages | Drawn: $($selected.Count - $failures) | Errors: $failures"
    Write-Host "PNG: $png"
    if ($failures -gt 0) { Write-Warning 'Inspect matching JSON for preview errors.' }
} finally {
    foreach ($obj in @($errorInk,$muted,$ink,$bg,$titleFont,$font,$graphics,$bitmap)) {
        if ($null -ne $obj) { $obj.Dispose() }
    }
}
