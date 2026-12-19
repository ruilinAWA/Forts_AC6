# Publishable file set only. Leave Workshop-generated metadata in place.
$ErrorActionPreference = 'Stop'
$source = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName
$target = Join-Path (Split-Path -Parent $source) '.build\AC6_main'
if ((Split-Path -Leaf $source) -ne 'AC6_main') { throw "Expected the AC6 development folder" }
if (-not (Test-Path -LiteralPath $target)) {
    New-Item -ItemType Directory -Path $target | Out-Null
}
if ((Get-Item -LiteralPath $target).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Refusing to write through a linked folder'
}
$existing = Get-ChildItem -LiteralPath $target -Recurse -Force
if ($existing | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }) { throw 'Linked target' }
$files = @{}
foreach ($item in @('script.lua','mod.lua','preview.jpg')) {
    $files[$item] = Join-Path $source $item
}
$files['displayname.lua'] = Join-Path $source 'displayname.lua'
$sourceText = Get-Content -LiteralPath $files['script.lua'] -Raw
foreach ($entry in [regex]::Matches($sourceText,'dofile\(path\.\."/([a-z0-9_]+\.lua)"\)')) {
    $name = $entry.Groups[1].Value
    $files[$name] = Join-Path $source $name
}
if (-not $files.ContainsKey('coop.lua')) { throw 'Missing multiplayer module' }
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $source 'media') -File -Recurse) {
    if ($file.Extension -eq '.png' -or $file.Name -in @('fx_mssl.mp3','fx_xma4.mp3','switch_mssl.mp3','switch_xma4.mp3')) {
        $files[$file.FullName.Substring($source.Length+1)] = $file.FullName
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
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest)) | Out-Null
    Copy-Item -LiteralPath $files[$rel] -Destination $dest -Force
    if ((Get-FileHash -LiteralPath $dest).Hash -ne (Get-FileHash -LiteralPath $files[$rel]).Hash) {
        throw "Copy verification failed: $rel"
    }
    $bytes += (Get-Item -LiteralPath $dest).Length
}
Write-Output "$target - $($files.Count) files verified, $bytes bytes"
