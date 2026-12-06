param([ValidateRange(1,65535)][int]$Port = 47800)
$ErrorActionPreference = 'Stop'
$lab = 'C:\MMORPG\art-lab'
$uri = "http://127.0.0.1:$Port/mcp"
$headers = @{Accept='application/json, text/event-stream'}
$script:seq = 0
function Rpc([string]$Method, $Params, [switch]$Notification) {
    $body = @{jsonrpc='2.0';method=$Method;params=$Params}
    if (!$Notification) { $script:seq++; $body.id = $script:seq }
    $response = Invoke-WebRequest -UseBasicParsing -Uri $uri -Method Post -Headers $headers -ContentType 'application/json' -Body ($body | ConvertTo-Json -Depth 30 -Compress) -TimeoutSec 180
    if ($Notification) { return }
    if ($response.Headers['Mcp-Session-Id']) { $headers['Mcp-Session-Id'] = [string]$response.Headers['Mcp-Session-Id'] }
    $message = $response.Content | ConvertFrom-Json
    if ($message.error) { throw ("RPC {0}: {1}" -f $Method,$message.error.message) }
    if ($null -eq $message.result) { throw "No response result: $Method" }
    $message.result
}
function Tool([string]$Name, $Arguments) {
    $r = Rpc 'tools/call' @{name=$Name;arguments=$Arguments}
    if ($r.isError) { throw ("Tool {0}: {1}" -f $Name,($r.content.text -join '; ')) }
    return $r
}
function Get-McpResultData($Result) {
    if ($null -ne $Result.structuredContent) { return $Result.structuredContent }
    $t = @($Result.content | Where-Object type -eq 'text')
    if ($t.Count -ne 1) { throw 'Expected JSON tool response.' }
    return ($t[0].text | ConvertFrom-Json)
}
$init = Rpc 'initialize' @{protocolVersion='2025-06-18';capabilities=@{};clientInfo=@{name='city-v2';version='1.0'}}
$headers['MCP-Protocol-Version'] = [string]$init.protocolVersion
Rpc 'notifications/initialized' @{} -Notification
$available = @( (Rpc 'tools/list' @{}).tools | ForEach-Object name )
foreach ($n in @('get_status','new_map','draw_batch','render_area','show_in_editor','save_town','set_map_properties','save_map','get_map_info')) {
    if ($n -notin $available) { throw "Required tool unavailable: $n" }
}
$s = Get-McpResultData (Tool 'get_status' @{})
$clientRoot = Join-Path $lab 'things\1511'
$brushPath = Join-Path $lab 'brushes-rme-test.json'
if (!$s.client -or !([string]$s.client).StartsWith(($clientRoot+'\'),[StringComparison]::OrdinalIgnoreCase) -and $s.client -ne $clientRoot) { throw "Wrong client: $($s.client). Open the isolated art-lab 1511 assets." }
if (!$s.itemData -or $s.itemData.materials -ne $brushPath -or $s.itemData.brushes -ne 2148 -or $s.itemData.otbPath) { throw 'Expected isolated brush file, 2148 brushes and client IDs without OTB.' }
if (@($s.maps | Where-Object { $null -ne $_ }).Count -ne 0) { throw 'Close every map before starting. Do not discard unsaved work.' }
$outDir = 'C:\MMORPG\mvp-city-v2'
if (Test-Path -LiteralPath $outDir) { throw 'City v2 workspace exists. Inspect rather than overwrite.' }
$m = Get-Content -LiteralPath $brushPath -Raw -Encoding UTF8 | ConvertFrom-Json
function Select-Brush([string]$Type,[string[]]$Candidates,[switch]$Optional) {
    foreach ($name in $Candidates) {
        if (@($m.brushes | Where-Object { $_.type -eq $Type -and $_.name -eq $name }).Count -eq 1) { return $name }
    }
    if (!$Optional) { throw "No compatible $Type brush: $($Candidates -join ', ')" }
    return $null
}
$grass = Select-Brush ground @('grass (dark)')
$meadow = Select-Brush ground @('grass')
$dirt = Select-Brush ground @('dirt')
$sand = Select-Brush ground @('light dirt')
$water = Select-Brush ground @('clear water')
$paving = Select-Brush ground @('grassy cobblestone')
$stoneFloor = Select-Brush ground @('drab tiled stone floor')
$woodFloor = Select-Brush ground @('wooden floor','wooden plank floor','wood floor','drab tiled stone floor')
$fineFloor = Select-Brush ground @('marble floor','white marble floor','polished stone floor','drab tiled stone floor')
$stoneWall = Select-Brush wall @('stone wall')
$timber = Select-Brush wall @('wooden wall','timber wall','wood wall','stone wall')
$brick = Select-Brush wall @('brick wall','red brick wall','stone wall')
$tree = Select-Brush doodad @('green trees')
$tree2 = Select-Brush doodad @('alternate trees','green trees')
$birch = Select-Brush doodad @('birch trees','green trees')
$tufts = Select-Brush doodad @('grass tufts')
$rocks = Select-Brush doodad @('mossy rocks (small)')
$flowers = Select-Brush doodad @('flowers (white)')
$bench = Select-Brush doodad @('bench')
$torch = Select-Brush doodad @('wall torch - lit')
$lilies = Select-Brush doodad @('lilypads')
$crate = Select-Brush doodad @('crate','wooden crate','crates','boxes') -Optional
$barrel = Select-Brush doodad @('barrel','barrels') -Optional
$table = Select-Brush table @('wooden table','table','wood table') -Optional
$carpet = Select-Brush carpet @('red carpet','blue carpet','carpet (red)') -Optional
$fountain = Select-Brush doodad @('fountain','stone fountain','water fountain') -Optional
$hedge = Select-Brush doodad @('hedge','small hedge','bushes','bush') -Optional
function P([int]$x,[int]$y) { @{x=$x;y=$y;z=7} }
function New-CityRect([int]$x1,[int]$y1,[int]$x2,[int]$y2) { @{x1=$x1;y1=$y1;x2=$x2;y2=$y2} }
function Rect([string]$kind,[string]$name,$r) {
    @{kind=$kind;name=$name;rect=@{from=(P $r.x1 $r.y1);to=(P $r.x2 $r.y2)}}
}
function Poly([string]$name,[object[]]$coords) {
    @{kind='ground';name=$name;polygon=@(foreach ($c in $coords) { P $c[0] $c[1] })}
}
function Flag($r) { @{kind='flag';flag='pz';rect=@{from=(P $r.x1 $r.y1);to=(P $r.x2 $r.y2)}} }
function Doodad([string]$name,[object[]]$coords) {
    if ($name -and $coords.Count -gt 0) { @{kind='doodad';name=$name;points=@(foreach ($c in $coords) { P $c[0] $c[1] })} }
}
function Lot([string]$name,[string]$floor,[string]$wall,[string]$side,[int]$ex,[int]$ey,[object[]]$rooms) {
    @{name=$name;floor=$floor;wall=$wall;side=$side;entry=@{x=$ex;y=$ey;z=7};rooms=$rooms}
}
# A deliberately authored asymmetric plan. Rectangular components form irregular connected footprints.
$lots = @(
    (Lot 'Temple of the Crossing' $fineFloor $stoneWall S 147 46 @((New-CityRect 139 28 155 46),(New-CityRect 143 23 151 27),(New-CityRect 136 34 138 41),(New-CityRect 156 34 158 41)))
    (Lot 'Council hall' $stoneFloor $stoneWall S 118 44 @((New-CityRect 108 27 127 44),(New-CityRect 112 23 123 26)))
    (Lot 'Bank' $fineFloor $brick S 116 59 @((New-CityRect 108 54 124 59)))
    (Lot 'Depot' $stoneFloor $stoneWall N 150 86 @((New-CityRect 142 86 157 96),(New-CityRect 148 97 157 99)))
    (Lot 'The River Lantern Inn' $woodFloor $timber E 124 80 @((New-CityRect 107 73 124 82),(New-CityRect 107 83 117 92)))
    (Lot 'Armorer' $stoneFloor $brick E 116 109 @((New-CityRect 105 104 116 113)))
    (Lot 'Apothecary' $woodFloor $timber W 143 109 @((New-CityRect 143 104 155 114),(New-CityRect 148 115 155 118)))
    (Lot 'Provisioner' $woodFloor $timber S 118 121 @((New-CityRect 112 115 124 121)))
    (Lot 'Guild hall' $fineFloor $stoneWall N 147 135 @((New-CityRect 138 135 155 152),(New-CityRect 143 153 151 155)))
    (Lot 'Training hall' $stoneFloor $stoneWall N 116 135 @((New-CityRect 104 135 127 145),(New-CityRect 104 146 114 152)))
    (Lot 'East gate watch' $stoneFloor $stoneWall W 166 53 @((New-CityRect 166 49 175 57)))
    (Lot 'North gate watch' $stoneFloor $stoneWall E 126 18 @((New-CityRect 119 15 126 21)))
    (Lot 'South gate watch' $stoneFloor $stoneWall E 127 163 @((New-CityRect 119 160 127 166)))
    (Lot 'East home 1' $woodFloor $timber W 166 77 @((New-CityRect 166 72 174 82)))
    (Lot 'East home 2' $woodFloor $brick W 166 91 @((New-CityRect 166 86 175 96)))
    (Lot 'East home 3' $woodFloor $timber W 166 108 @((New-CityRect 166 103 174 113)))
    (Lot 'East home 4' $woodFloor $brick W 166 119 @((New-CityRect 166 115 175 123)))
    (Lot 'East home 5' $woodFloor $timber W 166 141 @((New-CityRect 166 135 174 147)))
    (Lot 'East home 6' $woodFloor $timber W 166 154 @((New-CityRect 166 150 175 158)))
    (Lot 'Riverside smithy' $stoneFloor $brick W 37 87 @((New-CityRect 37 80 49 94),(New-CityRect 42 95 49 99)))
    (Lot 'North warehouse' $woodFloor $timber W 38 49 @((New-CityRect 38 44 52 55)))
    (Lot 'South warehouse' $woodFloor $timber W 38 113 @((New-CityRect 38 105 51 119)))
    (Lot 'Fishing lodge' $woodFloor $timber W 38 139 @((New-CityRect 38 133 50 145)))
    (Lot 'Boatwright' $woodFloor $timber W 38 155 @((New-CityRect 38 149 52 161)))
    (Lot 'West home 1' $woodFloor $timber E 25 36 @((New-CityRect 15 30 25 41)))
    (Lot 'West home 2' $woodFloor $brick E 25 49 @((New-CityRect 17 45 25 55)))
    (Lot 'West home 3' $woodFloor $timber E 25 76 @((New-CityRect 14 70 25 82)))
    (Lot 'West home 4' $woodFloor $timber E 25 91 @((New-CityRect 15 85 25 97)))
    (Lot 'West home 5' $woodFloor $brick E 25 110 @((New-CityRect 13 103 25 116)))
    (Lot 'Farmstead' $woodFloor $timber E 25 160 @((New-CityRect 13 155 25 166)))
)
# Precompute footprint boundaries and 3-tile openings. No locked doors or shared walls.
$occupied = @{}
$plans = @(
    foreach ($lot in $lots) {
        $cells = @{}
        foreach ($room in $lot.rooms) {
            for ($y=$room.y1;$y -le $room.y2;$y++) {
                for ($x=$room.x1;$x -le $room.x2;$x++) {
                    $key = "$x,$y"
                    if ($occupied.ContainsKey($key) -and $occupied[$key] -ne $lot.name) { throw "Overlapping lots: $key" }
                    $occupied[$key]=$lot.name
                    $cells[$key]=P $x $y
                }
            }
        }
        $wallPoints = @()
        $openCount=0
        foreach ($key in @($cells.Keys | Sort-Object)) {
            $pt=$cells[$key]; $x=[int]$pt.x; $y=[int]$pt.y
            if ($cells.ContainsKey("$($x-1),$y") -and $cells.ContainsKey("$($x+1),$y") -and $cells.ContainsKey("$x,$($y-1)") -and $cells.ContainsKey("$x,$($y+1)")) { continue }
            $entry = if ($lot.side -in @('N','S')) { $y -eq $lot.entry.y -and [Math]::Abs($x-$lot.entry.x) -le 1 } else { $x -eq $lot.entry.x -and [Math]::Abs($y-$lot.entry.y) -le 1 }
            if ($entry) { $openCount++; continue }
            $wallPoints += $pt
        }
        if ($openCount -ne 3) { throw "Entrance is not exactly 3 boundary tiles: $($lot.name) ($openCount)" }
        @{lot=$lot;walls=$wallPoints}
    }
)
$new = Get-McpResultData (Tool 'new_map' @{width=192;height=192;itemIds='client';separateSpawns=$true;description='MVP City 002 - River Crossing'})
$id=[int]$new.id
if ($id -le 0 -or $new.itemIds -ne 'client') { throw 'Could not verify new client-ID map.' }
function Paint([string]$label,[object[]]$ops) {
    Write-Host "Drawing: $label ($($ops.Count) operations)"
    for ($i=0;$i -lt $ops.Count;$i+=35) {
        $last=[Math]::Min($ops.Count-1,$i+34)
        $null=Tool 'draw_batch' @{mapId=$id;operations=@($ops[$i..$last])}
    }
}
function Preview([string]$name,[int]$x,[int]$y,[int]$w,[int]$h,[int]$pixels) {
    try {
        $r=Tool 'render_area' @{mapId=$id;x=$x;y=$y;z=7;width=$w;height=$h;grid=$false;maxPixels=$pixels}
        $img=@($r.content | Where-Object { $_.type -eq 'image' -and $_.mimeType -eq 'image/png' })
        if ($img.Count -eq 1) { [System.IO.File]::WriteAllBytes((Join-Path $outDir ($name+'.png')),[Convert]::FromBase64String($img[0].data)) }
        else { Write-Warning "No PNG returned for $name" }
    } catch { Write-Warning "Preview $name failed; saved map remains available: $_" }
}
try {
    # Separate base chunks bound each editor operation.
    for ($y=8;$y -le 183;$y+=44) {
        for ($x=8;$x -le 183;$x+=44) {
            Paint "terrain $x,$y" @((Rect ground $grass (New-CityRect $x $y ([Math]::Min(183,$x+43)) ([Math]::Min(183,$y+43)))))
        }
    }
    Paint 'meadows and winding river' @(
        (Poly $meadow @(@(9,9),@(41,9),@(46,20),@(39,31),@(22,27),@(9,36)))
        (Poly $meadow @(@(9,118),@(27,121),@(45,131),@(47,158),@(34,183),@(9,183)))
        (Poly $meadow @(@(95,9),@(118,10),@(114,22),@(96,33),@(91,22)))
        (Poly $meadow @(@(145,166),@(182,159),@(182,183),@(137,183)))
        (Poly $sand @(@(53,8),@(82,8),@(87,27),@(91,45),@(80,68),@(78,88),@(91,109),@(92,129),@(83,149),@(88,167),@(92,183),@(64,183),@(59,166),@(55,150),@(61,131),@(64,112),@(51,90),@(52,72),@(65,48),@(60,29)))
        (Poly $water @(@(56,8),@(79,8),@(84,27),@(88,45),@(77,68),@(75,88),@(88,109),@(89,129),@(80,149),@(85,167),@(89,183),@(67,183),@(62,166),@(58,150),@(64,131),@(67,112),@(54,90),@(55,72),@(68,48),@(63,29)))
        (Poly $water @(@(99,12),@(106,12),@(109,17),@(106,23),@(100,22),@(97,17)))
    )
    Paint 'roads plazas and crossings' @(
        (Rect ground $dirt (New-CityRect 8 62 54 66)); (Rect ground $dirt (New-CityRect 8 126 63 130))
        (Rect ground $dirt (New-CityRect 29 18 33 171)); (Rect ground $dirt (New-CityRect 34 58 51 61))
        (Rect ground $dirt (New-CityRect 34 131 51 134)); (Rect ground $dirt (New-CityRect 34 162 51 165))
        (Rect ground $paving (New-CityRect 94 48 98 158)); (Rect ground $paving (New-CityRect 133 8 137 183))
        (Rect ground $paving (New-CityRect 160 32 164 165))
        (Rect ground $paving (New-CityRect 89 62 183 66)); (Rect ground $paving (New-CityRect 90 126 183 130))
        (Rect ground $paving (New-CityRect 97 49 164 53)); (Rect ground $paving (New-CityRect 98 82 138 85))
        (Rect ground $paving (New-CityRect 98 98 164 101)); (Rect ground $paving (New-CityRect 98 155 164 159))
        (Poly $stoneFloor @(@(126,57),@(145,57),@(152,62),@(152,78),@(147,84),@(130,84),@(124,77),@(124,63)))
        (Poly $paving @(@(100,102),@(104,102),@(104,114),@(111,114),@(111,124),@(100,124)))
        (Rect ground $woodFloor (New-CityRect 50 62 98 66)); (Rect ground $woodFloor (New-CityRect 52 126 98 130))
        (Rect ground $woodFloor (New-CityRect 52 46 60 49)); (Rect ground $woodFloor (New-CityRect 52 108 66 111))
        (Rect ground $woodFloor (New-CityRect 51 136 65 139)); (Rect ground $woodFloor (New-CityRect 52 153 62 156))
        (Rect ground $paving (New-CityRect 145 46 149 49)); (Rect ground $paving (New-CityRect 116 44 120 49))
        (Rect ground $paving (New-CityRect 124 78 132 82)); (Rect ground $paving (New-CityRect 143 82 153 86))
        (Rect ground $paving (New-CityRect 115 130 119 135)); (Rect ground $paving (New-CityRect 145 130 149 135))
        (Rect ground $paving (New-CityRect 117 121 121 126))
    )
    $farmOps=@(for ($x=12;$x -le 24;$x+=4) { Rect ground $dirt (New-CityRect $x 137 ($x+1) 150) })
    Paint 'farmland' $farmOps
    # Open market stalls, set back from the thoroughfare; narrow alleys separate their footprints.
    $stallPlots=@((New-CityRect 118 104 122 107),(New-CityRect 126 104 130 107),(New-CityRect 126 113 130 116),(New-CityRect 119 109 122 112))
    Paint 'market courtyard and stalls' @(
        (Rect ground $paving (New-CityRect 117 102 132 114))
        (Rect ground $paving (New-CityRect 125 115 132 123))
        foreach ($stall in $stallPlots) { Rect ground $woodFloor $stall }
    )
    Paint 'market stall backs' @(
        foreach ($stall in $stallPlots) {
            @{kind='wall';name=$timber;points=@(for ($x=$stall.x1;$x -le $stall.x2;$x++) { P $x $stall.y1 })}
        }
    )
    Paint 'riverside green' @(
        (Poly $meadow @(@(36,20),@(47,20),@(50,24),@(49,36),@(44,41),@(35,40)))
        (Rect ground $paving (New-CityRect 35 29 44 31))
        (Rect ground $sand (New-CityRect 43 25 45 36))
        (Poly $meadow @(@(141,160),@(155,160),@(158,162),@(158,165),@(140,165)))
    )
    # Outer wall is stepped; gates remain open at the two bridges and cardinal streets.
    $fort=@()
    for ($x=109;$x -le 172;$x++) { if ($x -lt 132 -or $x -gt 138) { $fort += P $x 12 } }
    for ($x=90;$x -le 109;$x++) { $fort += P $x 26 }
    for ($y=13;$y -le 25;$y++) { $fort += P 109 $y }
    for ($y=13;$y -le 31;$y++) { $fort += P 172 $y }
    for ($x=173;$x -le 178;$x++) { $fort += P $x 31 }
    for ($y=32;$y -le 166;$y++) { if (($y -lt 61 -or $y -gt 67) -and ($y -lt 125 -or $y -gt 131)) { $fort += P 178 $y } }
    for ($y=27;$y -le 165;$y++) { if (($y -lt 61 -or $y -gt 67) -and ($y -lt 125 -or $y -gt 131)) { $fort += P 90 $y } }
    for ($x=90;$x -le 178;$x++) { if ($x -lt 132 -or $x -gt 138) { $fort += P $x 166 } }
    # Remove potential overlap with a building. All lots remain independent.
    $fort=@($fort | Where-Object { !$occupied.ContainsKey("$($_.x),$($_.y)") })
    Paint 'city fortification' @(@{kind='wall';name=$stoneWall;points=$fort})
    $floors=@(foreach ($plan in $plans) { foreach ($room in $plan.lot.rooms) { Rect ground $plan.lot.floor $room } })
    Paint 'building floors' $floors
    Paint '30 building shells with open entries' @(foreach ($plan in $plans) { @{kind='wall';name=$plan.lot.wall;points=$plan.walls} })
    # Furnish public areas and interiors without blocking entrance centerlines or main streets.
    $detail=@(
        (Doodad $bench @(@(128,62),@(148,66),@(128,76),@(145,79),@(141,32),@(152,32),@(110,78),@(110,87),@(141,140),@(152,140)))
        (Doodad $torch @(@(145,23),@(149,23),@(113,23),@(122,23),@(140,135),@(153,135),@(105,135),@(126,135)))
        (Doodad $flowers @(@(129,60),@(145,60),@(129,79),@(145,82),@(138,48),@(156,48),@(109,46),@(126,46),@(14,132),@(22,133)))
        (Doodad $lilies @(@(61,18),@(76,22),@(76,46),@(61,81),@(73,105),@(75,145),@(77,174)))
        (Doodad $tree @(@(12,14),@(18,17),@(41,13),@(46,20),@(12,25),@(46,37),@(11,58),@(12,68),@(11,100),@(41,69),@(47,75),@(12,121),@(15,172),@(41,171),@(49,176),@(100,31),@(102,42),@(105,69),@(155,18),@(170,20),@(176,14),@(157,77),@(100,151),@(151,172),@(166,173),@(178,177)))
        (Doodad $tree2 @(@(24,14),@(38,19),@(47,29),@(14,19),@(18,123),@(45,165),@(99,35),@(103,28),@(158,21),@(169,25),@(103,164),@(154,174),@(176,170)))
        (Doodad $birch @(@(17,12),@(43,15),@(12,35),@(47,26),@(11,81),@(46,174),@(97,35),@(103,39),@(157,13),@(172,176)))
        (Doodad $rocks @(@(54,20),@(57,34),@(61,44),@(53,72),@(55,99),@(63,118),@(58,143),@(61,158),@(65,173),@(87,18),@(91,36),@(83,84),@(92,113),@(88,150)))
        (Doodad $tufts @(@(11,22),@(20,24),@(43,23),@(47,32),@(13,59),@(46,72),@(11,84),@(19,121),@(14,134),@(23,151),@(47,169),@(101,34),@(103,47),@(129,45),@(157,48),@(104,68),@(129,93),@(156,122),@(100,153),@(151,174),@(174,171)))
    )
    $detail+=Doodad $bench @(@(38,28),@(38,32),@(44,34),@(143,162),@(153,162))
    $detail+=Doodad $flowers @(@(36,25),@(39,25),@(42,26),@(46,32),@(45,38),@(142,161),@(154,161))
    if ($fountain) { $detail+=Doodad $fountain @(@(143,72),@(40,29)) }
    if ($hedge) { $detail+=Doodad $hedge @(@(36,22),@(40,22),@(46,22),@(47,37),@(37,38),@(141,164),@(155,164)) }
    if ($table) { $detail+=@{kind='table';name=$table;points=@((P 119 106),(P 121 106),(P 127 106),(P 129 106),(P 127 115),(P 129 115),(P 120 111))} }
    else { $detail+=Doodad $bench @(@(119,106),@(127,106),@(127,115),@(120,111)) }
    if ($crate) { $detail+=Doodad $crate @(@(40,46),@(49,46),@(49,52),@(40,107),@(48,107),@(48,117),@(145,88),@(155,88),@(155,94)) }
    if ($barrel) { $detail+=Doodad $barrel @(@(40,83),@(47,83),@(47,92),@(40,135),@(48,135),@(40,151),@(50,151),@(109,75),@(116,90)) }
    if ($table) { $detail+=@{kind='table';name=$table;points=@((P 110 76),(P 113 76),(P 110 85),(P 113 85),(P 110 106),(P 151 106),(P 151 107),(P 115 117))} }
    if ($carpet) { $detail+=Rect carpet $carpet (New-CityRect 145 28 149 39) }
    Paint 'furniture, gardens and vegetation' @($detail | Where-Object { $_ })
    Paint 'safe civic areas' @((Flag (New-CityRect 139 29 155 45)),(Flag (New-CityRect 126 62 150 81)),(Flag (New-CityRect 108 28 127 43)),(Flag (New-CityRect 143 87 156 95)))
    $null=Tool 'save_town' @{mapId=$id;id=1;name='River Crossing';temple=(P 147 42)}
    $null=Tool 'set_map_properties' @{mapId=$id;separateSpawns=$true;houseFile='river-house.xml';spawnFile='river-monster.xml';npcFile='river-npc.xml';zoneFile='river-zones.xml'}
    New-Item -ItemType Directory -Path $outDir | Out-Null
    $path=Join-Path $outDir 'river-crossing.otbm'
    $null=Tool 'save_map' @{mapId=$id;path=$path}
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw 'Expected OTBM missing.' }
    $lots | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $outDir 'districts.json') -Encoding UTF8
    $info=Tool 'get_map_info' @{mapId=$id}
    $info | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $outDir 'map-info.json') -Encoding UTF8
    Write-Host "CITY V2 EXPORTED: $path"
    Preview 'overview' 8 8 176 176 2048
    Preview 'civic-quarter' 104 21 60 64 1920
    Preview 'market-quarter' 96 81 70 51 2048
    Preview 'river-district' 22 40 78 65 2048
    Preview 'southern-quarter' 99 125 78 42 2048
    $null=Tool 'show_in_editor' @{mapId=$id;pos=(P 138 70)}
    Write-Host "Brushes: wood=$woodFloor; fine=$fineFloor; timber=$timber; brick=$brick; crate=$crate; barrel=$barrel; table=$table; carpet=$carpet"
    Write-Host 'Review the exported map and previews; no live server map has been modified.'
} catch {
    Write-Warning "City map $id may have partial edits. Inspect before retrying; do not discard desired work."
    throw
}
