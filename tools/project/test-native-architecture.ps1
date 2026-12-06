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
$init = Rpc 'initialize' @{protocolVersion='2025-06-18';capabilities=@{};clientInfo=@{name='native-architecture';version='1.0'}}
$headers['MCP-Protocol-Version'] = [string]$init.protocolVersion
Rpc 'notifications/initialized' @{} -Notification
$available = @( (Rpc 'tools/list' @{}).tools | ForEach-Object name )
foreach ($n in @('get_status','new_map','draw_batch','render_area','show_in_editor','save_town','set_map_properties','save_map','get_map_info','validate_map','find_path','get_tile')) {
    if ($n -notin $available) { throw "Required tool unavailable: $n" }
}
$s = Get-McpResultData (Tool 'get_status' @{})
$clientRoot = Join-Path $lab 'things\1511'
$brushPath = Join-Path $lab 'brushes-rme-test.json'
if (!$s.client -or !([string]$s.client).StartsWith(($clientRoot+'\'),[StringComparison]::OrdinalIgnoreCase) -and $s.client -ne $clientRoot) { throw "Wrong client: $($s.client). Open the isolated art-lab 1511 assets." }
if (!$s.itemData -or $s.itemData.materials -ne $brushPath -or $s.itemData.brushes -ne 2148 -or $s.itemData.otbPath) { throw 'Expected isolated brush file, 2148 brushes and client IDs without OTB.' }
if (@($s.maps | Where-Object { $null -ne $_ }).Count -ne 0) { throw 'Close every map before starting. Do not discard unsaved work.' }
# A native-brush architectural pilot, never a live-world deployment.
$outDir='C:\MMORPG\native-architecture-001'
if (Test-Path -LiteralPath $outDir) { throw 'Pilot workspace already exists. Inspect rather than overwrite.' }
$m=Get-Content -LiteralPath $brushPath -Raw -Encoding UTF8 | ConvertFrom-Json
$required=[ordered]@{
    ground=@('grass (dark)','grass','dirt','light dirt','grassy cobblestone','drab tiled stone floor','white marble floor','wooden floor','clear water','flat roof','brick roof, up','brick roof, horizontal','brick roof, down')
    wall=@('stone wall','wooden wall','low stone wall')
    carpet=@('red carpet')
    table=@('stone altar','wooden counter','bookcase')
    doodad=@('bench','wall torch - lit','normal fountain - on','flowers (white)','green trees','alternate trees','mossy rocks (small)','grass tufts','lilypads','normal bed','wooden chair')
}
foreach ($kind in $required.Keys) {
    foreach ($name in $required[$kind]) {
        if (@($m.brushes | Where-Object {$_.type -eq $kind -and $_.name -eq $name}).Count -ne 1) {throw "Missing exact brush: $kind / $name"}
    }
}
function New-PilotPos([int]$x,[int]$y,[int]$z=7) { @{x=$x;y=$y;z=$z} }
function New-PilotRect([string]$kind,[string]$name,[int]$x1,[int]$y1,[int]$x2,[int]$y2,[int]$z=7) {
    @{kind=$kind;name=$name;rect=@{from=(New-PilotPos $x1 $y1 $z);to=(New-PilotPos $x2 $y2 $z)}}
}
function New-PilotPoly([string]$name,[object[]]$coords) {
    @{kind='ground';name=$name;polygon=@(foreach ($c in $coords) {New-PilotPos $c[0] $c[1]})}
}
function New-PilotDoodad([string]$name,[object[]]$coords) {
    @{kind='doodad';name=$name;points=@(foreach ($c in $coords) {New-PilotPos $c[0] $c[1]});variation=0}
}
function New-PilotDoor([string]$type,[object[]]$coords,[switch]$Open) {
    @{kind='door';doorType=$type;alt=[bool]$Open;points=@(foreach ($c in $coords) {New-PilotPos $c[0] $c[1]})}
}
$new=Get-McpResultData (Tool 'new_map' @{width=80;height=80;itemIds='client';separateSpawns=$true;description='Native architecture pilot 001'})
$id=[int]$new.id
if ($id -le 0 -or $new.itemIds -ne 'client') {throw 'Unexpected new map.'}
function Invoke-PilotDraw([string]$label,[object[]]$ops) {
    Write-Host "Drawing $label"
    $null=Tool 'draw_batch' @{mapId=$id;operations=$ops}
}
function Save-PilotPreview([string]$name,[int]$x,[int]$y,[int]$z,[int]$w,[int]$h,[int]$pixels) {
    $r=Tool 'render_area' @{mapId=$id;x=$x;y=$y;z=$z;width=$w;height=$h;grid=$false;maxPixels=$pixels}
    $img=@($r.content | Where-Object {$_.type -eq 'image' -and $_.mimeType -eq 'image/png'})
    if ($img.Count -ne 1) {throw "Preview missing: $name"}
    [IO.File]::WriteAllBytes((Join-Path $outDir ($name+'.png')),[Convert]::FromBase64String($img[0].data))
}
try {
    Invoke-PilotDraw 'terrain' @(
        (New-PilotRect ground 'grass (dark)' 4 4 39 39)
        (New-PilotRect ground 'grass (dark)' 40 4 75 39)
        (New-PilotRect ground 'grass (dark)' 4 40 39 75)
        (New-PilotRect ground 'grass (dark)' 40 40 75 75)
        (New-PilotPoly 'grass' @(@(5,6),@(19,5),@(25,12),@(23,23),@(12,25),@(5,21)))
        (New-PilotPoly 'grass' @(@(5,44),@(23,45),@(27,61),@(22,74),@(5,74)))
        (New-PilotPoly 'light dirt' @(@(5,27),@(13,23),@(22,29),@(25,39),@(17,47),@(5,45)))
        (New-PilotPoly 'clear water' @(@(6,29),@(13,26),@(20,31),@(22,38),@(15,44),@(6,42)))
        (New-PilotPoly 'grassy cobblestone' @(@(25,30),@(48,30),@(53,35),@(53,47),@(46,52),@(27,52),@(23,45),@(24,35)))
        (New-PilotRect ground 'grassy cobblestone' 34 4 38 31)
        (New-PilotRect ground 'grassy cobblestone' 34 51 38 75)
        (New-PilotRect ground 'dirt' 52 39 75 43)
        (New-PilotRect ground 'grassy cobblestone' 49 41 56 44)
        (New-PilotRect ground 'grassy cobblestone' 27 27 31 31)
        (New-PilotRect ground 'grassy cobblestone' 29 51 33 56)
    )
    # Native rectangular wall loops are built whole, not as arbitrary per-tile outlines.
    Invoke-PilotDraw 'floors' @(
        (New-PilotRect ground 'white marble floor' 20 10 32 27)
        (New-PilotRect ground 'wooden floor' 42 12 59 27)
        (New-PilotRect ground 'wooden floor' 56 33 69 48)
        (New-PilotRect ground 'drab tiled stone floor' 20 55 33 67)
    )
    Invoke-PilotDraw 'continuous walls' @(
        (New-PilotRect wall 'stone wall' 20 10 32 27)
        (New-PilotRect wall 'wooden wall' 42 12 59 27)
        (New-PilotRect wall 'wooden wall' 56 33 69 48)
        (New-PilotRect wall 'stone wall' 20 55 33 67)
    )
    # The same brush fits window and door orientation. Open state avoids the known locked variant.
    Invoke-PilotDraw 'doors and windows' @(
        (New-PilotDoor normal @(@(26,27),@(50,27),@(56,40),@(30,55)) -Open)
        (New-PilotDoor window @(@(23,10),@(29,10),@(20,15),@(32,15),@(45,12),@(55,12),@(42,17),@(59,18),@(60,33),@(65,33),@(69,41),@(23,55),@(20,60),@(33,60)))
    )
    # Connected carpet and counters: native joining algorithms choose all edges.
    Invoke-PilotDraw 'interiors' @(
        (New-PilotRect carpet 'red carpet' 25 15 27 23)
        (New-PilotRect table 'stone altar' 24 13 28 13)
        (New-PilotRect table 'wooden counter' 45 15 51 15)
        (New-PilotRect table 'bookcase' 44 13 48 13)
        (New-PilotRect table 'wooden counter' 59 36 65 36)
        (New-PilotRect table 'bookcase' 61 34 65 34)
        (New-PilotDoodad 'normal bed' @(@(23,58),@(27,58)))
        (New-PilotDoodad 'bench' @(@(22,17),@(30,17),@(22,22),@(30,22),@(45,21),@(55,21),@(22,64)))
        (New-PilotDoodad 'wooden chair' @(@(45,16),@(48,16),@(51,16),@(59,37),@(63,37),@(26,62)))
        (New-PilotDoodad 'wall torch - lit' @(@(24,10),@(28,10),@(48,12),@(53,12),@(61,33),@(64,33),@(27,55)))
    )
    Invoke-PilotDraw 'public space' @(
        (New-PilotDoodad 'normal fountain - on' @(@(40,40)))
        (New-PilotDoodad 'bench' @(@(27,38),@(46,38),@(30,48),@(46,48)))
        (New-PilotDoodad 'green trees' @(@(9,11),@(14,16),@(10,21),@(42,7),@(63,9),@(68,17),@(71,24),@(10,52),@(15,68),@(45,64),@(65,60),@(72,69)))
        (New-PilotDoodad 'alternate trees' @(@(12,8),@(67,10),@(72,17),@(9,63),@(48,70),@(67,65)))
        (New-PilotDoodad 'flowers (white)' @(@(21,29),@(31,29),@(39,33),@(44,45),@(24,53),@(48,56),@(55,30)))
        (New-PilotDoodad 'mossy rocks (small)' @(@(7,25),@(20,26),@(22,43),@(13,47),@(68,55)))
        (New-PilotDoodad 'grass tufts' @(@(10,24),@(23,25),@(21,46),@(13,53),@(46,59),@(66,52),@(72,61)))
        (New-PilotDoodad 'lilypads' @(@(10,32),@(16,35),@(13,41)))
    )
    # Native ground roof brushes on z6; their outer border rules run in the editor.
    # Flat civic roof and pitched variants are experiments to inspect at native resolution.
    Invoke-PilotDraw 'native roofs' @(
        (New-PilotRect ground 'flat roof' 20 10 32 27 6)
        (New-PilotRect wall 'low stone wall' 20 10 32 27 6)
        (New-PilotRect ground 'brick roof, up' 42 12 59 18 6)
        (New-PilotRect ground 'brick roof, horizontal' 42 19 59 20 6)
        (New-PilotRect ground 'brick roof, down' 42 21 59 27 6)
        (New-PilotRect ground 'brick roof, up' 56 33 69 39 6)
        (New-PilotRect ground 'brick roof, horizontal' 56 40 69 41 6)
        (New-PilotRect ground 'brick roof, down' 56 42 69 48 6)
        (New-PilotRect ground 'flat roof' 20 55 33 67 6)
        (New-PilotRect wall 'low stone wall' 20 55 33 67 6)
    )
    $null=Tool 'save_town' @{mapId=$id;id=1;name='Native architecture pilot';temple=(New-PilotPos 26 25)}
    $null=Tool 'set_map_properties' @{mapId=$id;separateSpawns=$true;houseFile='pilot-house.xml';spawnFile='pilot-monster.xml';npcFile='pilot-npc.xml';zoneFile='pilot-zones.xml'}
    New-Item -ItemType Directory -Path $outDir | Out-Null
    $report=[ordered]@{validation=(Get-McpResultData (Tool 'validate_map' @{mapId=$id;limit=100}));paths=@();tiles=@()}
    foreach ($target in @(@{name='Temple';pos=(New-PilotPos 26 25)},@{name='Inn';pos=(New-PilotPos 50 25)},@{name='Shop';pos=(New-PilotPos 58 40)},@{name='Residence';pos=(New-PilotPos 30 57)})) {
        $p=Get-McpResultData (Tool 'find_path' @{mapId=$id;from=(New-PilotPos 36 48);to=$target.pos;limit=250000})
        $report.paths+=@{name=$target.name;result=$p}
        Write-Host "$($target.name) accessible: $($p.found)"
    }
    foreach ($pt in @((New-PilotPos 20 10),(New-PilotPos 32 27),(New-PilotPos 26 27),(New-PilotPos 25 15),(New-PilotPos 26 19),(New-PilotPos 27 23),(New-PilotPos 42 12 6),(New-PilotPos 59 27 6))) {
        $report.tiles+=@{position=$pt;data=(Get-McpResultData (Tool 'get_tile' @{mapId=$id;pos=$pt}))}
    }
    $report | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath (Join-Path $outDir 'native-validation.json') -Encoding UTF8
    # Save even if validation reports a defect, as a scratch artifact for review, not deployment.
    $null=Tool 'save_map' @{mapId=$id;path=(Join-Path $outDir 'pilot.otbm')}
    foreach ($v in @(@('ground',4,4,7,72,72,2048),@('roofs',4,4,6,72,72,2048),@('temple-ground',17,7,7,19,24,768),@('temple-roof',17,7,6,19,24,768),@('inn-ground',39,9,7,24,22,768),@('inn-roof',39,9,6,24,22,768),@('plaza',22,29,7,32,25,1024))) {
        try {Save-PilotPreview $v[0] $v[1] $v[2] $v[3] $v[4] $v[5] $v[6]} catch {Write-Warning "Preview failed: $_"}
    }
    $null=Tool 'show_in_editor' @{mapId=$id;pos=(New-PilotPos 36 37)}
    Write-Host "NATIVE ARCHITECTURE PILOT EXPORTED: $outDir"
    Write-Host 'Check real preview and native-validation.json. No live map or database changed.'
} catch {Write-Warning "Scratch map $id may be partial. Inspect it; do not overwrite.";throw}
