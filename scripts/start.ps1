param([int]$Port = 3000)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    if (-not (Test-Path 'build/web/main.dart.js')) { throw 'Run scripts/setup.ps1 first.' }
    py -3 server.py --port $Port
    if ($LASTEXITCODE -ne 0) { throw 'Assignment Studio exited with an error.' }
} finally {
    Pop-Location
}
