$ErrorActionPreference = 'Stop'
$runtime = 'C:\MMORPG\art-lab\server-render'
$map = Join-Path $runtime 'data-render-lab\world\render-lab.otbm'
$before = 'ee700df3b6738d259ee470ceb8c6ab8a919099c12e65f6c015ad5cdcf52cf3bb'
$after = '8d4e97d183f7c56389dbe954e287db41eb72cbdebe2344724cc52102fb030634'
if (!(Test-Path -LiteralPath $map -PathType Leaf)) { throw 'Render map missing.' }
$running = @(docker ps --filter 'label=com.docker.compose.project=mmorpg-render' --filter 'label=com.docker.compose.service=server' --format '{{.Names}}')
if ($LASTEXITCODE -ne 0) { throw 'Docker inspection failed.' }
if ($running.Count -gt 0) { throw 'Stop only the render server before editing its map.' }
$hash = (Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash
if ($hash -eq $after) { Write-Host 'RENDER DOOR ALREADY UNLOCKED'; return }
if ($hash -ne $before) { throw 'Unexpected map hash. Do not overwrite.' }
$backup = Join-Path $runtime 'render-lab-before-door-fix.otbm'
if (Test-Path -LiteralPath $backup) { throw 'Backup already exists. Inspect before proceeding.' }
$bytes = [System.IO.File]::ReadAllBytes($map)
if ($bytes.Length -ne 21305 -or $bytes[12735] -ne 107) { throw 'Unexpected door byte.' }
$bytes[12735] = 108
$sha = [System.Security.Cryptography.SHA256]::Create()
try { $digest = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','') } finally { $sha.Dispose() }
if ($digest -ne $after) { throw 'Door patch verification failed.' }
Copy-Item -LiteralPath $map -Destination $backup
[System.IO.File]::WriteAllBytes($map,$bytes)
if ((Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash -ne $after) { throw 'Written map hash mismatch; inspect backup.' }
Write-Host 'RENDER DOOR UNLOCKED: 34,27,7 / 6251 -> 6252'
Write-Host "Backup: $backup"
