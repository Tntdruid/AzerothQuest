$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$tests = Get-ChildItem -Path $PSScriptRoot -Filter 'test*.lua' -Recurse | Sort-Object FullName
$failed = [System.Collections.Generic.List[string]]::new()

foreach ($test in $tests) {
    Write-Host "--- $($test.FullName)"
    & lua $test.FullName $root
    if ($LASTEXITCODE -ne 0) {
        $failed.Add($test.FullName)
    }
}

if ($failed.Count -gt 0) {
    Write-Error ("Failed tests: " + ($failed -join ', '))
    exit 1
}

Write-Host ("PASS: $($tests.Count) Lua regression tests")
