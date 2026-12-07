# Original dorsal rat anatomy; transparent segmented PNGs. No Tibia sprite copied.
param([Parameter(Mandatory=$true)][string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$shapes = @'
[["ratHead","head",48,6,58,63,[[29,1],[36,5],[43,16],[54,19],[56,29],[48,38],[46,51],[38,61],[20,61],[12,51],[10,38],[2,29],[4,19],[15,16],[22,5]],[[29,3,29,13],[20,23,24,21],[34,21,38,23],[9,23,12,31],[49,23,46,31],[20,44,29,53],[38,44,29,53]]],["ratChest","chest",44,70,66,61,[[15,1],[51,1],[61,15],[64,35],[58,53],[48,59],[18,59],[8,53],[2,35],[5,15]],[[33,7,33,52],[15,16,29,21],[37,21,51,16],[12,29,29,34],[37,34,54,29],[16,43,29,46],[37,46,50,43]]],["ratBelly","abdomen",34,132,86,60,[[17,1],[69,1],[80,13],[84,29],[76,46],[62,57],[24,57],[10,46],[2,29],[6,13]],[[43,6,43,50],[19,15,37,20],[49,20,67,15],[16,32,35,39],[51,39,70,32]]],["ratForeR","rightforepaw",9,71,34,49,[[27,1],[32,8],[25,25],[16,30],[14,45],[9,47],[8,36],[4,45],[1,40],[5,27],[13,20],[18,7]],[[25,8,17,23],[13,30,9,38]]],["ratForeL","leftforepaw",111,71,34,49,[[7,1],[2,8],[9,25],[18,30],[20,45],[25,47],[26,36],[30,45],[33,40],[29,27],[21,20],[16,7]],[[9,8,17,23],[21,30,25,38]]],["ratHindR","righthindpaw",2,134,31,51,[[24,1],[29,9],[28,23],[19,29],[15,45],[8,49],[3,46],[7,37],[2,39],[1,33],[10,24],[13,9]],[[23,8,19,24],[13,30,8,43]]],["ratHindL","lefthindpaw",121,134,31,51,[[7,1],[2,9],[3,23],[12,29],[16,45],[23,49],[28,46],[24,37],[29,39],[30,33],[21,24],[18,9]],[[8,8,12,24],[18,30,23,43]]],["ratTail","tail",39,193,82,61,[[34,1],[44,1],[45,10],[53,17],[65,23],[75,33],[80,43],[78,50],[71,55],[59,59],[47,58],[40,54],[34,48],[38,49],[47,53],[57,53],[67,49],[73,43],[70,37],[60,30],[46,23],[36,14]],[[39,5,40,12],[49,20,53,24],[65,30,69,34],[74,44,71,47],[59,54,54,55]]]]
'@ | ConvertFrom-Json
foreach ($shape in $shapes) {
    $name = [string]$shape[0]
    $w = [int]$shape[4]; $h = [int]$shape[5]
    $scale = 2
    $bmp = [Drawing.Bitmap]::new(($w*$scale),($h*$scale),[Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $brush = $null; $outline = $null; $line = $null
    try {
        $g.Clear([Drawing.Color]::Transparent)
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.ScaleTransform($scale,$scale)
        [Drawing.PointF[]]$pts = @($shape[6] | ForEach-Object { [Drawing.PointF]::new([single]$_[0],[single]$_[1]) })
        $path.AddPolygon($pts)
        $brush = [Drawing.Drawing2D.LinearGradientBrush]::new([Drawing.RectangleF]::new(0,0,$w,$h),[Drawing.Color]::FromArgb(255,222,226,229),[Drawing.Color]::FromArgb(255,67,79,86),[Drawing.Drawing2D.LinearGradientMode]::ForwardDiagonal)
        $outline = [Drawing.Pen]::new([Drawing.Color]::FromArgb(255,238,242,244),[single]0.85)
        $line = [Drawing.Pen]::new([Drawing.Color]::FromArgb(190,51,65,72),[single]1.15)
        $g.FillPath($brush,$path)
        $g.DrawPath($outline,$path)
        foreach ($seg in $shape[7]) { $g.DrawLine($line,[single]$seg[0],[single]$seg[1],[single]$seg[2],[single]$seg[3]) }
        $bmp.Save((Join-Path $OutputDirectory ($name+'.png')),[Drawing.Imaging.ImageFormat]::Png)
    } finally {
        if ($line) { $line.Dispose() }; if ($outline) { $outline.Dispose() }; if ($brush) { $brush.Dispose() }
        $path.Dispose(); $g.Dispose(); $bmp.Dispose()
    }
}
