#!/usr/bin/env bash
# Render scripts/wallpaper-tokyo-night.py to assets/wallpaper-tokyo-night.png
set -euo pipefail
cd "$(dirname "$0")/.."
fonts=$(nix build --no-link --print-out-paths nixpkgs#noto-fonts-cjk-sans)/share/fonts
python3 scripts/wallpaper-tokyo-night.py > /tmp/wallpaper-tokyo-night.svg
nix shell nixpkgs#resvg -c resvg --skip-system-fonts --use-fonts-dir "$fonts" \
  /tmp/wallpaper-tokyo-night.svg assets/wallpaper-tokyo-night.png
echo "wrote assets/wallpaper-tokyo-night.png"
