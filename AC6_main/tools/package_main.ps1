# Publishable file set only. Leave Workshop-generated metadata in place.
param([switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$source = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName
$repo = Split-Path -Parent $source
if ((Split-Path -Leaf $source) -ne 'AC6_main') { throw 'Expected the AC6_main source folder' }
$mapSource = Join-Path $repo 'AC6_map'
$build = Join-Path $repo '.build'
$target = Join-Path $build 'AC6_main'
$map = Join-Path $build 'AC6_map'
foreach ($dir in $build,$target,$map) {
    if (-not (Test-Path -LiteralPath $dir)) {
        if ($CheckOnly) { throw "Missing build folder $dir" }
        New-Item -ItemType Directory -Path $dir | Out-Null
    }
    if ((Get-Item -LiteralPath $dir).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to write through a linked folder $dir"
    }
}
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
foreach ($module in @('coop','aircraft','jet_layers','strike','combat_ai','orders','cockpit','video','departure','hangar','hangar_catalog','hangar_geometry','hangar_aircraft','hangar_scene','menu','gallery','finale','debrief','console','gear','vitoze_raid','vitoze_radio','vitoze_clips','sipli','sipli_ops','sipli_clips','sipli_radio','bartolomeo','fortress','fortress_clips','fortress_radio')) {
    if (-not $files.ContainsKey("scripts\$module.lua")) { throw "Missing module $module" }
}
# Forts' LuaPlus dialect has tokens that stock Lua 5.1 treats as identifiers.
# Parse the complete runtime before copying any files to the release folder.
foreach ($item in 'mod.lua','displayname.lua','preview.jpg') {
    if (-not (Test-Path -LiteralPath (Join-Path $mapSource $item) -PathType Leaf)) { throw "Missing AC6_map\$item" }
}
if ($env:LUAPLUSC) {
    $luaFiles = @($files.Values | Where-Object { $_ -like '*.lua' })
    $luaFiles += @((Join-Path $mapSource 'mod.lua'),(Join-Path $mapSource 'displayname.lua'))
    & $env:LUAPLUSC -p @luaFiles
    if ($LASTEXITCODE -ne 0) { throw 'Forts LuaPlus syntax check failed' }
    Write-Output "LuaPlusC verified $($luaFiles.Count) Lua files"
}
# Both local and Workshop installs of the release must use Steam's map pack.
$includes = Get-Content -LiteralPath $files['mod.lua'] -Raw
$resolver = Get-Content -LiteralPath $files['scripts\map_assets.lua'] -Raw
if (-not $includes.Contains('Include = {"3858208257","3861990452"}') -or
    -not $resolver.Contains('local mapPackage = "3861990452"')) {
    throw 'Expected Workshop music 3858208257 and map 3861990452'
}
function Test-RetiredHangarAsset([string]$relative) {
    $name = $relative.Replace('\','/')
    return ($name -match '^media/menu/hangar_f16/(aircraft|XMA4|UGB|RCL|solo|formation)\.png$' -or
            $name -match '^media/menu/hangar_ui/(zh|en|ru)/review\.png$' -or
            $name -match '^media/menu/hangar_ui/(base|shade|plan([1-9]|1[0-5])|profile[A-Z0-9]+)\.png$')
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
        '^media/menu/ui/(zh|en|ru)/(campaign4|prep4|gallery[1256])line\.png$' { return $true }
        '^media/menu/ui/(en|ru)/(aircraft\d+|brief|fly|hangar|preview|world)\.png$' { return $true }
        '^media/menu/ui/zh/(chartlabels|leave|retry|return)\.png$' { return $true }
        '^media/menu/m01/zh/(area|bay|bridge|coords|forces|goal|head[01]|level2|stamp|title|weather)\.png$' { return $true }
        '^media/menu/hangar(_f16|_ui)/' { return (Test-RetiredHangarAsset $relative) }
    }
    return $false
}
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $source 'media') -File -Recurse) {
    if (Test-RetiredAsset $file.FullName.Substring($source.Length+1)) { continue }
    # No intermediary movie or fallback frames between the live hangar and the map.
    if ($file.FullName -match '[\\/]menu[\\/]m01[\\/](departure\.ogv|still_(hangar|doors|reveal)\.png|(en|ru)[\\/]sortie_voice\.png)$') { continue }
    # The old frame sequence also contains six PNG overlays. Never ship either.
    if ($file.FullName -match '[\\/]menu[\\/]m01[\\/]motion[\\/]') { continue }
    $briefing = $file.FullName -match '[\\/]menu[\\/](m01[\\/]line[0-5]|m02[\\/]line[1-7]|m03[\\/]line([1-9]|1[0-3])|m04[\\/]line([1-9]|1[0-2]))\.mp3$'
    $briefing = $briefing -or ($file.DirectoryName -eq (Join-Path $source 'media\finale') -and $file.Name -match '^(nimbus|warning|burst|update|mission_clear|report[0-8]|vreport[0-2]|sreport[0-4]|breport[0-2])\.mp3$')
    $briefing = $briefing -or ($file.DirectoryName -eq (Join-Path $source 'media\radio') -and $file.Name -match '^[a-z0-9_]+\.mp3$')
    $menuFx = $file.DirectoryName -eq (Join-Path $source 'media\menu') -and $file.Name -match '^(select|confirm|back|garuda|reveal|wingplane|wingweapon|wingready)\.mp3$'
    $weaponFx = $file.DirectoryName -eq (Join-Path $source 'media\weapons') -and $file.Name -match '^(gun|lock|mssl|xma4|ugb|rcl|tracked|inbound[123])\.mp3$'
    $movie = $file.Extension -eq '.ogv'
    if ($file.Extension -eq '.png' -or $movie -or $briefing -or $weaponFx -or $menuFx -or $file.Name -in @('fx_mssl.mp3','fx_xma4.mp3','switch_mssl.mp3','switch_xma4.mp3','impact.mp3','gameover_1.mp3','gameover_2.mp3')) {
        $files[$file.FullName.Substring($source.Length+1)] = $file.FullName
    }
}
# Check the combined mission assets before packaging their separate roots.
$mapFiles = @{}
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $mapSource 'media') -File -Recurse) {
    $rel = $file.FullName.Substring($mapSource.Length+1)
    if ($rel -notmatch '^media\\((bay|vapor)\\.+\.png|menu\\chart\.png|menu\\m0[1234]\\[^\\]+\.(png|ogv))$') {
        throw "Unexpected map asset $rel"
    }
    if ($files.ContainsKey($rel)) { throw "Duplicate map asset in AC6_main: $rel" }
    $mapFiles[$rel] = $file.FullName
    $files[$rel] = $file.FullName
}
foreach ($required in 'media\bay\barto\overview.png','media\bay\barto\scrub29.png','media\bay\sipli\overview.png','media\menu\m03\orbit.ogv','media\menu\m04\orbit.ogv','media\bay\vitoze\overview.png','media\menu\m01\orbit.ogv','media\menu\m02\orbit.ogv','media\vapor\p0_0.png') {
    if (-not $mapFiles.ContainsKey($required)) { throw "Missing map resource $required" }
}
foreach ($sound in 'select','confirm','back','garuda','reveal','wingplane','wingweapon','wingready') {
    if (-not $files.ContainsKey("media\menu\$sound.mp3")) { throw "Missing menu sound $sound" }
}
foreach ($sound in 'gun','lock','mssl','xma4','ugb','rcl','tracked','inbound1','inbound2','inbound3') {
    if (-not $files.ContainsKey("media\weapons\$sound.mp3")) { throw "Missing weapon sound $sound" }
}
if ($files.Keys -match '^media\\crash\\(land|sea)\d+\.png$') {throw 'Legacy crash frames must stay outside the mod'}
foreach ($part in 'nimbus.ogv','nimbus.mp3','nimbus_surface.png','nimbus0.png','zhthanks.png','enthanks.png','ruthanks.png') {
    if (-not $files.ContainsKey("media\finale\$part")) { throw "Missing finale asset $part" }
}
foreach ($cue in 'warning','burst','mission_clear','update','report0','report1','report2','report3','report4','report5','report6','report7','report8','vreport0','vreport1','vreport2','sreport0','sreport1','sreport2','sreport3','sreport4','breport0','breport1','breport2') {
    if (-not $files.ContainsKey("media\finale\$cue.mp3")) { throw "Missing mission effect $cue" }
}
foreach ($sprite in 'glow','wave','smoke0','smoke1','smoke2','fire0','fire1','fire2','failed') {
    if (-not $files.ContainsKey("media\crash\$sprite.png")) { throw "Missing impact sprite: $sprite" }
}
foreach ($sprite in 'hud_r_barto_sky','hud_r_barto_field','hud_r_barto_monitor','hud_r_barto_shade','hud_alert_warning','hud_alert_full','hud_w_alert_mssl','hud_w_alert_xma4','hud_r_alert_scope') {
    if (-not $files.ContainsKey("media\$sprite.png")) {throw "Missing HUD alert sprite: $sprite"}
}
foreach ($item in @('panel','static','disc','index','search','track','missile') + (0..9)) {
    if (-not $files.ContainsKey("media\f16\pit_$item.png")) { throw "Missing cockpit instrument $item" }
}
foreach ($item in @('_down','_up') + (0..32)) {
    if (-not $files.ContainsKey("media\f16\gear$item.png")) { throw "Missing landing gear state $item" }
}
if (-not $files.ContainsKey('media\cockpit.png')) { throw 'Missing cockpit frame' }
foreach ($item in @('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png','departure_card.png')) {
    if (-not $files.ContainsKey("media\menu\m01\$item")) { throw "Missing briefing asset: $item" }
}
foreach ($item in @('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png','intro.png','departure.png','world.png','forces.png','base.png','city.png','grid.png','orbit.png','ready.png','outro.png') + (1..7 | ForEach-Object { "line$_.mp3" })) {
    if (-not $files.ContainsKey("media\menu\m02\$item")) { throw "Missing Vitoze briefing asset $item" }
}
foreach ($item in @('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png','intro.png','start1.png','start2.png','start3.png','world.png','forces.png','plain.png','front.png','grid.png','orbit.png','ready.png','outro.png') + (1..13 | ForEach-Object { "line$_.mp3" })) {
    if (-not $files.ContainsKey("media\menu\m03\$item")) { throw "Missing Sipli briefing asset $item" }
}
foreach ($item in @('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png','world.png','forces.png','ridge.png','fortress.png','relief.png','start1.png','start2.png','start3.png','grid.png','orbit.png','ready.png','outro.png') + (1..12 | ForEach-Object { "line$_.mp3" })) {
    if (-not $files.ContainsKey("media\menu\m04\$item")) { throw "Missing Bartolomeo briefing asset $item" }
}
foreach ($item in 'mir\body','a10\body','mir\lasm5','mir\gpb5','mir\sffs5','a10\rcl5','a10\faeb5') {
    if (-not $files.ContainsKey("media\$item.png")) { throw "Missing airframe layer $item" }
}
foreach ($item in 'falloff','fadeX','fadeY') {
    if (-not $files.ContainsKey("media\menu\hangar_ui\$item.png")) { throw "Missing hangar mask: $item" }
}
if ($files.Keys -like 'media\menu\hangar_f16\*') {
    throw 'Unexpected pre-rendered hangar artwork'
}
foreach ($item in 'ui\cardInk','ui\playerInk','logbook\map','logbook\sky','logbook\route2','logbook\route3','logbook\here','logbook\stop') {
    if (-not $files.ContainsKey("media\menu\$item.png")) { throw "Missing gallery/menu asset $item" }
}
foreach ($i in 1..15) {
    foreach ($tile in 'pick','slot') {
        if (-not $files.ContainsKey("media\menu\logbook\$tile$i.png")) { throw "Missing gallery tile $tile$i" }
    }
}
foreach ($locale in @('zh','en','ru')) {
    foreach ($item in 'gallery3line','gallery4line','gallery7line','musicbuttons') {
        if (-not $files.ContainsKey("media\menu\ui\$locale\$item.png")) { throw "Missing menu selection $item for $locale" }
    }
    $art = @('battle','results','alive','lost','points','ops')
    foreach ($i in 1..15) { $art += "title$i","caption$i" }
    foreach ($i in 1..6) { $art += "level$i" }
    foreach ($item in $art) {
        if (-not $files.ContainsKey("media\menu\logbook\$locale\$item.png")) { throw "Missing gallery asset $item for $locale" }
    }
    $pages = @('campaignBrief','campaignHead','campaign1','campaign2','campaign3','campaign4','campaign5','aircraft','weapons','unknown','hangar','standby','hint','objective','prep1','prep2','prep3','prep4','prep5','c1','c2','c3','c4','c5','c6')
    if ($locale -ne 'zh') { $pages += @('intro','head','title','goal','brief','info','forces','date','weather') }
    $steps = @(7,10,16,16,10,20)
    for ($i=1; $i -le $steps.Count; $i++) {
        for ($j=1; $j -lt $steps[$i-1]; $j++) { $pages += "c$($i)_$j" }
    }
    foreach ($page in $pages) {
        if (-not $files.ContainsKey("media\menu\m02\$locale\$page.png")) { throw "Missing Vitoze $page for $locale" }
    }
    $pages = @('campaignBrief','campaignHead','campaign1','campaign2','campaign3','campaign4','campaign5','aircraft','weapons','unknown','hangar','standby','hint','flight','objective0','objective1','objective2','objective3','objective4','objective5','prep1','prep2','prep3','prep4','prep5','prep6')
    if ($locale -ne 'zh') { $pages += @('intro','head','title','goal1','goal2','goal3','start','select','brief','info','forces','date','weather') }
    $steps = @(6,16,13,11,16,17,15,11,16,11,12,4)
    for ($i=1; $i -le $steps.Count; $i++) {
        $pages += "c$i"
        for ($j=1; $j -lt $steps[$i-1]; $j++) { $pages += "c$($i)_$j" }
    }
    foreach ($page in $pages) {
        if (-not $files.ContainsKey("media\menu\m03\$locale\$page.png")) { throw "Missing Sipli $page for $locale" }
    }
    $pages = @('brief','hint','intro','aircraft','weapons','hangar','standby','unknown','head','flight')
    $pages += 0..5 | ForEach-Object { "objective$_" }
    $pages += 1..6 | ForEach-Object { "prep$_" }
    $pages += 1..5 | ForEach-Object { "campaign$_" }
    if ($locale -ne 'zh') { $pages += @('campaignBrief','info','forces','date','weather') }
    $steps = @(9,13,8,13,18,25,17,12,17,21,13,15)
    for ($i=1; $i -le $steps.Count; $i++) {
        $pages += "c$i"
        for ($j=1; $j -lt $steps[$i-1]; $j++) { $pages += "c$($i)_$j" }
    }
    foreach ($page in $pages) {
        if (-not $files.ContainsKey("media\menu\m04\$locale\$page.png")) { throw "Missing Bartolomeo $page for $locale" }
    }
    foreach ($n in 0..4) {
        if (-not $files.ContainsKey("media\finale\${locale}sreport$n.png")) { throw "Missing Sipli debrief line $n for $locale" }
    }
    foreach ($n in 0..2) {
        if (-not $files.ContainsKey("media\finale\$($locale)vreport$n.png")) { throw "Missing Vitoze debrief line $n for $locale" }
    }
    if (-not $files.ContainsKey("media\finale\$($locale)vitoze.png")) { throw "Missing Vitoze results for $locale" }
    foreach ($page in 'panel4','barto','licenses','failed_ops','breport0','breport1','breport2') {
        if (-not $files.ContainsKey("media\finale\$locale$page.png")) { throw "Missing Bartolomeo result $page for $locale" }
    }
    foreach ($mission in 'm02','m03','m04') {
        if (-not $files.ContainsKey("media\menu\$mission\$locale\choose.png")) { throw "Missing $mission aircraft selection for $locale" }
    }
    foreach ($panel in @('aircraft','weapons','choose','unknown','unowned','unsupported','standby','solo','deploy_buttons','deploy_question','deploy_order','wing','pilot',
                         'aircraftLabel','weaponLabel','selectLabel','balance','statusLabel','recordLabel','paintLabel','armsLabel','leadLabel','wingLabel','camera','display')) {
        if (-not $files.ContainsKey("media\menu\hangar_ui\$locale\$panel.png")) { throw "Missing $panel for $locale" }
    }
}
foreach ($rel in $mapFiles.Keys) { $files.Remove($rel) }
foreach ($item in 'mod.lua','displayname.lua','preview.jpg') { $mapFiles[$item] = Join-Path $mapSource $item }
function Test-BuildFolder([string]$folder, [hashtable]$manifest) {
    foreach ($entry in Get-ChildItem -LiteralPath $folder -Recurse -Force) {
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked target $entry" }
        if ($entry.PSIsContainer) { continue }
        $rel = $entry.FullName.Substring($folder.Length+1)
        if (-not $manifest.ContainsKey($rel) -and $rel -notin @('publishedfileid.lua','itemversion.lua')) {
            throw "Unexpected build file $folder\$rel. Keep a backup and start with an empty .build folder."
        }
    }
}
function Sync-AC6Package([string]$folder, [hashtable]$manifest) {
    $bytes = 0L
    foreach ($rel in $manifest.Keys) {
        $dest = Join-Path $folder $rel
        $hash = (Get-FileHash -LiteralPath $manifest[$rel]).Hash
        if (-not (Test-Path -LiteralPath $dest -PathType Leaf) -or (Get-FileHash -LiteralPath $dest).Hash -ne $hash) {
            if ($CheckOnly) { throw "Missing or different release file $dest" }
            [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest)) | Out-Null
            Copy-Item -LiteralPath $manifest[$rel] -Destination $dest -Force
            if ((Get-FileHash -LiteralPath $dest).Hash -ne $hash) { throw "Copy verification failed: $dest" }
        }
        $bytes += (Get-Item -LiteralPath $dest).Length
    }
    Write-Output "$folder - $($manifest.Count) files verified, $bytes bytes"
}
Test-BuildFolder $map $mapFiles
Test-BuildFolder $target $files
Sync-AC6Package $map $mapFiles
Sync-AC6Package $target $files
