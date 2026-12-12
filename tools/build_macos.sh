#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
version="4.4.1-stable"
base="https://github.com/godotengine/godot-builds/releases/download/$version"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
out="$root/dist/macos"
mkdir -p "$out" "$work/source"
cp -R project tools "$work/source/"
stage="$work/source"
rm -rf "$stage/project/.godot" "$stage/project/portable_raw"
curl --fail --location --retry 3 "$base/Godot_v"$version"_macos.universal.zip" -o "$work/editor.zip"
curl --fail --location --retry 3 "$base/Godot_v"$version"_export_templates.tpz" -o "$work/templates.tpz"
ditto -x -k "$work/editor.zip" "$work/editor"
godot="$(find "$work/editor" -type f -path '*/Contents/MacOS/Godot' -print -quit)"
test -n "$godot" && test -x "$godot"
templates="$HOME/Library/Application Support/Godot/export_templates/4.4.1.stable"
mkdir -p "$templates"
unzip -p "$work/templates.tpz" templates/macos.zip > "$templates/macos.zip"
unzip -tq "$templates/macos.zip"
python3 "$stage/tools/prepare_export.py"
python3 - "$stage/project" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
studio = p / "studio.gd"
s = studio.read_text()
old = 'if OS.has_feature("windows") and not OS.has_feature("editor"):'
assert s.count(old) == 1, "Review exported asset test before building"
s = s.replace(old, 'if not OS.has_feature("editor"):')
old = 'or OS.get_name() == "Windows"'
assert s.count(old) == 1, "Review fidelity default before building"
s = s.replace(old, 'or OS.get_name() in ["Windows", "macOS"]')
studio.write_text(s)
project = p / "project.godot"
config = project.read_text()
assert config.count("[rendering]") == 1
config = config.replace("[rendering]", "[rendering]\ntextures/vram_compression/import_etc2_astc=true\ntextures/vram_compression/import_s3tc_bptc=true")
project.write_text(config)
preset = p / "export_presets.cfg"
with preset.open("a") as f:
    f.write("""
[preset.1]
name="macOS Universal"
platform="macOS"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="portable_raw/*.bin,portable_raw/*/*.bin"
exclude_filter="tests/*"
export_path=""
script_export_mode=2

[preset.1.options]
custom_template/debug=""
custom_template/release=""
application/bundle_identifier="org.avatarengine.studio"
application/icon="res://ui/laurel_wreath.png"
application/short_version="1.0.0"
application/version="1.0.0"
application/min_macos_version_arm64="11.0"
application/min_macos_version_x86_64="10.15"
binary_format/architecture="universal"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=true
codesign/codesign=1
codesign/identity=""
notarization/notarization=0
""")
PY
"$godot" --headless --path "$stage/project" --editor --import 2>&1 | tee "$out/import.log"
if grep -E 'SCRIPT ERROR:|Parse Error:' "$out/import.log"; then exit 1; fi
package="$work/Avatar Engine macOS"
mkdir -p "$package"
app="$package/Avatar Engine.app"
"$godot" --headless --path "$stage/project" --export-release 'macOS Universal' "$app" 2>&1 | tee "$out/export.log"
test -d "$app"
if grep -E 'SCRIPT ERROR:|Parse Error:' "$out/export.log"; then exit 1; fi
exe_name="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
binary="$app/Contents/MacOS/$exe_name"
test -x "$binary"
lipo "$binary" -verify_arch arm64 x86_64
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
unset OCNO_LIBRARY_MODEL OCNO_MODEL OCNO_LIBRARY_SHA OCNO_CHARACTER_ID
python3 - "$binary" "$out/empty.log" <<'PY'
import subprocess, sys
from pathlib import Path
with open(sys.argv[2], 'wb') as log:
    p = subprocess.run([sys.argv[1], '--headless', '--', '--empty-test'], stdout=log, stderr=subprocess.STDOUT, timeout=90)
text = Path(sys.argv[2]).read_text(errors='replace')
print(text)
assert p.returncode == 0 and 'EMPTY_STARTUP_PASS' in text and 'SCRIPT ERROR:' not in text and 'Parse Error:' not in text, "Exported empty stage/packed assets failed"
PY
cp character_library.py WORKFLOW_HANDOFF.md DISTRIBUTION_NOTES.txt "$package/"
cp tools/MACOS_README.txt tools/launch_character_macos.sh "$package/"
chmod +x "$package/launch_character_macos.sh"
curl --fail --location --retry 3 "https://raw.githubusercontent.com/godotengine/godot/$version/LICENSE.txt" -o "$package/GODOT_LICENSE.txt"
curl --fail --location --retry 3 "https://raw.githubusercontent.com/godotengine/godot/$version/COPYRIGHT.txt" -o "$package/GODOT_COPYRIGHT.txt"
zip="$out/Avatar_Engine_macOS_Universal_Preview.zip"
rm -f "$zip"
ditto -c -k --sequesterRsrc --keepParent "$package" "$zip"
unzip -tq "$zip"
shasum -a 256 "$zip" > "$zip.sha256"
echo "macOS universal preview packaged. Desktop, tracking and OBS testing and notarization remain outstanding."
