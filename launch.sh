#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
app_dir="$(pwd -P)"
mode="${1:-}"
if [[ -n "$mode" && "$mode" != --check ]]; then echo 'Usage: bash launch.sh [--check] (use launch_preview.sh for normal use)' >&2; exit 2; fi
sha256sum --quiet -c payload.sha256 || { echo 'Avatar Engine Studio integrity failure; extract a fresh copy.' >&2; exit 1; }
export OCNO_HIFI=1
unset OCNO_MODEL
model="${OCNO_LIBRARY_MODEL:-}"
if [[ -n "$model" ]]; then
  expected="${OCNO_LIBRARY_SHA:?Missing registry digest}"
  [[ -f "$model" ]] || { echo 'Registered character file missing.' >&2; exit 1; }
  [[ $(sha256sum -- "$model" | cut -d' ' -f1) == "$expected" ]] || { echo 'Selected character failed verification.' >&2; exit 1; }
  export OCNO_MODEL="$model"
  printf '%s\n' 'Avatar Engine Studio: selected character verified.'
else
  printf '%s\n' 'Avatar Engine Studio: empty stage.'
fi
[[ "$mode" != --check ]] || exit 0
case "${OCNO_RENDERER:-gl_compatibility}" in
  gl_compatibility) args=(--path "$app_dir/project" --rendering-method gl_compatibility) ;;
  mobile) args=(--path "$app_dir/project" --rendering-method mobile --rendering-driver vulkan) ;;
  *) echo 'Invalid OCNO_RENDERER; use gl_compatibility or mobile.' >&2; exit 2 ;;
esac
# A native Godot 4.4+ binary may be supplied explicitly, or installed in PATH.
engine="${GODOT_BIN:-}"
if [[ -z "$engine" && -x "$app_dir/runtime/godot" ]]; then engine="$app_dir/runtime/godot"; fi
if [[ -z "$engine" ]]; then
  for name in godot4 godot; do if command -v "$name" >/dev/null; then engine=$(command -v "$name"); break; fi; done
fi
if [[ -n "$engine" ]]; then
  version=$(
    "$engine" --version 2>/dev/null | head -1
  ) || { echo 'Cannot run the Godot executable.' >&2; exit 1; }
  if [[ "$version" =~ ^4\.([0-9]+) && ${BASH_REMATCH[1]} -ge 4 ]]; then exec "$engine" "${args[@]}"; fi
  echo "Godot 4.4 or newer in the 4.x series is required; detected $version. Trying Flatpak." >&2
fi
# Flatpak metadata version may be absent or not start with a numeric version.
# Query the actual executable, explicitly selecting the installed scope.
if command -v flatpak >/dev/null; then
  for scope in --user --system; do
    if flatpak info "$scope" org.godotengine.Godot >/dev/null 2>&1; then
      version=$(flatpak run "$scope" org.godotengine.Godot --version 2>/dev/null || true)
      if [[ "$version" =~ (^|[[:space:]])4\.([0-9]+) && ${BASH_REMATCH[2]} -ge 4 ]]; then
        local_args=(--share=network --filesystem="$app_dir" --env="OCNO_MODEL=$model" --env="OCNO_LIBRARY_MODEL=$model" --env="OCNO_HIFI=$OCNO_HIFI")
        if [[ -n "$model" ]]; then local_args+=(--filesystem="$(dirname -- "$model"):ro"); fi
        exec flatpak run "$scope" "${local_args[@]}" org.godotengine.Godot "${args[@]}"
      fi
      printf 'Godot Flatpak %s detected but version probe returned: %s\n' "$scope" "$version" >&2
    fi
  done
fi
printf '%s\n' 'Native Godot 4.4+ runtime not found. On Bazzite install it once:' '  flatpak install --user flathub org.godotengine.Godot' 'Then run bash launch_preview.sh again. No browser or server is needed.' >&2
exit 3
