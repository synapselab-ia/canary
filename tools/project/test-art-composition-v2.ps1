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
foreach ($n in @('get_status','new_map','draw_batch','render_area','show_in_editor')) {
    if ($n -notin $available) { throw "Required tool unavailable: $n" }
}
$s = Get-McpResultData (Tool 'get_status' @{})
$clientRoot = Join-Path $lab 'things\1511'
$brushPath = Join-Path $lab 'brushes-rme-test.json'
if (!$s.client -or !([string]$s.client).StartsWith(($clientRoot+'\'),[StringComparison]::OrdinalIgnoreCase) -and $s.client -ne $clientRoot) { throw "Wrong client: $($s.client). Open the isolated art-lab 1511 assets." }
if (!$s.itemData -or $s.itemData.materials -ne $brushPath -or $s.itemData.brushes -ne 2148 -or $s.itemData.otbPath) { throw 'Expected isolated brush file, 2148 brushes and client IDs without OTB.' }
if (@($s.maps | Where-Object { $null -ne $_ }).Count -ne 0) { throw 'Close every map before starting. Do not discard unsaved work.' }
$m = Get-Content -LiteralPath $brushPath -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($pair in @(@('grass (dark)','ground'),@('grass','ground'),@('dirt','ground'),@('light dirt','ground'),@('clear water','ground'),@('drab tiled stone floor','ground'),@('grassy cobblestone','ground'),@('stone wall','wall'),@('green trees','doodad'),@('alternate trees','doodad'),@('birch trees','doodad'),@('grass tufts','doodad'),@('mossy rocks (small)','doodad'),@('flowers (white)','doodad'),@('lilypads','doodad'),@('mossy spots','doodad'),@('bench','doodad'),@('wall torch - lit','doodad'))) {
    if (@($m.brushes | Where-Object { $_.name -eq $pair[0] -and $_.type -eq $pair[1] }).Count -ne 1) { throw "Missing brush: $($pair[0])" }
}
function P([int]$X,[int]$Y) { @{x=$X;y=$Y;z=7} }
function RectOp([string]$Kind,[string]$Name,[int]$X1,[int]$Y1,[int]$X2,[int]$Y2) {
    @{kind=$Kind;name=$Name;rect=@{from=(P $X1 $Y1);to=(P $X2 $Y2)}}
}
$new = Get-McpResultData (Tool 'new_map' @{width=64;height=64;itemIds='client';description='Art Lab 002 - woodland waystation study'})
$id = [int]$new.id
if ($id -le 0 -or $new.itemIds -ne 'client') { throw 'Could not verify newly created map ID. Do not continue.' }
Write-Host "New isolated map: $id"
$ops = @(
    (RectOp 'ground' 'grass (dark)' 4 4 51 47)
    @{kind='ground';name='grass';polygon=@((P 8 8),(P 17 6),(P 24 10),(P 24 16),(P 20 19),(P 13 17),(P 7 13))}
    @{kind='ground';name='grass';polygon=@((P 8 29),(P 15 27),(P 23 30),(P 25 36),(P 20 43),(P 11 46),(P 6 40))}
    @{kind='ground';name='grass';polygon=@((P 43 8),(P 49 8),(P 51 16),(P 48 25),(P 45 25),(P 43 18))}
    @{kind='ground';name='light dirt';polygon=@((P 10 15),(P 15 12),(P 20 13),(P 24 17),(P 25 22),(P 20 27),(P 14 27),(P 9 23),(P 8 19))}
    @{kind='ground';name='clear water';polygon=@((P 12 16),(P 16 14),(P 20 15),(P 22 18),(P 22 21),(P 19 24),(P 15 25),(P 11 22),(P 10 19))}
    @{kind='ground';name='dirt';polygon=@((P 4 34),(P 10 32),(P 17 33),(P 22 35),(P 27 34),(P 32 30),(P 36 30),(P 40 33),(P 46 35),(P 51 35),(P 51 38),(P 45 38),(P 39 36),(P 35 33),(P 33 33),(P 28 37),(P 22 38),(P 16 36),(P 10 35),(P 4 37))}
    @{kind='ground';name='light dirt';polygon=@((P 32 28),(P 36 28),(P 37 31),(P 35 33),(P 32 32),(P 30 30))}
    @{kind='ground';name='drab tiled stone floor';polygon=@((P 27 13),(P 39 13),(P 39 20),(P 43 20),(P 43 27),(P 27 27))}
    @{kind='ground';name='grassy cobblestone';polygon=@((P 29 28),(P 34 28),(P 34 29),(P 32 30),(P 29 30))}
    @{kind='wall';name='stone wall';points=@((P 27 13),(P 28 13),(P 29 13),(P 30 13),(P 31 13),(P 32 13),(P 33 13),(P 34 13),(P 35 13),(P 36 13),(P 37 13),(P 38 13),(P 39 13),(P 39 14),(P 39 15),(P 39 16),(P 39 17),(P 39 18),(P 39 19),(P 39 20),(P 40 20),(P 41 20),(P 42 20),(P 43 20),(P 43 21),(P 43 22),(P 43 23),(P 43 24),(P 43 25),(P 43 26),(P 43 27),(P 42 27),(P 41 27),(P 40 27),(P 39 27),(P 38 27),(P 37 27),(P 36 27),(P 35 27),(P 34 27),(P 33 27),(P 32 27),(P 31 27),(P 30 27),(P 29 27),(P 28 27),(P 27 27),(P 27 26),(P 27 25),(P 27 24),(P 27 23),(P 27 22),(P 27 21),(P 27 20),(P 27 19),(P 27 18),(P 27 17),(P 27 16),(P 27 15),(P 27 14))}
    @{kind='door';doorType='normal';points=@((P 34 27))}
    @{kind='door';doorType='window';points=@((P 30 13),(P 36 13),(P 43 23))}
    @{kind='doodad';name='green trees';points=@((P 8 10),(P 10 12),(P 16 9),(P 21 10),(P 24 12),(P 7 24),(P 10 28),(P 16 28),(P 21 29),(P 9 41),(P 13 43),(P 16 40),(P 23 43),(P 45 12),(P 47 15),(P 48 20),(P 47 25),(P 45 30),(P 46 41))}
    @{kind='doodad';name='alternate trees';points=@((P 12 8),(P 22 8),(P 8 15),(P 7 27),(P 12 30),(P 18 42),(P 25 41),(P 46 9),(P 49 12),(P 49 27),(P 49 40))}
    @{kind='doodad';name='birch trees';points=@((P 14 10),(P 24 17),(P 9 25),(P 20 41),(P 44 10),(P 48 29))}
    @{kind='doodad';name='mossy rocks (small)';points=@((P 10 15),(P 23 16),(P 23 23),(P 14 26),(P 26 12),(P 25 25),(P 44 26),(P 19 31),(P 26 39),(P 41 40),(P 10 39))}
    @{kind='doodad';name='grass tufts';points=@((P 11 14),(P 13 13),(P 21 13),(P 23 18),(P 24 21),(P 22 26),(P 16 27),(P 8 30),(P 13 31),(P 20 32),(P 24 34),(P 29 32),(P 39 30),(P 43 32),(P 45 34),(P 13 38),(P 17 38),(P 23 39),(P 34 39),(P 42 38),(P 43 42))}
    @{kind='doodad';name='flowers (white)';points=@((P 14 11),(P 15 11),(P 22 12),(P 24 25),(P 25 26),(P 27 30),(P 28 31),(P 42 29),(P 44 30),(P 18 39),(P 19 39))}
    @{kind='doodad';name='lilypads';points=@((P 14 17),(P 16 20),(P 19 22),(P 20 17))}
    @{kind='doodad';name='mossy spots';points=@((P 28 15),(P 29 16),(P 37 15),(P 28 25),(P 39 26),(P 42 25))}
    @{kind='doodad';name='bench';points=@((P 29 17),(P 36 17));variation=0}
    @{kind='doodad';name='wall torch - lit';points=@((P 31 13),(P 35 13));variation=0}
)
try {
    $draw = Tool 'draw_batch' @{mapId=$id;operations=$ops}
    if ($draw.structuredContent) { $draw.structuredContent | ConvertTo-Json -Depth 20 }
    $render = Tool 'render_area' @{mapId=$id;x=8;y=8;z=7;width=40;height=36;grid=$false;maxPixels=1280}
    $img = @($render.content | Where-Object { $_.type -eq 'image' -and $_.mimeType -eq 'image/png' })
    if ($img.Count -ne 1) { throw 'Expected exactly one PNG from render_area.' }
    $outDir = Join-Path $lab 'previews'
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    $out = Join-Path $outDir ('art-study-002-' + [guid]::NewGuid().ToString('N').Substring(0,8) + '.png')
    [System.IO.File]::WriteAllBytes($out,[Convert]::FromBase64String($img[0].data))
    $null = Tool 'show_in_editor' @{mapId=$id;pos=(P 28 25)}
    Write-Host "PNG: $out"
    Write-Host 'Disposable unsaved editor map only. No save_map, compile or server deployment.'
} catch {
    Write-Warning "Scratch map $id may be partially drawn. Do not rerun until it is closed or inspected."
    throw
}
