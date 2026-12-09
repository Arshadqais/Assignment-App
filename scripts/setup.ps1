$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    flutter --version
    if ($LASTEXITCODE -ne 0) { throw 'Install Flutter 3.38.9 and add it to PATH.' }
    py -3 scripts/check_dependencies.py
    if ($LASTEXITCODE -ne 0) { throw 'Install Python 3.10 or newer.' }
    flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency installation failed.' }
    flutter build web --no-web-resources-cdn
    if ($LASTEXITCODE -ne 0) { throw 'Flutter web build failed.' }
} finally {
    Pop-Location
}
