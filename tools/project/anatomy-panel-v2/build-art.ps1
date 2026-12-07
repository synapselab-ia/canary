# Deterministic transparent anatomy pieces. Original vector geometry; no external art assets.
param([Parameter(Mandatory=$true)][string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$shapes = @'
[["head","head",54,2,46,48,[[13,2],[32,2],[42,12],[43,26],[35,41],[24,46],[12,41],[4,26],[4,13]],[[12,16,20,18],[26,18,34,16],[17,34,29,34]]],["chest","chest",40,52,74,57,[[16,1],[30,6],[44,6],[58,1],[71,11],[65,34],[55,54],[19,54],[9,34],[3,11]],[[37,12,37,46],[12,18,31,25],[43,25,62,18],[19,42,32,38],[42,38,55,42]]],["abdomen","abdomen",54,110,46,45,[[4,1],[42,1],[39,19],[44,31],[31,43],[15,43],[2,31],[7,19]],[[23,5,23,29],[10,12,36,12],[11,22,35,22]]],["armL","arms",14,53,25,83,[[19,1],[24,12],[21,35],[16,45],[17,57],[9,81],[1,77],[4,53],[5,39],[5,16]],[[14,12,11,36],[11,48,7,68]]],["armR","arms",115,53,25,83,[[6,1],[1,12],[4,35],[9,45],[8,57],[16,81],[24,77],[21,53],[20,39],[20,16]],[[11,12,14,36],[14,48,18,68]]],["handL","hands",10,137,23,29,[[7,1],[18,2],[22,11],[17,15],[16,25],[10,27],[3,23],[1,13]],[[8,13,8,22],[13,13,13,23]]],["handR","hands",121,137,23,29,[[16,1],[5,2],[1,11],[6,15],[7,25],[13,27],[20,23],[22,13]],[[15,13,15,22],[10,13,10,23]]],["legL","legs",49,156,27,77,[[3,1],[24,5],[23,25],[19,42],[17,73],[3,75],[1,54],[4,35]],[[12,9,13,30],[8,43,10,66],[3,38,18,38]]],["legR","legs",78,156,27,77,[[24,1],[3,5],[4,25],[8,42],[10,73],[24,75],[26,54],[23,35]],[[15,9,14,30],[19,43,17,66],[9,38,24,38]]],["footL","feet",37,234,39,19,[[15,1],[33,1],[38,12],[31,17],[2,17],[1,10]],[[9,11,28,11]]],["footR","feet",78,234,39,19,[[24,1],[6,1],[1,12],[8,17],[37,17],[38,10]],[[11,11,30,11]]]]
'@ | ConvertFrom-Json
foreach ($shape in $shapes) {
    $name = [string]$shape[0]
    $w = [int]$shape[4]; $h = [int]$shape[5]
    $scale = 2
    $bmp = New-Object Drawing.Bitmap ($w*$scale),($h*$scale),([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $path = New-Object Drawing.Drawing2D.GraphicsPath
    $brush = $null; $outline = $null; $line = $null
    try {
        $g.Clear([Drawing.Color]::Transparent)
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.ScaleTransform($scale,$scale)
        [Drawing.PointF[]]$pts = @($shape[6] | ForEach-Object { New-Object Drawing.PointF ([single]$_[0]),([single]$_[1]) })
        $path.AddPolygon($pts)
        $brush = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.RectangleF 0,0,$w,$h),([Drawing.Color]::FromArgb(255,222,226,229)),([Drawing.Color]::FromArgb(255,67,79,86)),([Drawing.Drawing2D.LinearGradientMode]::ForwardDiagonal)
        $outline = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(255,238,242,244)),([single]0.85)
        $line = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(190,51,65,72)),([single]1.15)
        $g.FillPath($brush,$path)
        $g.DrawPath($outline,$path)
        foreach ($seg in $shape[7]) { $g.DrawLine($line,[single]$seg[0],[single]$seg[1],[single]$seg[2],[single]$seg[3]) }
        $bmp.Save((Join-Path $OutputDirectory ($name+'.png')),[Drawing.Imaging.ImageFormat]::Png)
    } finally {
        if ($line) { $line.Dispose() }; if ($outline) { $outline.Dispose() }; if ($brush) { $brush.Dispose() }
        $path.Dispose(); $g.Dispose(); $bmp.Dispose()
    }
}
# The button has its own icon (20x20), derived from original head artwork.
$src = [Drawing.Image]::FromFile((Join-Path $OutputDirectory 'head.png'))
$icon = New-Object Drawing.Bitmap 20,20
$g = [Drawing.Graphics]::FromImage($icon)
try { $g.Clear([Drawing.Color]::Transparent); $g.DrawImage($src,2,0,16,20); $icon.Save((Join-Path $OutputDirectory 'icon.png'),[Drawing.Imaging.ImageFormat]::Png) }
finally { $g.Dispose(); $icon.Dispose(); $src.Dispose() }
