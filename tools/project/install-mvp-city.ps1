$ErrorActionPreference = 'Stop'
$root = 'C:\MMORPG\art-lab\server-render'
$src = 'C:\MMORPG\mvp-city'
$world = Join-Path $root 'data-render-lab\world'
$map = Join-Path $world 'render-lab.otbm'
$sourceMap = Join-Path $src 'city.otbm'
$oldHashes = @('ee700df3b6738d259ee470ceb8c6ab8a919099c12e65f6c015ad5cdcf52cf3bb','8d4e97d183f7c56389dbe954e287db41eb72cbdebe2344724cc52102fb030634')
$newHash = 'a16262c740586770823807b001de74dbe7d4adf8c6da50b91390f7af9283d966'
$sourceHashes = [ordered]@{
    'city.otbm' = '7dd579c43eb7802c260ce2082f6cfbd3987d970967306dc622ac4bf1c329e813'
    'city-house.xml' = '7b7db488d6ffbe798d27702f0ca80e450f0150eb22cb54dd59e5b20f9e4e2f0e'
    'city-monster.xml' = '9460bd1d3ef989b6794fe3663780f70e72040ec45985c912652a777752452530'
    'city-npc.xml' = 'b42f05ebd0903a7dbbaa07211c0fec9e4780ec73e6d5e7f35dd16491754ca1b1'
    'city-zones.xml' = '26eb7948d71121e4e3777fb5e66ac0c45ad5e93b61cc5911509e7a1b30bd0fcf'
}
foreach ($name in $sourceHashes.Keys) {
    $p = Join-Path $src $name
    if (!(Test-Path -LiteralPath $p -PathType Leaf) -or (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $sourceHashes[$name]) { throw "Source export differs from reviewed file: $name" }
}
if (!(Test-Path -LiteralPath $map -PathType Leaf) -or (Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash -notin $oldHashes) { throw 'Active map is not the reviewed experimental map. Stop.' }
$running = @(docker ps --filter 'label=com.docker.compose.project=mmorpg-render' --filter 'label=com.docker.compose.service=server' --format '{{.Names}}')
if ($LASTEXITCODE -ne 0 -or $running.Count -gt 0) { throw 'Stop only the mmorpg-render server before installation.' }
$db = 'mmorpg-render-db-1'
$j = docker inspect $db
if ($LASTEXITCODE -ne 0) { throw 'Database inspection failed.' }
$c = @(($j -join [Environment]::NewLine) | ConvertFrom-Json)
if ($c.Count -ne 1 -or $c[0].Config.Labels.'com.docker.compose.project' -ne 'mmorpg-render' -or $c[0].Config.Labels.'com.docker.compose.service' -ne 'db' -or !$c[0].State.Running) { throw 'Wrong database container.' }
function Query([string]$sql) {
    $sql | docker exec -i $db sh -c 'export MYSQL_PWD=$MARIADB_PASSWORD; exec mariadb --batch --skip-column-names -u canary_render canary_render'
    if ($LASTEXITCODE -ne 0) { throw 'Render database query failed. Stop and inspect.' }
}
$players = @(Query "SELECT p.id,p.name,p.town_id,p.posx,p.posy,p.posz,p.group_id,a.type FROM players p JOIN accounts a ON p.account_id=a.id WHERE (p.name='Render Tester' AND a.name='renderlab') OR (p.name='MVP Administrator' AND a.name='mvpadmin') ORDER BY p.id;")
if (@($players | Where-Object { $_ -match "^[0-9]+\tRender Tester\t" }).Count -ne 1) { throw 'Expected normal test character not found.' }
if ($players.Count -gt 2) { throw 'Unexpected matching characters.' }
$town = @(Query "SELECT id,name,posx,posy,posz FROM towns WHERE id=1;")
if ($town.Count -gt 1) { throw 'Unexpected town records.' }
$otherAccounts = @(Query "SELECT COUNT(*) FROM players p JOIN accounts a ON p.account_id=a.id WHERE a.name NOT IN ('disabled_schema_account','renderlab','mvpadmin');")
if ($otherAccounts.Count -ne 1 -or $otherAccounts[0] -ne '0') { throw 'Additional characters exist. Plan their relocation separately.' }
# Exact metadata-only patch: major version 3 and move towns/waypoints outside map-data node.
$bytes = [System.IO.File]::ReadAllBytes($sourceMap)
if ($bytes.Length -ne 118989 -or $bytes[14] -ne 0 -or $bytes[118987] -ne 255) { throw 'Unexpected map header or suffix.' }
$fixed = New-Object byte[] $bytes.Length
[Array]::Copy($bytes,0,$fixed,0,118959)
$fixed[14] = 3
$fixed[118959] = 255
[Array]::Copy($bytes,118959,$fixed,118960,28)
$fixed[118988] = $bytes[118988]
$sha = [System.Security.Cryptography.SHA256]::Create()
try { $digest = [BitConverter]::ToString($sha.ComputeHash($fixed)).Replace('-','') } finally { $sha.Dispose() }
if ($digest -ne $newHash) { throw 'Patched map digest mismatch.' }
foreach ($name in $sourceHashes.Keys) {
    if ($name -ne 'city.otbm' -and (Test-Path -LiteralPath (Join-Path $world $name))) { throw "City sidecar already exists: $name" }
}
$backup = Join-Path $root ('pre-city-backup-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item -LiteralPath $world -Destination (Join-Path $backup 'world') -Recurse
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllLines((Join-Path $backup 'player-positions.tsv'),[string[]]$players,$utf8)
[System.IO.File]::WriteAllLines((Join-Path $backup 'town.tsv'),[string[]]$town,$utf8)
Write-Host "Rollback data: $backup"
# Keep the config mapName unchanged. New OTBM explicitly references the city sidecars.
foreach ($name in $sourceHashes.Keys) {
    if ($name -ne 'city.otbm') { Copy-Item -LiteralPath (Join-Path $src $name) -Destination (Join-Path $world $name) }
}
[System.IO.File]::WriteAllBytes($map,$fixed)
if ((Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash -ne $newHash) { throw 'Map write verification failed. Keep server stopped.' }
# Update only the isolated normal tester and optional admin, preserving character progress.
$sql = @"
START TRANSACTION;
INSERT INTO towns (id,name,posx,posy,posz) VALUES (1,'MVP City',64,45,7) ON DUPLICATE KEY UPDATE name=VALUES(name),posx=VALUES(posx),posy=VALUES(posy),posz=VALUES(posz);
UPDATE players p JOIN accounts a ON p.account_id=a.id SET p.town_id=1,p.posx=64,p.posy=45,p.posz=7 WHERE (p.name='Render Tester' AND a.name='renderlab') OR (p.name='MVP Administrator' AND a.name='mvpadmin');
COMMIT;
SELECT p.name,p.group_id,a.type,p.town_id,p.posx,p.posy,p.posz FROM players p JOIN accounts a ON p.account_id=a.id WHERE (p.name='Render Tester' AND a.name='renderlab') OR (p.name='MVP Administrator' AND a.name='mvpadmin') ORDER BY p.id;
"@
$result = @(Query $sql)
if ($result.Count -ne $players.Count -or @($result | Where-Object { $_ -notmatch "\t1\t64\t45\t7$" }).Count -gt 0) { throw 'Character relocation verification failed. Keep server stopped; inspect backup and database.' }
$result | Write-Host
Write-Host 'MVP CITY INSTALLED'
Write-Host 'Only the isolated world and the two designated test characters changed. Server remains stopped.'
