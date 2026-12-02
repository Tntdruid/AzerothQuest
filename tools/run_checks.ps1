# Runs every guide check against the server data (tools/guides/check_*) and prints each one's summary.
# The checks load the server data on their own, so they run side by side. Full output goes to a log
# folder; a check with findings is listed at the end. Some findings are expected and reviewed (dungeon
# entrances, scripted objectives): see each check's own description.
#
# Usage (from anywhere):
#   powershell -ExecutionPolicy Bypass -File tools/run_checks.ps1 [-Core D:\azerothcore-wotlk] [-Dbc <dbc dir>]
#       [-Questie <QuestieAzeroth folder>] [-Only objectives,waypoints]
param(
    [string]$Core = 'D:\azerothcore-wotlk',
    [string]$Dbc = '',
    [string]$Questie = 'C:\Games\World of Warcraft Min Server\Interface\AddOns\QuestieAzeroth',
    [string[]]$Only = @()
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
if (-not $Dbc) { $Dbc = Join-Path $Core 'env\dist\bin\dbc' }
$logs = Join-Path ([System.IO.Path]::GetTempPath()) 'AzerothQuest-checks'
New-Item -ItemType Directory -Force -Path $logs | Out-Null

# check_server_waypoints reads the guides' pickup and turn-in waypoints from a dump.
$waypoints = Join-Path $logs 'waypoints.tsv'
Push-Location $root
try {
    & lua tools/guides/dump_guide_waypoints.lua | Out-File -FilePath $waypoints -Encoding utf8
} finally {
    Pop-Location
}

$checks = [ordered]@{
    'waypoints'        = @('python', '-I', 'tools/guides/check_server_waypoints.py', $Core, $Dbc, $waypoints)
    'objectives'       = @('python', '-I', 'tools/guides/check_server_objectives.py', $Core, $Dbc)
    'single-objective' = @('python', '-I', 'tools/guides/check_objective_waypoints.py', $Core, $Dbc)
    'levels'           = @('python', '-I', 'tools/guides/check_quest_levels.py', $Core, $Dbc)
    'quest-tools'      = @('python', '-I', 'tools/guides/check_quest_tools.py', $Core, $Dbc)
    'factions'         = @('python', '-I', 'tools/guides/check_giver_factions.py', $Core, $Dbc)
    'prerequisites'    = @('python', '-I', 'tools/guides/check_prerequisites.py', $Core, $Dbc, $Questie)
    'dungeons'         = @('python', '-I', 'tools/guides/check_dungeon_quests.py', $Core, $Dbc)
    'innkeepers'       = @('python', '-I', 'tools/guides/check_innkeepers.py', $Core, $Dbc)
    'coverage'         = @('python', '-I', 'tools/guides/check_zone_coverage.py', $Core, $Dbc)
}
if (Test-Path $Questie) {
    $checks['chains'] = @('lua', 'tools/guides/check_quest_chains.lua', $Questie)
}
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })  # -File passes "a,b" as one string
if ($Only.Count -gt 0) {
    foreach ($name in @($checks.Keys)) {
        if ($Only -notcontains $name) { $checks.Remove($name) }
    }
}

$jobs = foreach ($name in $checks.Keys) {
    $command = $checks[$name]
    $log = Join-Path $logs "$name.log"
    Start-Job -Name $name -ArgumentList $root, $command, $log -ScriptBlock {
        param($root, $command, $log)
        Set-Location $root
        $exe, $arguments = $command
        # UTF-8, not the UTF-16 that *> writes in Windows PowerShell, so the logs can be searched.
        & $exe @arguments 2>&1 | ForEach-Object { "$_" } | Out-File -FilePath $log -Encoding utf8
        $LASTEXITCODE
    }
}
$jobs | Wait-Job | Out-Null

$withFindings = [System.Collections.Generic.List[string]]::new()
foreach ($job in $jobs) {
    $code = Receive-Job $job | Select-Object -Last 1
    $log = Join-Path $logs "$($job.Name).log"
    Write-Host "--- $($job.Name) (exit $code)"
    # Summary lines only: findings are listed as "  - ..." and kept in the log.
    Get-Content $log | Where-Object { $_ -and $_ -notmatch '^\s' } | Select-Object -Last 6 | ForEach-Object { Write-Host "    $_" }
    if ($code -ne 0) { $withFindings.Add($job.Name) }
}
$jobs | Remove-Job

Write-Host ''
Write-Host "Full output: $logs"
if ($withFindings.Count -gt 0) {
    Write-Host ("Checks with findings: " + ($withFindings -join ', '))
    exit 1
}
Write-Host "PASS: $($checks.Count) checks without findings"
