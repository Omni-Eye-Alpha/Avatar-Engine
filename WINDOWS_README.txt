AVATAR ENGINE STUDIO — WINDOWS x64 PREVIEW

Status: source port and build configuration, not a verified Windows release.
The GitHub Actions workflow builds an unsigned native Godot executable and
its PCK file, checks exported empty startup and the packed asset payload,
and uploads a Windows preview ZIP only if those checks succeed.

FOR WINDOWS USERS (after successful CI build)
Extract the inner Avatar_Engine_Windows_x64_Preview.zip into a folder.
Double-click AvatarEngine.exe. Keep AvatarEngine.pck alongside the EXE.
No Godot editor or Python is needed to open the empty stage.
Windows SmartScreen may warn about the unsigned binary; obtain a signed,
trusted release before general distribution. Do not bypass security warnings.
VTube Studio is separate for tracking; OBS is separate for stream output.
OBS Browser Source URL: http://127.0.0.1:8765/ on the same computer.
Close other Avatar Engine instances to prevent local port conflicts.

CUSTOM CHARACTER (same rig requirements as the Linux edition)
Install Python 3.11 from python.org, including the py launcher. In PowerShell
opened in the extracted folder, run:
  py -3.11 character_library.py register my_avatar 'C:\Models\my_avatar.glb'
  py -3.11 character_library.py list
  & '.\Launch Character.ps1' -CharacterId my_avatar
If PowerShell policy blocks local scripts, consult your administrator; do not
change system-wide policy. The registry stores only local paths and hashes in
%LOCALAPPDATA%\avatar-engine-studio. No private OcNo models are bundled.

DEVELOPERS
Upload the complete SOURCE package (including hidden .github) to the private
Avatar-Engine repository via Git. From Actions, select Avatar Engine Windows
preview, click Run workflow, and download the artifact only after success.
GitHub wraps the artifact in a ZIP; extract it and then extract the inner ZIP.
Alternatively on Windows, with Python 3.11 available on PATH, run
  pwsh -File tools/build_windows.ps1
The build downloads Godot 4.4.1 and its export templates and rcedit from their
upstream releases. Internet access is required for build, not empty runtime.
The Linux launchers and registry workflow are retained. Verify asset rights
before uploading or distributing. See DISTRIBUTION_NOTES.txt and handoff.
Native rendering, facial tracking, custom GLB, OBS alpha, effects and real
Windows desktop behavior remain unverified until tested on a Windows machine.
