param(
    [string]$Lab = 'C:\MMORPG\art-lab',
    [string]$IndexRoot = 'C:\MMORPG\art-lab\index'
)
$ErrorActionPreference = 'Stop'
$revision = '484fa879de4f62e1e2aebf3cd0a4d94660fcab12'
$source = Join-Path $Lab ('rme-materials-' + $revision.Substring(0,8))
$remote = 'https://github.com/opentibiabr/remeres-map-editor.git'
function Invoke-GitChecked {
    param([string[]]$GitArgs)
    & git @GitArgs
    if ($LASTEXITCODE -ne 0) { throw ('Git failed: ' + ($GitArgs -join ' ')) }
}
if (!(Test-Path -LiteralPath $source)) {
    New-Item -ItemType Directory -Path $source | Out-Null
    Invoke-GitChecked -GitArgs @('-C',$source,'init')
    Invoke-GitChecked -GitArgs @('-C',$source,'remote','add','origin',$remote)
    Invoke-GitChecked -GitArgs @('-C',$source,'config','remote.origin.promisor','true')
    Invoke-GitChecked -GitArgs @('-C',$source,'config','remote.origin.partialclonefilter','blob:none')
    Invoke-GitChecked -GitArgs @('-C',$source,'sparse-checkout','set','--cone','data/materials')
    Invoke-GitChecked -GitArgs @('-C',$source,'fetch','--depth=1','--filter=blob:none','origin',$revision)
    Invoke-GitChecked -GitArgs @('-C',$source,'checkout','--detach',$revision)
}
$actual = & git -C $source rev-parse HEAD
if ($LASTEXITCODE -ne 0 -or $actual -ne $revision) { throw 'Pinned materials checkout not verified. Inspect local folder; do not delete automatically.' }
$dirty = & git -C $source status --porcelain
if ($LASTEXITCODE -ne 0 -or $dirty) { throw 'Materials checkout is not clean.' }
$materials = Join-Path $source 'data\materials'
if (!(Test-Path -LiteralPath (Join-Path $materials 'materials.xml'))) { throw 'materials.xml missing.' }

$run = Get-ChildItem -LiteralPath $IndexRoot -Directory |
    Where-Object { (Test-Path -LiteralPath (Join-Path $_.FullName 'summary.json')) -and (Test-Path -LiteralPath (Join-Path $_.FullName 'objects.jsonl')) } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($null -eq $run) { throw 'No completed asset index found.' }
$summary = Get-Content -LiteralPath (Join-Path $run.FullName 'summary.json') -Raw | ConvertFrom-Json
if ($summary.errors -ne 0 -or $summary.indexed -ne $summary.files) { throw 'Incomplete asset index.' }
$ids = New-Object 'System.Collections.Generic.HashSet[long]'
Get-Content -LiteralPath (Join-Path $run.FullName 'objects.jsonl') -Encoding UTF8 | ForEach-Object {
    $o = $_ | ConvertFrom-Json
    if ($o.category -eq 'item') { [void]$ids.Add([long]$o.id) }
}
if ($ids.Count -ne $summary.byCategory.item) { throw 'Item index count mismatch.' }

# Audit explicit item/door/borderitem references in brush and border definitions.
# Tileset ranges, meta IDs, special rule actions and runtime compatibility are not validated here.
$refs = New-Object 'System.Collections.Generic.HashSet[long]'
$missingRows = New-Object 'System.Collections.Generic.List[object]'
$parseErrors = New-Object 'System.Collections.Generic.List[object]'
$paths = @(Get-ChildItem -LiteralPath (Join-Path $materials 'brushs') -Recurse -Filter '*.xml' -File)
$paths += @(Get-ChildItem -LiteralPath (Join-Path $materials 'borders') -Recurse -Filter '*.xml' -File)
$settings = New-Object System.Xml.XmlReaderSettings
$settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$settings.XmlResolver = $null
$readCount = 0
$normalizedFiles = 0
foreach ($file in $paths) {
    $reader = $null
    $textReader = $null
    try {
        # Normalize only the two known malformed brush names, in memory.
        $raw = [System.IO.File]::ReadAllText($file.FullName)
        $normalized = $raw
        if ($file.Name -eq 'doodads.xml') {
            $normalized = $raw.Replace('name="fire, ice, energy & earth shrines"', 'name="fire, ice, energy &amp; earth shrines"')
        } elseif ($file.Name -eq 'grounds.xml') {
            $normalized = $raw.Replace('name="lava (rock soil & cave ground)"', 'name="lava (rock soil &amp; cave ground)"')
        }
        if ($normalized -cne $raw) { $normalizedFiles++ }
        $textReader = [System.IO.StringReader]::new($normalized)
        $reader = [System.Xml.XmlReader]::Create($textReader,$settings)
        $xml = New-Object System.Xml.XmlDocument
        $xml.XmlResolver = $null
        $xml.Load($reader)
        $readCount++
        foreach ($node in $xml.SelectNodes('//item[@id] | //door[@id] | //borderitem[@item]')) {
            $attr = if ($node.Name -eq 'borderitem') { 'item' } else { 'id' }
            $id = 0L
            if (![long]::TryParse($node.GetAttribute($attr),[ref]$id) -or $id -le 0) { continue }
            [void]$refs.Add($id)
            if (!$ids.Contains($id)) {
                $missingRows.Add([pscustomobject]@{file=$file.Name; element=$node.Name; id=$id})
            }
        }
    } catch {
        $parseErrors.Add([pscustomobject]@{file=$file.Name; error=$_.Exception.Message})
    } finally {
        if ($null -ne $reader) { $reader.Dispose() }
        if ($null -ne $textReader) { $textReader.Dispose() }
    }
}
$missing = @($refs | Where-Object { !$ids.Contains($_) } | Sort-Object)
$out = Join-Path $Lab ('rme-audit-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $out | Out-Null
$missingRows | Export-Csv -LiteralPath (Join-Path $out 'missing-references.csv') -NoTypeInformation -Encoding UTF8
$parseErrors | Export-Csv -LiteralPath (Join-Path $out 'xml-errors.csv') -NoTypeInformation -Encoding UTF8
$result = [ordered]@{
    revision = $revision
    materialsPath = $materials
    indexedItems = $ids.Count
    xmlFiles = $paths.Count
    parsedFiles = $readCount
    xmlErrors = $parseErrors.Count
    normalizedFiles = $normalizedFiles
    distinctReferencedIds = $refs.Count
    presentIds = $refs.Count - $missing.Count
    missingIds = $missing.Count
    report = $out
}
$result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $out 'summary.json') -Encoding UTF8
$result | ConvertTo-Json -Depth 4
Write-Host 'Audit only. No brushes imported; no asset or server changes.'
