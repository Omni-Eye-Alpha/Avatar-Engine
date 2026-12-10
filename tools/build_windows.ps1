param([string]$GodotVersion = '4.4.1-stable')
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path $PSScriptRoot -Parent)
$root = (Get-Location).Path
$base = "https://github.com/godotengine/godot-builds/releases/download/$GodotVersion"
$work = Join-Path ([System.IO.Path]::GetTempPath()) ('avatar-build-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $editorZip = Join-Path $work 'editor.zip'
    $templatesZip = Join-Path $work 'templates.zip'
    Invoke-WebRequest "$base/Godot_v${GodotVersion}_win64.exe.zip" -OutFile $editorZip
    Invoke-WebRequest "$base/Godot_v${GodotVersion}_export_templates.tpz" -OutFile $templatesZip
    Expand-Archive -LiteralPath $editorZip -DestinationPath "$work/editor"
    Expand-Archive -LiteralPath $templatesZip -DestinationPath "$work/templates"
    $godot = (Get-ChildItem "$work/editor" -Recurse -Filter '*_console.exe' | Select-Object -First 1).FullName
    if (!$godot) { throw 'Godot console editor missing' }
    $versionDir = Join-Path $env:APPDATA ('Godot/export_templates/' + $GodotVersion.Replace('-', '.'))
    New-Item -ItemType Directory -Force $versionDir | Out-Null
    Copy-Item "$work/templates/templates/windows_release_x86_64.exe" $versionDir -Force
    Copy-Item "$work/templates/templates/windows_release_x86_64_console.exe" $versionDir -Force
    # rcedit is needed for Windows Explorer icon and version metadata.
    $rcedit = Join-Path $work 'rcedit.exe'
    Invoke-WebRequest 'https://github.com/electron/rcedit/releases/download/v2.0.0/rcedit-x64.exe' -OutFile $rcedit
    # Godot discovers rcedit from PATH when not configured in editor settings.
    $env:PATH = "$work;$env:PATH"
    python tools/prepare_export.py
    if ($LASTEXITCODE) { throw 'Asset preparation failed' }
    New-Item -ItemType Directory -Force dist | Out-Null
    & $godot --headless --path "$root/project" --editor --import 2>&1 | Tee-Object "$root/dist/import.log"
    if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }
    if (Select-String -Path dist/import.log -Pattern 'SCRIPT ERROR:|Parse Error:') { throw 'Godot script error during import' }
    & $godot --headless --path "$root/project" --export-release 'Windows Desktop' "$root/dist/AvatarEngine.exe" 2>&1 | Tee-Object "$root/dist/export.log"
    if ($LASTEXITCODE -ne 0 -or !(Test-Path dist/AvatarEngine.exe) -or !(Test-Path dist/AvatarEngine.pck)) { throw 'Windows export failed' }
    # Explicit icon patch if Godot did not detect rcedit. PNG converted to ICO in source.
    & $rcedit "$root/dist/AvatarEngine.exe" --set-icon "$root/tools/laurel.ico"
    if ($LASTEXITCODE -ne 0) { throw 'Windows icon patch failed' }
    $console = Get-ChildItem dist -Filter '*.console.exe' | Select-Object -First 1
    if (!$console) { throw 'Export console wrapper missing; cannot validate startup' }
    'OCNO_LIBRARY_MODEL','OCNO_MODEL','OCNO_LIBRARY_SHA','OCNO_CHARACTER_ID' | ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue }
    $proc = Start-Process -FilePath $console.FullName -ArgumentList '--headless','--','--empty-test' -WorkingDirectory "$root/dist" -PassThru -RedirectStandardOutput "$root/dist/empty.log" -RedirectStandardError "$root/dist/empty-error.log"
    if (!$proc.WaitForExit(90000)) { $proc.Kill(); throw 'Empty startup timed out' }
    if ($proc.ExitCode -ne 0 -or !(Select-String -Path dist/empty.log -Pattern 'EMPTY_STARTUP_PASS') -or (Select-String -Path dist/empty-error.log -Pattern 'SCRIPT ERROR:|Parse Error:')) { throw 'Exported empty startup failed' }
    Copy-Item 'Launch Character.ps1',character_library.py,WORKFLOW_HANDOFF.md,WINDOWS_README.txt,DISTRIBUTION_NOTES.txt dist
    # Preserve engine license and third-party notices from the exact Godot tag.
    Invoke-WebRequest "https://raw.githubusercontent.com/godotengine/godot/$GodotVersion/LICENSE.txt" -OutFile dist/GODOT_LICENSE.txt
    Invoke-WebRequest "https://raw.githubusercontent.com/godotengine/godot/$GodotVersion/COPYRIGHT.txt" -OutFile dist/GODOT_COPYRIGHT.txt
    $releaseFiles = Get-ChildItem dist -File | Where-Object { $_.Extension -ne '.log' -and $_.Extension -ne '.zip' -and $_.Name -notlike '*.console.exe' }
    Compress-Archive -LiteralPath $releaseFiles.FullName -DestinationPath dist/Avatar_Engine_Windows_x64_Preview.zip -Force
    Write-Host 'Windows preview ZIP created; live graphics/tracking/OBS testing still required.'
} finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
