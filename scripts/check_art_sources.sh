#!/usr/bin/env bash
# Check that hand-drawn art PNGs match their committed Aseprite sources.
#
# Each source and its PNG are imported into Pixelsrc and rendered. Pixelsrc
# writes identical pixels as identical bytes, so equal hashes mean the shipped
# PNG is exactly what its source draws.
set -euo pipefail

pairs=(
  "assets/creatures/ampust/source.aseprite assets/creatures/ampust/battle.png"
)

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
status=0
for pair in "${pairs[@]}"; do
  read -r source png <<<"$pair"
  pxl import "$source" -o "$work/source.pxl" >/dev/null
  pxl render "$work/source.pxl" -o "$work/source.png" >/dev/null
  pxl import "$png" -o "$work/png.pxl" --max-colors 256 >/dev/null
  pxl render "$work/png.pxl" -o "$work/png.png" >/dev/null
  if cmp -s "$work/source.png" "$work/png.png"; then
    echo "ok: $png matches $source"
  else
    echo "DRIFT: $png does not match $source. Re-export the PNG from the source, or update the source." >&2
    status=1
  fi
done
exit "$status"
