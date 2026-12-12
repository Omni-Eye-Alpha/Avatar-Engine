AVATAR ENGINE STUDIO — macOS UNIVERSAL PREVIEW

Extract the downloaded inner ZIP using Finder, then open Avatar Engine.app.
The Godot runtime is included. No Godot editor or Python is required for
empty-stage startup. Universal 2 targets Apple Silicon and Intel Macs.
This is an ad-hoc signed test build, not Developer ID signed or notarized.
Gatekeeper may reject it; do not disable system security or remove quarantine.
Obtain a trusted signed/notarized release for general public distribution.
The native desktop, Intel execution, tracking, effects and OBS are unverified
until tested on actual Macs.

CUSTOM CHARACTER
Install Python 3.11+ if needed. Close any running Avatar Engine first.
Open Terminal, cd into the extracted "Avatar Engine macOS" directory, then:
  python3 character_library.py register my_avatar "/absolute/path/avatar.glb"
  python3 character_library.py list
  bash launch_character_macos.sh my_avatar
A compatible, self-contained rigged GLB is required. The same registry,
bone and facial target requirements as Windows/Linux apply. The registry
uses XDG_DATA_HOME or ~/.local/share/avatar-engine-studio.
The app settings are local to Godot user:// on macOS.

VTube Studio (separate) is required for live facial tracking. OBS (separate)
can use the browser source http://127.0.0.1:8765/ on the same machine.
Close other Avatar Engine sessions before launching to avoid port conflicts.
No private OcNo model is included. Check asset redistribution permissions
before sharing publicly. See DISTRIBUTION_NOTES.txt and WORKFLOW_HANDOFF.md.

DEVELOPERS
On macOS with Python 3.11+, Xcode command line tools and internet access:
  bash tools/build_macos.sh
Or use the macOS workflow in the private GitHub repository. CI checks the
universal executable, signature, headless empty startup and packed assets.
A passing build does not prove graphical desktop or tracking compatibility.
