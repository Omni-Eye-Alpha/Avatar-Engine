#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
app_dir="$(pwd -P)"
for tool in bash sha256sum flock tee; do
  command -v "$tool" >/dev/null || { echo "Missing system utility: $tool" >&2; exit 1; }
done
env -u OCNO_MODEL -u OCNO_LIBRARY_MODEL -u OCNO_LIBRARY_SHA bash launch.sh --check
# Desktop entry arguments support spaces; reject uncommon characters rather than writing an unsafe entry.
safe_path='^[A-Za-z0-9/._ ()-]+$'
if [[ ! "$app_dir" =~ $safe_path ]]; then
  echo 'Please move this folder to a simple path such as ~/Applications/Avatar_Engine.' >&2; exit 1
fi
have_runtime() {
  local candidate version scope
  for candidate in "${GODOT_BIN:-}" "$app_dir/runtime/godot" godot4 godot; do
    [[ -n "$candidate" ]] || continue
    command -v "$candidate" >/dev/null || continue
    version=$("$candidate" --version 2>/dev/null | head -1) || continue
    if [[ "$version" =~ ^4\.([0-9]+) && ${BASH_REMATCH[1]} -ge 4 ]]; then return 0; fi
  done
  if command -v flatpak >/dev/null; then
    for scope in --user --system; do
      flatpak info "$scope" org.godotengine.Godot >/dev/null 2>&1 || continue
      version=$(flatpak run "$scope" org.godotengine.Godot --version 2>/dev/null) || continue
      if [[ "$version" =~ (^|[[:space:]])4\.([0-9]+) && ${BASH_REMATCH[2]} -ge 4 ]]; then return 0; fi
    done
  fi
  return 1
}
if ! have_runtime; then
  echo 'Avatar Engine needs Godot 4.4 or newer in the 4.x series.'
  if ! command -v flatpak >/dev/null; then
    echo 'Install Godot from https://godotengine.org/download/linux/ and rerun this setup.'; exit 3
  fi
  read -r -p 'Install Godot from Flathub now? [y/N] ' answer
  case "$answer" in y|Y|yes|YES) ;; *) echo 'Setup cancelled; no shortcut changed.'; exit 3;; esac
  flatpak install --user flathub org.godotengine.Godot
  have_runtime || { echo 'Compatible Godot runtime not found after install.'; exit 3; }
fi
menu="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$menu"
shortcut="$menu/avatar-engine-studio.desktop"
if [[ -e "$shortcut" ]] && ! grep -q '^Name=Avatar Engine Studio$' "$shortcut"; then
  echo "Existing unrelated shortcut: $shortcut. Not overwritten." >&2; exit 1
fi
tmp=$(mktemp "$menu/.avatar-engine.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT
cat > "$tmp" <<EOF
[Desktop Entry]
Type=Application
Name=Avatar Engine Studio
Comment=OccultusNotitia Aureate Scripture Edition
Exec=/usr/bin/bash "$app_dir/launch_preview.sh"
Icon=$app_dir/project/ui/laurel_wreath.png
Terminal=false
Categories=AudioVideo;Graphics;
StartupNotify=true
EOF
chmod 644 "$tmp"
mv -f -- "$tmp" "$shortcut"
echo 'Setup complete. Open Avatar Engine Studio from your application menu.'
echo "Keep the extracted application folder here: $app_dir"
