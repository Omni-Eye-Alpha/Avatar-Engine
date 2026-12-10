param([Parameter(Mandatory=$true)][string]$CharacterId)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
if (Get-Process -Name AvatarEngine -ErrorAction SilentlyContinue) { throw 'Close Avatar Engine before switching characters.' }
# Python is required only for the existing custom character registry, not empty startup.
$profile = @(py -3.11 character_library.py resolve $CharacterId)
if ($LASTEXITCODE -ne 0 -or $profile.Count -ne 2) { throw 'Character resolution failed. Register a compatible GLB first.' }
$env:OCNO_LIBRARY_MODEL = $profile[0]
$env:OCNO_MODEL = $profile[0]
$env:OCNO_LIBRARY_SHA = $profile[1]
$env:OCNO_CHARACTER_ID = $CharacterId
$env:OCNO_HIFI = '1'
try { Start-Process -FilePath (Join-Path $PSScriptRoot 'AvatarEngine.exe') -Wait }
finally { 'OCNO_LIBRARY_MODEL','OCNO_MODEL','OCNO_LIBRARY_SHA','OCNO_CHARACTER_ID','OCNO_HIFI' | ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue } }
