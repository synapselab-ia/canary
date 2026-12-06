param()
$ErrorActionPreference = 'Stop'
$lab = 'C:\MMORPG\art-lab'
$source = Join-Path $lab 'world\render-lab.otbm'
$runtime = Join-Path $lab 'server-render'
$image = 'mmorpg-canary:local'
$expectedImage = 'sha256:caf9d77cf1332c7a478fc47a59009d11bce9b32339bd5f226b9074752d7185cc'
$expectedMap = 'F5C91438834FDba1a601cb4c472c850aaac2eaba1a73fece4180ddd4f2640452'
$expectedFixed = 'ee700df3b6738d259ee470ceb8c6ab8a919099c12e65f6c015ad5cdcf52cf3bb'
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Write-Local([string]$Path,[string]$Content) {
    [System.IO.File]::WriteAllText($Path,$Content,$utf8)
}
function Docker-Check {
    & docker @args
    if ($LASTEXITCODE -ne 0) { throw "Docker failed (exit $LASTEXITCODE). Stop and inspect." }
}
function New-Secret {
    $bytes = New-Object byte[] 24
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return ([BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant())
}
if (Test-Path -LiteralPath $runtime) { throw "Runtime already exists: $runtime. Do not overwrite." }
if (!(Test-Path -LiteralPath $source -PathType Leaf)) { throw 'Original exported map not found.' }
if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $expectedMap) { throw 'Map differs from the privately reviewed export. Stop.' }
if ((Docker-Check image inspect $image --format '{{.Id}}') -ne $expectedImage) { throw 'Compiled image differs from the reviewed local image.' }
$existing = @(Docker-Check ps -a --filter 'label=com.docker.compose.project=mmorpg-render' --format '{{.Names}}')
if ($existing.Count -gt 0) { throw 'Render containers already exist. Do not reset.' }
$volumes = @(Docker-Check volume ls --filter 'label=com.docker.compose.project=mmorpg-render' --format '{{.Name}}')
if ($volumes.Count -gt 0) { throw 'Render volumes already exist. Do not reuse or delete.' }

# Exact metadata-only patch verified against the uploaded original.
$old = [System.IO.File]::ReadAllBytes($source)
$head = [Convert]::FromBase64String('T1RCTf4AAgAAAEAAQAADAAAAAAAAAP4CARYAU2F2ZWQgd2l0aCBPVFMgQ3JlYXRvcgEnAEFydCBMYWIgMDAyIC0gd29vZGxhbmQgd2F5c3RhdGlvbiBzdHVkeQsWAHJlbmRlci1sYWItbW9uc3Rlci54bWwNFAByZW5kZXItbGFiLWhvdXNlLnhtbBcSAHJlbmRlci1sYWItbnBjLnhtbBgUAHJlbmRlci1sYWItem9uZXMueG1s')
$tail = [Convert]::FromBase64String('/gz+DQEAAAAKAFJlbmRlciBMYWIhABcAB////g////8=')
$fixed = New-Object byte[] ($head.Length+21090+$tail.Length)
[Array]::Copy($head,0,$fixed,0,$head.Length)
[Array]::Copy($old,137,$fixed,$head.Length,21090)
[Array]::Copy($tail,0,$fixed,$head.Length+21090,$tail.Length)
$sha = [System.Security.Cryptography.SHA256]::Create()
try { $digest = [BitConverter]::ToString($sha.ComputeHash($fixed)).Replace('-','') } finally { $sha.Dispose() }
if ($digest -ne $expectedFixed) { throw 'Patched map failed exact digest verification.' }

