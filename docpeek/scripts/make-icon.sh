#!/bin/sh
# Regenerate the checked-in icon; only needed when editing its SVG.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/mdview-icon.XXXXXX")
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
mkdir "$tmp/mdview.iconset"
render() {
  "${RSVG_CONVERT:-rsvg-convert}" -w "$1" -h "$1" packaging/mdview.svg > "$tmp/mdview.iconset/$2.png"
}
for size in 16 32 128 256 512; do
  render "$size" "icon_${size}x${size}"
  render "$((size * 2))" "icon_${size}x${size}@2x"
done
iconutil -c icns "$tmp/mdview.iconset" -o "$tmp/mdview.icns"
install -m 644 "$tmp/mdview.icns" packaging/mdview.icns
