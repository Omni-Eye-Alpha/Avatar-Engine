#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" -ne 1 ]; then echo "Usage: bash launch_character_macos.sh CHARACTER_ID" >&2; exit 2; fi
id="$1"
command -v python3 >/dev/null || { echo "Install Python 3.11+ for the character registry." >&2; exit 1; }
python3 -c 'import sys; assert sys.version_info >= (3,11), "Python 3.11+ required"'
profile="$(python3 character_library.py resolve "$id")"
model="$(printf '%s\n' "$profile" | sed -n '1p')"
sha="$(printf '%s\n' "$profile" | sed -n '2p')"
test "$(printf '%s\n' "$profile" | wc -l | tr -d ' ')" = 2
test -f "$model"
[[ "$sha" =~ ^[0-9a-f]{64}$ ]]
app="$PWD/Avatar Engine.app"
exe="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
test -x "$app/Contents/MacOS/$exe"
export OCNO_LIBRARY_MODEL="$model" OCNO_MODEL="$model" OCNO_LIBRARY_SHA="$sha" OCNO_CHARACTER_ID="$id" OCNO_HIFI=1
exec "$app/Contents/MacOS/$exe"