$pack = Join-Path $runtime 'data-render-lab'
$world = Join-Path $pack 'world'
$dbInit = Join-Path $runtime 'db-init'
foreach ($dir in @($runtime,$pack,$world,$dbInit,(Join-Path $pack 'lib'),(Join-Path $pack 'scripts\lib'),(Join-Path $pack 'monster'),(Join-Path $pack 'npc'),(Join-Path $pack 'migrations'))) {
    New-Item -ItemType Directory -Path $dir | Out-Null
}
[System.IO.File]::WriteAllBytes((Join-Path $world 'render-lab.otbm'),$fixed)
foreach ($pair in @(@('house','houses'),@('monster','monsters'),@('npc','npcs'),@('zones','zones'))) {
    Write-Local (Join-Path $world ("render-lab-"+$pair[0]+".xml")) ('<?xml version="1.0"?><'+$pair[1]+' />')
}
Write-Local (Join-Path $pack 'lib\lib.lua') '-- Render laboratory: no global datapack content.'
& (Join-Path $PSScriptRoot 'fix-render-quest-catalog.ps1')
& (Join-Path $PSScriptRoot 'fix-render-storage.ps1')
# Obtain the exact base config/schema from the compiled image, without starting it.
$tmp = 'render-inspect-'+[Guid]::NewGuid().ToString('N')
$null = Docker-Check create --name $tmp --entrypoint /bin/true $image
try {
    Docker-Check cp "$($tmp):/canary/config.lua" (Join-Path $runtime 'config.lua')
    Docker-Check cp "$($tmp):/canary/schema.sql" (Join-Path $dbInit '01-schema.sql')
} finally {
    # Only the temporary extraction container and its own anonymous volumes.
    Docker-Check rm -v $tmp
}
$dbPass = New-Secret
$rootPass = New-Secret
$loginPass = (New-Secret).Substring(0,16)
$disabledPass = New-Secret
$configPath = Join-Path $runtime 'config.lua'
$config = [System.IO.File]::ReadAllText($configPath)
$settings = [ordered]@{
    useAnyDatapackFolder = 'true'
    dataPackDirectory = '"data-render-lab"'
    coreDirectory = '"data"'
    mapName = '"render-lab"'
    toggleDownloadMap = 'false'
    mapDownloadUrl = '""'
    toggleMapCustom = 'false'
    ip = '"127.0.0.1"'
    bindOnlyGlobalAddress = 'false'
    loginProtocolPort = '7371'
    gameProtocolPort = '7372'
    statusProtocolPort = '7373'
    serverName = '"Render Lab"'
    worldType = '"no-pvp"'
    mysqlHost = '"db"'
    mysqlPort = '3306'
    mysqlUser = '"canary_render"'
    mysqlPass = ('"'+$dbPass+'"')
    mysqlDatabase = '"canary_render"'
    startupDatabaseOptimization = 'false'
    mysqlDatabaseBackup = 'false'
}
foreach ($key in $settings.Keys) {
    $pattern = '(?m)^'+[regex]::Escape($key)+'\s*=[^\r\n]*'
    if ([regex]::Matches($config,$pattern).Count -ne 1) { throw "Unexpected config field: $key. Inspect staged runtime." }
    $config = [regex]::Replace($config,$pattern,($key+' = '+$settings[$key]))
}
Write-Local $configPath $config
# Fresh database only. Disable the schema's default god credential; add one test account.
$sql = @"
UPDATE accounts SET password = SHA1('$disabledPass'), name = 'disabled_schema_account', email = 'disabled@localhost.local' WHERE id = 1;
INSERT INTO accounts (name,email,password,type) VALUES ('renderlab','renderlab@localhost.local',SHA1('$loginPass'),1);
SET @render_account = LAST_INSERT_ID();
INSERT INTO players (name,group_id,account_id,level,vocation,health,healthmax,experience,lookbody,lookfeet,lookhead,looklegs,looktype,mana,manamax,town_id,posx,posy,posz,conditions,cap,sex)
VALUES ('Render Tester',1,@render_account,8,4,185,185,4200,106,95,78,116,128,40,40,1,33,23,7,'',470,1);
"@
Write-Local (Join-Path $dbInit '02-render-seed.sql') $sql
$envText = @"
RENDER_LAB_ROOT=C:/MMORPG/art-lab/server-render
RENDER_DB_PASSWORD=$dbPass
RENDER_DB_ROOT_PASSWORD=$rootPass
"@
Write-Local (Join-Path $runtime 'render.env') $envText
Write-Local (Join-Path $runtime 'login-local.txt') ("Login: renderlab@localhost.local"+[Environment]::NewLine+"Password: "+$loginPass)
$compose = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'docker\docker-compose.render.yml'
Docker-Check compose --env-file (Join-Path $runtime 'render.env') -p mmorpg-render -f $compose config --quiet
Write-Host 'RENDER LAB STAGED'
Write-Host "Runtime: $runtime"
Write-Host "Map SHA256: $digest"
Write-Host 'Temple: 33,23,7 / town 1'
Write-Host 'Compose config validated. No server started. No existing server or DB modified.'
Write-Host 'Keep render.env, config.lua, seed SQL and login-local.txt private.'
