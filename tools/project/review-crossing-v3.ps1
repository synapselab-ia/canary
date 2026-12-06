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
$init = Rpc 'initialize' @{protocolVersion='2025-06-18';capabilities=@{};clientInfo=@{name='crossing-v3-review';version='1.0'}}
$headers['MCP-Protocol-Version'] = [string]$init.protocolVersion
Rpc 'notifications/initialized' @{} -Notification
$available = @( (Rpc 'tools/list' @{}).tools | ForEach-Object name )
foreach ($n in @('get_status','open_map','render_area','show_in_editor','get_map_info','validate_map','find_path')) {
    if ($n -notin $available) { throw "Required tool unavailable: $n" }
}
$s = Get-McpResultData (Tool 'get_status' @{})
$clientRoot = Join-Path $lab 'things\1511'
$brushPath = Join-Path $lab 'brushes-rme-test.json'
if (!$s.client -or !([string]$s.client).StartsWith(($clientRoot+'\'),[StringComparison]::OrdinalIgnoreCase) -and $s.client -ne $clientRoot) { throw "Wrong client: $($s.client). Open the isolated art-lab 1511 assets." }
if (!$s.itemData -or $s.itemData.materials -ne $brushPath -or $s.itemData.brushes -ne 2148 -or $s.itemData.otbPath) { throw 'Expected isolated brush file, 2148 brushes and client IDs without OTB.' }
if (@($s.maps | Where-Object { $null -ne $_ }).Count -ne 0) { throw 'Close every map before starting. Do not discard unsaved work.' }
$root='C:\MMORPG\river-crossing-v3'
$map=Join-Path $root 'crossing-editor.otbm'
if (!(Test-Path -LiteralPath $map -PathType Leaf)) { throw 'Extract River-Crossing-III.zip into C:\MMORPG\river-crossing-v3 first.' }
if ((Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash -ne 'd8b31faa44edd1774afe8ccf02c250a52ab95da353050d976f61e77f39f336b9') { throw 'Map differs from reviewed artifact. Do not overwrite.' }
$opened=Get-McpResultData (Tool 'open_map' @{path=$map;itemIds='client'})
$id=[int]$opened.map.id
if ($id -le 0 -or $opened.map.itemIds -ne 'client') { throw 'Unexpected map open result.' }
$validation=Get-McpResultData (Tool 'validate_map' @{mapId=$id;limit=100})
$report=[ordered]@{map=$opened;validation=$validation;paths=@()}
$lots=Get-Content -LiteralPath (Join-Path $root 'districts.json') -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($lot in $lots) {
    $e=$lot.entry; $a=$lot.approach
    $target=@{x=(2*[int]$e[0]-[int]$a[0]);y=(2*[int]$e[1]-[int]$a[1]);z=7}
    $result=Get-McpResultData (Tool 'find_path' @{mapId=$id;from=@{x=150;y=39;z=7};to=$target;limit=250000})
    $report.paths+=@{name=$lot.name;target=$target;found=$result.found;steps=$result.steps;closest=$result.closest}
    Write-Host "$($lot.name): $($result.found)"
}
$out=Join-Path $root ('native-review-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $out | Out-Null
$report | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath (Join-Path $out 'native-review.json') -Encoding UTF8
foreach ($view in @(
    @{name='ground-overview';x=1;y=1;z=7;width=190;height=190;maxPixels=2048},
    @{name='roof-overview';x=1;y=1;z=6;width=190;height=190;maxPixels=2048},
    @{name='civic-ground';x=102;y=20;z=7;width=60;height=66;maxPixels=2048},
    @{name='civic-roofs';x=102;y=20;z=6;width=60;height=66;maxPixels=2048},
    @{name='council-upper';x=107;y=20;z=6;width=24;height=26;maxPixels=768},
    @{name='inn-upper';x=104;y=73;z=6;width=24;height=18;maxPixels=768},
    @{name='landmark-roofs';x=102;y=20;z=5;width=60;height=72;maxPixels=2048},
    @{name='market';x=98;y=94;z=7;width=65;height=31;maxPixels=2048},
    @{name='west-river';x=11;y=40;z=7;width=90;height=72;maxPixels=2048}
)) {
    $argsMap=@{mapId=$id;grid=$false}
    foreach ($key in @('x','y','z','width','height','maxPixels')) {$argsMap[$key]=$view[$key]}
    try {
        $r=Tool 'render_area' $argsMap
        $img=@($r.content | Where-Object { $_.type -eq 'image' -and $_.mimeType -eq 'image/png' })
        if ($img.Count -eq 1) {[System.IO.File]::WriteAllBytes((Join-Path $out ($view.name+'.png')),[Convert]::FromBase64String($img[0].data))}
    } catch { Write-Warning "Preview $($view.name) failed: $_" }
}
$null=Tool 'show_in_editor' @{mapId=$id;pos=@{x=150;y=39;z=7}}
Write-Host "Native review: $out"
Write-Host 'No map changes saved, no live server changes. Review warnings and failed paths before installation.'
