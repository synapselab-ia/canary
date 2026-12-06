param([switch]$Launch)
$ErrorActionPreference = 'Stop'
$source = 'C:\MMORPG\otclient'
$target = 'C:\MMORPG\art-lab\client-render'
$profile = 'C:\MMORPG\art-lab\profile-render'
$exe = 'C:\MMORPG\client-runtime\otclient_dx_x64.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Client executable not found: $exe" }
if ((Test-Path -LiteralPath $target) -or (Test-Path -LiteralPath $profile)) { throw 'Lab target or profile already exists. Inspect it; do not overwrite.' }
foreach ($part in @('init.lua','data','modules','modules\game_shaders\shaders.lua','modules\game_shaders\shaders\fragment')) {
    if (!(Test-Path -LiteralPath (Join-Path $source $part))) { throw "Missing source: $part" }
}
$sourceLua = Join-Path $source 'modules\game_shaders\shaders.lua'
$originalHash = (Get-FileHash -LiteralPath $sourceLua).Hash
$lua = [System.IO.File]::ReadAllText($sourceLua)
$anchor = "(?m)^([ \t]*name = 'Map - Default',\r?\n[ \t]*frag = nil\r?\n\}, \{)"
if ([regex]::Matches($lua,$anchor).Count -ne 1) { throw 'Unexpected shader registry; no files copied.' }
$entry = @'

    name = 'Map - Art Lab Grade',
    frag = 'shaders/fragment/art_lab_grade.frag'
}, {
'@
$patched = [regex]::Replace($lua,$anchor,('$1'+$entry))
if ($patched -eq $lua) { throw 'Shader registry patch failed.' }

$parts = @('data','modules')
if (Test-Path -LiteralPath (Join-Path $source 'mods') -PathType Container) { $parts += 'mods' }
$total = 0L
foreach ($part in $parts) {
    $total += (Get-ChildItem -LiteralPath (Join-Path $source $part) -Recurse -File -Force | Measure-Object Length -Sum).Sum
}
if ((Get-PSDrive C).Free -lt ($total + 10GB)) { throw 'Not enough free disk space for isolated copy plus 10 GiB reserve.' }
New-Item -ItemType Directory -Path $target | Out-Null
New-Item -ItemType Directory -Path $profile | Out-Null
Copy-Item -LiteralPath (Join-Path $source 'init.lua') -Destination (Join-Path $target 'init.lua')
foreach ($part in $parts) {
    & robocopy (Join-Path $source $part) (Join-Path $target $part) /E /XJ /R:1 /W:1 /NFL /NDL /NP
    if ($LASTEXITCODE -ge 8) { throw "Copy failed ($LASTEXITCODE): $part. Inspect isolated target; no automatic deletion." }
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $target 'modules\game_shaders\shaders.lua'),$patched,$utf8)
$shader = @'
uniform sampler2D u_Tex0;
varying vec2 v_TexCoord;

void main()
{
    vec4 base = texture2D(u_Tex0, v_TexCoord);
    vec3 c = base.rgb;
    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = mix(vec3(luma), c, 0.94);
    c = c + (c - vec3(0.5)) * 0.045 * (4.0 * c * (1.0 - c));
    c += vec3(0.018, 0.006, -0.012) * smoothstep(0.45, 0.9, luma);
    c += vec3(-0.006, 0.0, 0.012) * (1.0 - smoothstep(0.08, 0.45, luma)) * smoothstep(0.0, 0.12, luma);
    gl_FragColor = vec4(clamp(c, 0.0, 1.0), base.a);
}
'@
[System.IO.File]::WriteAllText((Join-Path $target 'modules\game_shaders\shaders\fragment\art_lab_grade.frag'),$shader,$utf8)
if ((Get-FileHash -LiteralPath $sourceLua).Hash -ne $originalHash) { throw 'Original shader registry changed during setup. Inspect before launch.' }
Write-Host "Working directory: $target"
Write-Host "Profile: $profile"
Write-Host "Executable: $exe"
Write-Host 'No original client files or server configuration modified by this script.'
Write-Host 'First launch: verify the isolated client log and profile before entering credentials.'
if ($Launch) {
    Start-Process -FilePath $exe -WorkingDirectory $target -ArgumentList "--user-dir=$profile"
}
