# Copies the addon's files to the WoW client and checks each copy's md5.
#
# The same files as the release zip: everything git tracks except tools/, sql/, .git*, icon.* and the Markdown notes.
# Files whose content only differs in line endings (a release installed by the Update Tool has CRLF) are left alone.
# Before copying it says when the client has another version than this folder (the Update Tool may have installed
# the latest release over synced fixes), and after it says when new files were added: those need a full restart of
# World of Warcraft; otherwise /reload is enough.
#
# Usage (from anywhere):
#   powershell -ExecutionPolicy Bypass -File tools/sync_wow.ps1 [-WoW <client folder>] [-Check]
#   -Check only lists what differs and copies nothing.
param(
    [string]$WoW = 'C:\Games\World of Warcraft Min Server',
    [switch]$Check
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$target = Join-Path $WoW 'Interface\AddOns\AzerothQuest'
if (-not (Test-Path (Join-Path $WoW 'Interface\AddOns'))) {
    Write-Error "No Interface\AddOns folder in $WoW"
}

function Get-TocVersion([string]$toc) {
    if (-not (Test-Path $toc)) { return $null }
    $line = Select-String -Path $toc -Pattern '^## Version:\s*(.+)$' | Select-Object -First 1
    if ($line) { return $line.Matches[0].Groups[1].Value.Trim() }
    return $null
}

# Content with line endings made equal, so an LF copy and a CRLF copy of the same file count as the same.
function Get-NormalizedHash([string]$path) {
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $text = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes) -replace "`r`n", "`n"
    $md5 = [System.Security.Cryptography.MD5]::Create()
    return [System.BitConverter]::ToString($md5.ComputeHash([System.Text.Encoding]::GetEncoding(28591).GetBytes($text)))
}

function Get-Md5([string]$path) {
    return (Get-FileHash -Algorithm MD5 -LiteralPath $path).Hash
}

Push-Location $root
try {
    $files = git ls-files | Where-Object {
        $_ -notmatch '^(tools|sql)/' -and $_ -notmatch '(^|/)\.' -and $_ -notmatch '^icon\.' -and
        $_ -notmatch '\.md$'
    }
} finally {
    Pop-Location
}
if (-not $files) { Write-Error 'git ls-files listed no files' }

$here = Get-TocVersion (Join-Path $root 'AzerothQuest.toc')
$there = Get-TocVersion (Join-Path $target 'AzerothQuest.toc')
if ($there -and $there -ne $here) {
    Write-Warning "The client has AzerothQuest $there, this folder $here (the Update Tool may have installed a release)."
}

$changed = [System.Collections.Generic.List[string]]::new()
$added = [System.Collections.Generic.List[string]]::new()
foreach ($file in $files) {
    $source = Join-Path $root $file
    $dest = Join-Path $target $file
    if (-not (Test-Path -LiteralPath $dest)) {
        $added.Add($file)
    } elseif ((Get-NormalizedHash $source) -ne (Get-NormalizedHash $dest)) {
        $changed.Add($file)
    }
}

# Files in the client's folder that this folder does not ship (left by an older version or a full copy). Not
# deleted; only addon code outside tools/ and sql/ is named, as WoW could load it.
$known = @{}
foreach ($file in $files) { $known[($file -replace '/', '\').ToLowerInvariant()] = $true }
$extra = @()
if (Test-Path $target) {
    $extra = Get-ChildItem -LiteralPath $target -Recurse -File | ForEach-Object {
        $_.FullName.Substring($target.Length + 1)
    } | Where-Object { -not $known.ContainsKey($_.ToLowerInvariant()) }
}

foreach ($file in $changed) { Write-Host "changed  $file" }
foreach ($file in $added) { Write-Host "new      $file" }
foreach ($file in $extra) {
    if ($file -match '\.(lua|xml|toc)$' -and $file -notmatch '^(tools|sql)\\') {
        Write-Host "extra    $file (only in the client; left alone)"
    }
}

if ($Check) {
    Write-Host ("{0} changed, {1} new, {2} only in the client." -f $changed.Count, $added.Count, @($extra).Count)
    exit 0
}

$bad = [System.Collections.Generic.List[string]]::new()
foreach ($file in @($changed) + @($added)) {
    $source = Join-Path $root $file
    $dest = Join-Path $target $file
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
    Copy-Item -LiteralPath $source -Destination $dest -Force
    if ((Get-Md5 $source) -ne (Get-Md5 $dest)) { $bad.Add($file) }
}

if ($bad.Count -gt 0) {
    Write-Error ("md5 differs after copying: " + ($bad -join ', '))
}
$count = $changed.Count + $added.Count
if ($count -eq 0) {
    Write-Host "The client is up to date ($here)."
} elseif ($added.Count -gt 0) {
    Write-Host "Copied $count files, md5 checked. New files: restart World of Warcraft completely."
} else {
    Write-Host "Copied $count files, md5 checked. /reload is enough."
}
