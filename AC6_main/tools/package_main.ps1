# Publishable file set only. Leave Workshop-generated metadata in place.
param([switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$source = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName
$target = Join-Path (Split-Path -Parent $source) '.build\AC6_main'
if ((Split-Path -Leaf $source) -ne 'AC6_main') { throw "Expected the AC6 development folder" }
if (-not (Test-Path -LiteralPath $target)) {
    if ($CheckOnly) { throw 'Release folder not installed' }
    New-Item -ItemType Directory -Path $target | Out-Null
}
if ((Get-Item -LiteralPath $target).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Refusing to write through a linked folder'
}
$existing = Get-ChildItem -LiteralPath $target -Recurse -Force
if ($existing | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }) { throw 'Linked target' }
$files = @{}
foreach ($item in @('script.lua','mod.lua','preview.jpg','db\sprites.lua')) {
    $files[$item] = Join-Path $source $item
}
$files['displayname.lua'] = Join-Path $source 'displayname.lua'
$sourceText = Get-Content -LiteralPath $files['script.lua'] -Raw
foreach ($entry in [regex]::Matches($sourceText,'dofile\(path\.\."/(scripts/[a-z0-9_]+\.lua)"\)')) {
    $name = $entry.Groups[1].Value.Replace('/','\')
    $files[$name] = Join-Path $source $name
    if (-not (Test-Path -LiteralPath $files[$name] -PathType Leaf)) { throw "Missing $name" }
}
foreach ($module in @('coop','combat_ai','orders','cockpit','video','departure','hangar','hangar_catalog','menu','finale','debrief','console')) {
    if (-not $files.ContainsKey("scripts\$module.lua")) { throw "Missing module $module" }
}
# Forts' LuaPlus dialect has tokens that stock Lua 5.1 treats as identifiers.
# Parse the complete runtime before copying any files to the release folder.
if ($env:LUAPLUSC) {
    $luaFiles = @($files.Values | Where-Object { $_ -like '*.lua' })
    & $env:LUAPLUSC -p @luaFiles
    if ($LASTEXITCODE -ne 0) { throw 'Forts LuaPlus syntax check failed' }
    Write-Output "LuaPlusC verified $($luaFiles.Count) Lua files"
}
function Test-RetiredAsset([string]$relative) {
    # Keep archived generator output in development only. Match the old
    # flat menu separately from its localized replacements and hangar.
    switch -Regex ($relative.Replace('\','/')) {
        '^media/finale/(bridge(\.ogv|\.mp3|(_surface|[0-2])\.png)|(zh|en|ru)film1[78]\.png)$' { return $true }
        '^media/(sky|cumulus|hud_w_clear|hud_w_rank_[abs])\.png$' { return $true }
        '^media/bay/(beam|city|facade|skyline|trees|water)\d+\.png$' { return $true }
        '^media/menu/(hangar|jet([2-9]|1[0-5])|brief|buttons|confirm|help|hint|locked|mssl|next|no|online|prev|records|select|songlist|stats|world|xma4|yes)\.png$' { return $true }
        '^media/menu/(bgm|caption|maplevel|records|song|title|val)\d+\.png$' { return $true }
        '^media/menu/(audio|campaign|difficulty|gallery|loadout|main|options|prep)(_head|\d+[hs]?)\.png$' { return $true }
        '^media/menu/ui/(zh|en|ru)/(confirm|credits|help[12][12]|prep_head|loadout_head|val(11|12|2[0-6])|main[56](line|h|s)?|loadout[12](line|h|s)?)\.png$' { return $true }
        '^media/menu/ui/(zh|en|ru)/(campaign4|prep4|gallery[1-6])line\.png$' { return $true }
        '^media/menu/ui/(en|ru)/(aircraft\d+|brief|fly|hangar|preview|world)\.png$' { return $true }
        '^media/menu/ui/zh/(chartlabels|leave|retry|return)\.png$' { return $true }
        '^media/menu/m01/zh/(area|bay|bridge|coords|forces|goal|head[01]|level2|stamp|title|weather)\.png$' { return $true }
        '^media/menu/hangar_ui/plan1\.png$' { return $true }
    }
    return $false
}
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $source 'media') -File -Recurse) {
    if (Test-RetiredAsset $file.FullName.Substring($source.Length+1)) { continue }
    # No intermediary video or video fallback frames on the static deployment page.
    if ($file.FullName -match '[\\/]menu[\\/]m01[\\/](departure\.ogv|still_(hangar|doors|reveal)\.png|(en|ru)[\\/]sortie_voice\.png)$') { continue }
    # The old frame sequence also contains six PNG overlays. Never ship either.
    if ($file.FullName -match '[\\/]menu[\\/]m01[\\/]motion[\\/]') { continue }
    $briefing = $file.FullName -match '[\\/]menu[\\/]m01[\\/]line[0-5]\.mp3$'
    $briefing = $briefing -or ($file.DirectoryName -eq (Join-Path $source 'media\finale') -and $file.Name -match '^(nimbus|warning|burst|update|success|report[0-8])\.mp3$')
    $briefing = $briefing -or ($file.DirectoryName -eq (Join-Path $source 'media\radio') -and $file.Name -match '^[a-z0-9_]+\.mp3$')
    $menuFx = $file.DirectoryName -eq (Join-Path $source 'media\menu') -and $file.Name -match '^(select|confirm|back|garuda|reveal)\.mp3$'
    $weaponFx = $file.DirectoryName -eq (Join-Path $source 'media\weapons') -and $file.Name -match '^(gun|lock|mssl|xma4|tracked|inbound[123])\.mp3$'
    $movie = $file.Extension -eq '.ogv'
    if ($file.Extension -eq '.png' -or $movie -or $briefing -or $weaponFx -or $menuFx -or $file.Name -in @('fx_mssl.mp3','fx_xma4.mp3','switch_mssl.mp3','switch_xma4.mp3','impact.mp3','gameover_1.mp3','gameover_2.mp3')) {
        $files[$file.FullName.Substring($source.Length+1)] = $file.FullName
    }
}
foreach ($sound in 'select','confirm','back','garuda','reveal') {
    if (-not $files.ContainsKey("media\menu\$sound.mp3")) { throw "Missing menu sound $sound" }
}
foreach ($sound in 'gun','lock','mssl','xma4','tracked','inbound1','inbound2','inbound3') {
    if (-not $files.ContainsKey("media\weapons\$sound.mp3")) { throw "Missing weapon sound $sound" }
}
if ($files.Keys -match '^media\\crash\\(land|sea)\d+\.png$') {throw 'Legacy crash frames must stay outside the mod'}
foreach ($part in 'nimbus.ogv','nimbus.mp3','nimbus_surface.png','nimbus0.png','zhthanks.png','enthanks.png','ruthanks.png') {
    if (-not $files.ContainsKey("media\finale\$part")) { throw "Missing finale asset $part" }
}
foreach ($cue in 'warning','burst','success','update','report0','report1','report2','report3','report4','report5','report6','report7','report8') {
    if (-not $files.ContainsKey("media\finale\$cue.mp3")) { throw "Missing mission effect $cue" }
}
foreach ($sprite in 'glow','wave','smoke0','smoke1','smoke2','fire0','fire1','fire2','failed') {
    if (-not $files.ContainsKey("media\crash\$sprite.png")) { throw "Missing impact sprite: $sprite" }
}
foreach ($sprite in 'hud_alert_warning','hud_alert_full','hud_w_alert_mssl','hud_w_alert_xma4','hud_r_alert_scope') {
    if (-not $files.ContainsKey("media\$sprite.png")) {throw "Missing HUD alert sprite: $sprite"}
}
foreach ($item in @('panel','static','disc','index','search','track','missile') + (0..9)) {
    if (-not $files.ContainsKey("media\f16\pit_$item.png")) { throw "Missing cockpit instrument $item" }
}
if (-not $files.ContainsKey('media\cockpit.png')) { throw 'Missing cockpit frame' }
foreach ($item in @('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png','departure_card.png')) {
    if (-not $files.ContainsKey("media\menu\m01\$item")) { throw "Missing briefing asset: $item" }
}
foreach ($item in @('aircraft.png','XMA4.png','UGB.png','RCL.png','formation.png','solo.png')) {
    if (-not $files.ContainsKey("media\menu\hangar_f16\$item")) { throw "Missing F-16 hangar asset: $item" }
}
if ($files.Keys -like 'media\menu\hangar_f16\*.ogv' -or $files.ContainsKey('media\menu\hangar_f16\screen.png')) {
    throw "The static F-16 hangar must not ship a movie or its playback surface"
}
foreach ($locale in @('zh','en','ru')) {
    foreach ($panel in @('aircraft','weapons','unknown','unowned','unsupported','standby','solo','deploy_buttons','deploy_question','deploy_order','wing','pilot')) {
        if (-not $files.ContainsKey("media\menu\hangar_ui\$locale\$panel.png")) { throw "Missing $panel for $locale" }
    }
}
foreach ($f in $existing) {
    if ($f.PSIsContainer) { continue }
    $rel = $f.FullName.Substring($target.Length+1)
    if (-not $files.ContainsKey($rel) -and $rel -notin @('publishedfileid.lua','itemversion.lua')) {
        throw "Unexpected release file, left untouched: $rel"
    }
}
$bytes = 0L
foreach ($rel in $files.Keys) {
    $dest = Join-Path $target $rel
    if ($CheckOnly) {
        $item = Get-Item -LiteralPath $dest
        $bytes += $item.Length
        if (($rel -like '*.lua' -or $rel -eq 'media\cockpit.png' -or $rel -like 'media\f16\pit_*.png' -or $rel -like 'media\radio\*' -or $rel -like 'media\weapons\*' -or $rel -like 'media\finale\*' -or $rel -like 'media\crash\*' -or $rel -like 'media\hud*alert*.png' -or $rel -like 'media\menu\hangar_ui\*' -or $rel -like 'media\menu\ui\*\confirm.png' -or $rel -like 'media\menu\hangar_f16\*' -or $rel -like 'media\menu\*.mp3' -or $rel -like 'media\menu\m01\*') -and
            (Get-FileHash -LiteralPath $dest).Hash -ne (Get-FileHash -LiteralPath $files[$rel]).Hash) { throw "Different release file $rel" }
        continue
    }
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest)) | Out-Null
    Copy-Item -LiteralPath $files[$rel] -Destination $dest -Force
    if ((Get-FileHash -LiteralPath $dest).Hash -ne (Get-FileHash -LiteralPath $files[$rel]).Hash) {
        throw "Copy verification failed: $rel"
    }
    $bytes += (Get-Item -LiteralPath $dest).Length
}
Write-Output "$target - $($files.Count) files verified, $bytes bytes"
