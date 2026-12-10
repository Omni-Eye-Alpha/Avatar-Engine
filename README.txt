AVATAR ENGINE STUDIO — CHARACTER-FREE STARTER 1
Aureate Scripture Edition | Linux / Bazzite | Derived from approved R7 / R8 Laurel distribution

START HERE
1. Extract this single ZIP into a permanent folder. Open Avatar_Engine_Studio.
2. Run: bash install.sh
   Setup checks the bundled files and creates a separate application menu entry
   named Avatar Engine Studio, using the gold laurel icon. If Godot 4.4+ is absent,
   setup offers a Flatpak installation. Existing personal Avatar Engine entries
   are not replaced.
3. Launch Avatar Engine Studio from the application menu, or run:
      bash launch_preview.sh
   A normal launch starts with NO character. The stage is empty by design.
   Both private OcNo GLB models and the creator's Chibi face atlas are excluded.

LOAD YOUR OWN CHARACTER (existing CLI registry, not automatic rigging)
A compatible, self-contained, already-rigged GLB is required. Python 3.11+ is
needed for registry commands. Do not expect a raw Meshy/Blender/VRM asset to
work without preparing the rig. See WORKFLOW_HANDOFF.md for the exact contract.
From this extracted folder, replacing the example path with your actual file:
  bash launch_preview.sh --register-character my_avatar "$HOME/Models/my_avatar.glb"
  bash launch_preview.sh --list-characters
  bash launch_preview.sh --character my_avatar
Close the app before changing the selected model. A normal shortcut launch
still opens empty; the selected character is not remembered as a default.
Registry records the external path and SHA-256; do not move or overwrite a
registered model. For a revised model, register a new ID. Keep the GLB locally.
The old OcNo/Chibi slot switcher is not exposed in this starter. The supplied
wearable fits are disabled on custom rigs until fitted for that character.
The original Chibi expression code is retained as a reference, but its private
art is not supplied. No automatic custom Chibi support is claimed.

TRACKING / OUTPUT
Enable the public API in a separate VTube Studio installation, connect via the
app (default 127.0.0.1:8001) and authorize the plugin. Recenter with a neutral
face. OBS is optional and separate: use a Browser Source at
http://127.0.0.1:8765/ on the same computer. The app itself is a native Godot
window; only the OBS consumer uses the local HTTP/browser feed. A blank stage
has no character output. Close other Avatar Engine instances first: the local
OBS port is shared. The starter has separate Godot user data, registry, log
and shortcut from the personal edition. No prior build or personal login is
required. Godot is an external dependency, not bundled.

VALIDATION / HANDOFF
  bash launch.sh --check
  bash launch_preview.sh --list-characters
See WORKFLOW_HANDOFF.md for prior decisions, current limits, rigging procedure,
troubleshooting, native test commands and the future GitHub/Windows plan.
This is a Linux starter candidate. Native Godot rendering, custom rig import,
tracking, effect behavior and OBS have not been tested on a recipient machine.
Do not replace your approved personal OcNo archive with this starter.
See DISTRIBUTION_NOTES.txt before sharing or publishing.
