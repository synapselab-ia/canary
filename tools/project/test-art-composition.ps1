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
foreach ($pair in @(@('grass (dark)','ground'),@('dirt','ground'),@('drab tiled stone floor','ground'),@('stone wall','wall'))) {
    if (@($m.brushes | Where-Object { $_.name -eq $pair[0] -and $_.type -eq $pair[1] }).Count -ne 1) { throw "Missing brush: $($pair[0])" }
}
function P([int]$X,[int]$Y) { @{x=$X;y=$Y;z=7} }
function RectOp([string]$Kind,[string]$Name,[int]$X1,[int]$Y1,[int]$X2,[int]$Y2) {
    @{kind=$Kind;name=$Name;rect=@{from=(P $X1 $Y1);to=(P $X2 $Y2)}}
}
$new = Get-McpResultData (Tool 'new_map' @{width=64;height=64;itemIds='client';description='Art Lab 001 - disposable composition study'})
$id = [int]$new.id
if ($id -le 0 -or $new.itemIds -ne 'client') { throw 'Could not verify newly created map ID. Do not continue.' }
Write-Host "New isolated map: $id"
$ops = @(
    (RectOp 'ground' 'grass (dark)' 8 8 39 39)
    @{kind='ground';name='dirt';polygon=@((P 8 29),(P 15 28),(P 20 25),(P 26 26),(P 32 30),(P 39 31),(P 39 34),(P 32 33),(P 26 29),(P 21 28),(P 15 31),(P 8 32))}
    (RectOp 'ground' 'drab tiled stone floor' 18 14 29 23)
    (RectOp 'wall' 'stone wall' 18 14 29 23)
    @{kind='door';doorType='normal';points=@((P 24 23))}
    @{kind='door';doorType='window';points=@((P 21 14),(P 26 14))}
    @{kind='ground';name='dirt';polygon=@((P 23 24),(P 25 24),(P 26 27),(P 23 28))}
    @{kind='raw';item=8503;points=@((P 13 17),(P 33 20),(P 13 35),(P 35 36))}
    @{kind='raw';item=25400;points=@((P 13 13),(P 34 14),(P 16 22),(P 35 26),(P 10 37),(P 29 37))}
)
try {
    $draw = Tool 'draw_batch' @{mapId=$id;operations=$ops}
    if ($draw.structuredContent) { $draw.structuredContent | ConvertTo-Json -Depth 20 }
    $render = Tool 'render_area' @{mapId=$id;x=8;y=8;z=7;width=32;height=32;grid=$false;maxPixels=1024}
    $img = @($render.content | Where-Object { $_.type -eq 'image' -and $_.mimeType -eq 'image/png' })
    if ($img.Count -ne 1) { throw 'Expected exactly one PNG from render_area.' }
    $outDir = Join-Path $lab 'previews'
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    $out = Join-Path $outDir ('art-study-001-' + [guid]::NewGuid().ToString('N').Substring(0,8) + '.png')
    [System.IO.File]::WriteAllBytes($out,[Convert]::FromBase64String($img[0].data))
    $null = Tool 'show_in_editor' @{mapId=$id;pos=(P 24 24)}
    Write-Host "PNG: $out"
    Write-Host 'Disposable unsaved editor map only. No save_map, compile or server deployment.'
} catch {
    Write-Warning "Scratch map $id may be partially drawn. Do not rerun until it is closed or inspected."
    throw
}
