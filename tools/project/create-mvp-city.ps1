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
$init = Rpc 'initialize' @{protocolVersion='2025-06-18';capabilities=@{};clientInfo=@{name='art-lab';version='1.0'}}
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
$outDir = 'C:\MMORPG\mvp-city'
if (Test-Path -LiteralPath $outDir) { throw 'City workspace already exists. Inspect it rather than overwrite.' }
$m = Get-Content -LiteralPath $brushPath -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($pair in @(@('grass (dark)','ground'),@('dirt','ground'),@('drab tiled stone floor','ground'),@('grassy cobblestone','ground'),@('clear water','ground'),@('stone wall','wall'),@('green trees','doodad'),@('bench','doodad'))) {
    if (@($m.brushes | Where-Object { $_.name -eq $pair[0] -and $_.type -eq $pair[1] }).Count -ne 1) { throw "Missing brush: $($pair[0])" }
}
function P([int]$X,[int]$Y) { @{x=$X;y=$Y;z=7} }
function RectOp([string]$Kind,[string]$Name,[int]$X1,[int]$Y1,[int]$X2,[int]$Y2) {
    @{kind=$Kind;name=$Name;rect=@{from=(P $X1 $Y1);to=(P $X2 $Y2)}}
}
function BuildingWall([int]$X1,[int]$Y1,[int]$X2,[int]$Y2,[string]$Entry) {
    $mx = [int][Math]::Floor(($X1+$X2)/2)
    $my = [int][Math]::Floor(($Y1+$Y2)/2)
    $points = @(
        for ($x=$X1; $x -le $X2; $x++) {
            if ($Entry -ne 'N' -or [Math]::Abs($x-$mx) -gt 1) { P $x $Y1 }
            if ($Entry -ne 'S' -or [Math]::Abs($x-$mx) -gt 1) { P $x $Y2 }
        }
        for ($y=$Y1+1; $y -lt $Y2; $y++) {
            if ($Entry -ne 'W' -or [Math]::Abs($y-$my) -gt 1) { P $X1 $y }
            if ($Entry -ne 'E' -or [Math]::Abs($y-$my) -gt 1) { P $X2 $y }
        }
    )
    @{kind='wall';name='stone wall';points=$points}
}
# Buildings face public roads or open courtyards; leave 3-tile entrances without door items.
$lots = @(
    @{name='Temple';x1=52;y1=35;x2=76;y2=49;entry='S'}
    @{name='Depot';x1=79;y1=35;x2=97;y2=50;entry='S'}
    @{name='Bank';x1=30;y1=35;x2=49;y2=50;entry='S'}
    @{name='Town hall';x1=79;y1=74;x2=100;y2=89;entry='N'}
    @{name='Inn';x1=28;y1=74;x2=49;y2=89;entry='N'}
    @{name='Blacksmith';x1=28;y1=19;x2=43;y2=29;entry='S'}
    @{name='Equipment shop';x1=46;y1=19;x2=58;y2=29;entry='S'}
    @{name='Provisioner';x1=71;y1=19;x2=84;y2=29;entry='S'}
    @{name='Alchemy';x1=87;y1=19;x2=100;y2=29;entry='S'}
    @{name='Guild hall';x1=54;y1=93;x2=74;y2=108;entry='N'}
    @{name='Training hall';x1=79;y1=96;x2=100;y2=108;entry='N'}
    @{name='Housing A';x1=28;y1=96;x2=39;y2=108;entry='N'}
    @{name='Housing B';x1=42;y1=96;x2=50;y2=108;entry='N'}
)
$new = Get-McpResultData (Tool 'new_map' @{width=128;height=128;itemIds='client';separateSpawns=$true;description='MVP city 001 - original gameplay layout'})
$id = [int]$new.id
if ($id -le 0 -or $new.itemIds -ne 'client') { throw 'Could not verify newly created map.' }
try {
    foreach ($region in @(@(8,8,63,63),@(64,8,119,63),@(8,64,63,119),@(64,64,119,119))) {
        $null = Tool 'draw_batch' @{mapId=$id;operations=@((RectOp 'ground' 'grass (dark)' $region[0] $region[1] $region[2] $region[3]))}
    }
    $roads = @(
        (RectOp 'ground' 'dirt' 8 61 119 67)
        (RectOp 'ground' 'dirt' 61 8 67 119)
        (RectOp 'ground' 'grassy cobblestone' 21 53 106 71)
        (RectOp 'ground' 'grassy cobblestone' 24 31 103 33)
        (RectOp 'ground' 'grassy cobblestone' 24 91 103 94)
        (RectOp 'ground' 'grassy cobblestone' 22 31 25 94)
        (RectOp 'ground' 'grassy cobblestone' 103 31 106 94)
        (RectOp 'ground' 'drab tiled stone floor' 53 54 75 73)
        (RectOp 'ground' 'clear water' 11 20 19 45)
        (RectOp 'ground' 'dirt' 109 78 116 102)
    )
    $null = Tool 'draw_batch' @{mapId=$id;operations=$roads}
    $ops = @(
        foreach ($lot in $lots) {
            RectOp 'ground' 'drab tiled stone floor' $lot.x1 $lot.y1 $lot.x2 $lot.y2
            BuildingWall $lot.x1 $lot.y1 $lot.x2 $lot.y2 $lot.entry
        }
        @{kind='doodad';name='green trees';points=@((P 12 12),(P 17 15),(P 24 13),(P 109 14),(P 115 20),(P 111 35),(P 12 76),(P 17 84),(P 12 100),(P 113 111),(P 17 113),(P 106 114))}
        @{kind='doodad';name='bench';points=@((P 55 56),(P 73 56),(P 55 70),(P 73 70));variation=0}
        @{kind='flag';flag='pz';rect=@{from=(P 53 54);to=(P 75 73)}}
        @{kind='flag';flag='pz';rect=@{from=(P 53 36);to=(P 75 48)}}
    )
    $null = Tool 'draw_batch' @{mapId=$id;operations=$ops}
    $null = Tool 'save_town' @{mapId=$id;id=1;name='MVP City';temple=(P 64 45)}
    $null = Tool 'set_map_properties' @{mapId=$id;separateSpawns=$true;houseFile='city-house.xml';spawnFile='city-monster.xml';npcFile='city-npc.xml';zoneFile='city-zones.xml'}
    New-Item -ItemType Directory -Path $outDir | Out-Null
    $path = Join-Path $outDir 'city.otbm'
    $null = Tool 'save_map' @{mapId=$id;path=$path}
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw 'OTBM export missing.' }
    $lots | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $outDir 'districts.json') -Encoding UTF8
    $info = Tool 'get_map_info' @{mapId=$id}
    $info | ConvertTo-Json -Depth 20
    $render = Tool 'render_area' @{mapId=$id;x=8;y=8;z=7;width=112;height=112;grid=$false;maxPixels=1792}
    $img = @($render.content | Where-Object { $_.type -eq 'image' -and $_.mimeType -eq 'image/png' })
    if ($img.Count -eq 1) {
        [System.IO.File]::WriteAllBytes((Join-Path $outDir 'city-preview.png'),[Convert]::FromBase64String($img[0].data))
    }
    $null = Tool 'show_in_editor' @{mapId=$id;pos=(P 64 64)}
    Write-Host "MVP CITY EXPORTED: $path"
    Write-Host 'Review export before replacing the live map. Buildings are functional-layout placeholders, not implemented services.'
} catch {
    Write-Warning "City map $id may contain partial edits. Inspect; do not rerun over existing workspace."
    throw
}
