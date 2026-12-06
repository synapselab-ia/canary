$ErrorActionPreference = 'Stop'
$root = 'C:\MMORPG\art-lab\server-render'
$envFile = Join-Path $root 'render.env'
$loginFile = Join-Path $root 'admin-local.txt'
if (!(Test-Path -LiteralPath $envFile -PathType Leaf)) { throw 'Isolated Render Lab runtime missing.' }
if (Test-Path -LiteralPath $loginFile) { throw 'Admin credentials file already exists. Do not create another account.' }
$db = 'mmorpg-render-db-1'
# Parse Docker JSON to avoid Windows PowerShell native-command quote stripping.
$inspectJson = docker inspect $db
if ($LASTEXITCODE -ne 0) { throw 'Expected isolated Render Lab database container not found.' }
$containers = @((($inspectJson -join [Environment]::NewLine) | ConvertFrom-Json))
if ($containers.Count -ne 1) { throw 'Unexpected Docker inspection result.' }
$labels = $containers[0].Config.Labels
if ($labels.'com.docker.compose.project' -ne 'mmorpg-render' -or $labels.'com.docker.compose.service' -ne 'db' -or !$containers[0].State.Running) { throw 'Expected running isolated Render Lab database container not found.' }
# Password is read only inside the DB container, never printed or passed on the host command line.
function Query([string]$Sql) {
    $Sql | docker exec -i $db sh -c 'export MYSQL_PWD=$MARIADB_PASSWORD; exec mariadb --batch --skip-column-names -u canary_render canary_render'
    if ($LASTEXITCODE -ne 0) { throw 'Render database query failed. Stop and inspect.' }
}
$existing = @(Query "SELECT COUNT(*) FROM accounts WHERE name='mvpadmin' OR email='mvpadmin@localhost.local'; SELECT COUNT(*) FROM players WHERE name='MVP Administrator';")
if ($existing.Count -ne 2 -or $existing[0] -ne '0' -or $existing[1] -ne '0') { throw 'Admin account/character already exists or query returned unexpected data.' }
$town = @(Query "SELECT CONCAT(posx,',',posy,',',posz) FROM towns WHERE id=1;")
if ($town.Count -ne 1 -or $town[0] -notin @('33,23,7','64,45,7')) { throw 'Unexpected town 1 position. Stop before creating the character.' }
$coords = $town[0].Split(',')
$x = [int]$coords[0]; $y = [int]$coords[1]; $z = [int]$coords[2]
$bytes = New-Object byte[] 16
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
$pass = [BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant()
# Save private credentials first so a failed host write cannot lose a successfully created account.
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($loginFile,("Login: mvpadmin@localhost.local"+[Environment]::NewLine+"Password: "+$pass),$utf8)
$sql = @"
START TRANSACTION;
INSERT INTO accounts (name,email,password,type) VALUES ('mvpadmin','mvpadmin@localhost.local',SHA1('$pass'),6);
SET @admin_account=LAST_INSERT_ID();
INSERT INTO players (name,group_id,account_id,level,vocation,health,healthmax,experience,lookbody,lookfeet,lookhead,looklegs,looktype,mana,manamax,town_id,posx,posy,posz,conditions,cap,sex)
VALUES ('MVP Administrator',6,@admin_account,8,4,185,185,4200,106,95,78,116,128,40,40,1,$x,$y,$z,'',470,1);
COMMIT;
SELECT CONCAT(p.name,' | group=',p.group_id,' | account type=',a.type) FROM players p JOIN accounts a ON a.id=p.account_id WHERE p.name='MVP Administrator';
"@
Query $sql
Write-Host 'MVP ADMIN READY'
Write-Host "Credentials saved privately: $loginFile"
Write-Host 'Native group 6 max staff speed and admin access. Normal Render Tester account preserved.'
