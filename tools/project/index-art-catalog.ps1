param(
    [string]$Catalog = 'C:\MMORPG\art-lab\catalog',
    [string]$OutputRoot = 'C:\MMORPG\art-lab\index'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (!(Test-Path -LiteralPath $Catalog -PathType Container)) { throw 'Catalog directory not found.' }
$catalogPath = (Resolve-Path -LiteralPath $Catalog).Path
$files = @(Get-ChildItem -LiteralPath $catalogPath -Recurse -File -Filter '*.otobj')
if ($files.Count -eq 0) { throw 'No OTOBJ files found.' }
$out = Join-Path $OutputRoot ('run-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $out -Force | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)
$index = New-Object System.IO.StreamWriter((Join-Path $out 'objects.jsonl'), $false, $utf8)
$errors = $null
$ok = 0
$bad = 0
$counts = @{}
$seen = New-Object 'System.Collections.Generic.HashSet[string]'
try {
    $errors = New-Object System.IO.StreamWriter((Join-Path $out 'errors.jsonl'), $false, $utf8)
    foreach ($file in $files) {
        $zip = $null
        try {
            $zip = [System.IO.Compression.ZipFile]::OpenRead($file.FullName)
            $entry = $zip.GetEntry('manifest.json')
            if ($null -eq $entry -or $entry.Length -gt 4194304) { throw 'Missing or oversized manifest.' }
            $reader = New-Object System.IO.StreamReader($entry.Open())
            try { $m = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
            if ($m.format -ne 'otobj' -or $m.version -ne 1) { throw 'Unsupported manifest format.' }
            if ($m.category -notin @('item','outfit','effect','missile') -or $null -eq $m.source.id) { throw 'Invalid category or missing object ID.' }
            $id = [long]$m.source.id
            if ($id -lt 0) { throw 'Negative ID.' }
            if ($m.spriteSize -notin @(32,64)) { throw 'Unexpected sprite size.' }
            $groups = @($m.frameGroups)
            if ($groups.Count -eq 0 -or $null -eq $groups[0]) { throw 'Missing frame groups.' }
            foreach ($g in $groups) {
                if ([string]::IsNullOrWhiteSpace($g.sheet) -or $null -eq $zip.GetEntry([string]$g.sheet)) { throw 'Missing sprite sheet.' }
                foreach ($field in @('width','height','layers','patternX','patternY','patternZ','frames')) {
                    if ($null -eq $g.$field -or [int]$g.$field -lt 1) { throw ('Invalid group dimension: ' + $field) }
                }
            }
            $key = "$($m.category):$id"
            if (!$seen.Add($key)) { throw ('Duplicate object key: ' + $key) }
            $record = [ordered]@{
                category = $m.category
                id = $id
                name = $m.name
                spriteSize = $m.spriteSize
                sourceClient = $m.source.client
                flags = $m.flags
                frameGroups = $groups
                relativePath = $file.FullName.Substring($catalogPath.TrimEnd('\').Length).TrimStart('\')
                archiveBytes = $file.Length
            }
            $index.WriteLine(($record | ConvertTo-Json -Depth 30 -Compress))
            $ok++
            if (!$counts.ContainsKey([string]$m.category)) { $counts[[string]$m.category] = 0 }
            $counts[[string]$m.category]++
        } catch {
            $bad++
            $errors.WriteLine(([ordered]@{file=$file.Name; error=$_.Exception.Message} | ConvertTo-Json -Compress))
        } finally {
            if ($null -ne $zip) { $zip.Dispose() }
        }
        if ((($ok + $bad) % 1000) -eq 0) { Write-Host "Indexed $($ok + $bad) / $($files.Count)" }
    }
} finally {
    $index.Dispose()
    if ($null -ne $errors) { $errors.Dispose() }
}
$summary = [ordered]@{
    files = $files.Count
    indexed = $ok
    errors = $bad
    byCategory = $counts
    totalArchiveBytes = ($files | Measure-Object -Property Length -Sum).Sum
}
[System.IO.File]::WriteAllText((Join-Path $out 'summary.json'), ($summary | ConvertTo-Json -Depth 5), $utf8)
Write-Host "Output: $out"
$summary | ConvertTo-Json -Depth 5
if ($bad -gt 0) { Write-Warning 'Some archives could not be indexed. Inspect errors.jsonl before proceeding.' }
