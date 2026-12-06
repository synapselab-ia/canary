param(
    [string]$Materials = 'C:\MMORPG\art-lab\brushes-rme-test.json',
    [string]$IndexRoot = 'C:\MMORPG\art-lab\index',
    [string]$Catalog = 'C:\MMORPG\art-lab\catalog',
    [string]$OutputRoot = 'C:\MMORPG\art-lab\previews',
    [string]$Search = '',
    [string]$Name = '',
    [switch]$Preview,
    [ValidateRange(1,2147483647)][int]$Page = 1
)
$ErrorActionPreference = 'Stop'
$m = Get-Content -LiteralPath $Materials -Raw -Encoding UTF8 | ConvertFrom-Json
if ($m.version -ne 1 -or !$m.brushes) { throw 'Invalid or empty materials file.' }
if (!$Name) {
    if ($Preview) { throw 'Use -Name with -Preview.' }
    $m.brushes | Where-Object { $_.name.IndexOf($Search,[StringComparison]::OrdinalIgnoreCase) -ge 0 } |
        Sort-Object type,name | Select-Object name,type,look | Format-Table -AutoSize
    return
}
$byName = @{}
foreach ($b in $m.brushes) {
    if ($byName.ContainsKey($b.name)) { throw ('Duplicate brush: ' + $b.name) }
    $byName[$b.name] = $b
}
if (!$byName.ContainsKey($Name)) { throw 'Brush not found. Use -Search first.' }
$borderMap = @{}
foreach ($b in $m.borders) { $borderMap[[string]$b.id] = $b }
$refs = New-Object 'System.Collections.Generic.HashSet[long]'
$visited = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
$unresolved = New-Object 'System.Collections.Generic.HashSet[string]'
function Add-Id($Value) {
    if ($null -ne $Value) { [void]$refs.Add([long]$Value) }
}
function Add-Border($Border) {
    if ($null -eq $Border) { return }
    if ($Border.edges) { foreach ($p in $Border.edges.PSObject.Properties) { Add-Id $p.Value } }
    if ($Border.groundEquivalent) { Add-Id $Border.groundEquivalent }
}
function Add-BorderRef($Value) {
    if ($null -eq $Value) { return }
    $k = [string]$Value
    if ($borderMap.ContainsKey($k)) { Add-Border $borderMap[$k] }
    else { [void]$unresolved.Add("border:$k") }
}
function Add-Brush($B) {
    if (!$visited.Add([string]$B.name)) { return }
    Add-Id $B.look
    foreach ($c in $B.items) { Add-Id $c.id }
    if ($B.parts) { foreach ($p in $B.parts.PSObject.Properties) { foreach ($c in $p.Value) { Add-Id $c.id } } }
    if ($B.walls) {
        foreach ($p in $B.walls.PSObject.Properties) {
            foreach ($c in $p.Value.items) { Add-Id $c.id }
            foreach ($c in $p.Value.doors) { Add-Id $c.id }
        }
    }
    foreach ($a in $B.alternatives) {
        foreach ($s in $a.singles) { Add-Id $s.item.id }
        foreach ($c in $a.composites) { foreach ($t in $c.tiles) { foreach ($i in $t.items) { Add-Id $i.id } } }
    }
    foreach ($rule in (@($B.borders) + @($B.optional))) {
        if ($null -eq $rule) { continue }
        Add-BorderRef $rule.border
        Add-Border $rule.inline
        foreach ($s in $rule.specific) {
            foreach ($c in $s.conditions) { Add-Id $c.item; Add-BorderRef $c.border }
            foreach ($a in $s.actions) { Add-Id $a.item; Add-Id $a.with; Add-BorderRef $a.border }
        }
    }
    if ($B.redirect) {
        if ($byName.ContainsKey($B.redirect)) { Add-Brush $byName[$B.redirect] }
        else { [void]$unresolved.Add("brush:$($B.redirect)") }
    }
}
Add-Brush $byName[$Name]
$run = Get-ChildItem -LiteralPath $IndexRoot -Directory |
    Where-Object { (Test-Path -LiteralPath (Join-Path $_.FullName 'summary.json')) -and (Test-Path -LiteralPath (Join-Path $_.FullName 'objects.jsonl')) } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (!$run) { throw 'No completed index found.' }
$summary = Get-Content -LiteralPath (Join-Path $run.FullName 'summary.json') -Raw | ConvertFrom-Json
if ($summary.errors -ne 0 -or $summary.indexed -ne $summary.files) { throw 'Incomplete index.' }
$present = New-Object 'System.Collections.Generic.HashSet[long]'
Get-Content -LiteralPath (Join-Path $run.FullName 'objects.jsonl') -Encoding UTF8 | ForEach-Object {
    $o = $_ | ConvertFrom-Json
    if ($o.category -eq 'item' -and $refs.Contains([long]$o.id)) { [void]$present.Add([long]$o.id) }
}
$meta = @($refs | Where-Object { $_ -in $m.metaItems } | Sort-Object)
$missing = @($refs | Where-Object { $_ -gt 0 -and $_ -notin $m.metaItems -and !$present.Contains($_) } | Sort-Object)
$visible = @($present | Where-Object { $_ -gt 0 -and $_ -notin $m.metaItems } | Sort-Object)
[ordered]@{
    name = $Name
    type = $byName[$Name].type
    visitedBrushes = @($visited | Sort-Object)
    visibleIds = $visible
    missingIds = $missing
    metaIds = $meta
    containsZeroReference = $refs.Contains(0)
    unresolved = @($unresolved | Sort-Object)
    definition = $byName[$Name]
} | ConvertTo-Json -Depth 40
if ($Preview) {
    if ($visible.Count -eq 0) { throw 'No visible IDs for preview.' }
    & (Join-Path $PSScriptRoot 'preview-art-catalog.ps1') -Catalog $Catalog -IndexRoot $IndexRoot -OutputRoot $OutputRoot -Category item -Id $visible -PageSize 64 -Page $Page
}
