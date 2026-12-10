#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
if [[ "${1:-}" == --list-characters ]]; then exec python3 character_library.py list; fi
if [[ "${1:-}" == --register-character ]]; then shift; exec python3 character_library.py register "$@"; fi
root="${XDG_DATA_HOME:-$HOME/.local/share}/avatar-engine-studio"
mkdir -p "$root"
exec 9>"$root/launch.lock"
flock -n 9 || { echo 'Close Avatar Engine first.' >&2; exit 1; }
sha256sum --quiet -c payload.sha256 || { echo 'ZIP integrity check failed. Extract a fresh copy.' >&2; exit 1; }
unset OCNO_MODEL OCNO_LIBRARY_MODEL OCNO_LIBRARY_SHA OCNO_CHARACTER_ID
if [[ "${1:-}" == --character ]]; then
    [[ $# == 2 ]] || { echo 'Usage: launch_preview.sh --character ID' >&2; exit 2; }
    profile="$(python3 character_library.py resolve "$2")"
    export OCNO_LIBRARY_MODEL="${profile%$'\n'*}"
    export OCNO_LIBRARY_SHA="${profile##*$'\n'}"
    export OCNO_CHARACTER_ID="$2"
elif [[ $# != 0 ]]; then
    echo "Usage: bash launch_preview.sh [--character ID | --list-characters | --register-character ID FILE.glb]" >&2
    exit 2
fi
export OCNO_HIFI=1
printf '%s\n' 'Avatar Engine Studio — opens empty unless a registered character is selected.'
bash launch.sh 2>&1 | tee "$root/studio.log"
