#!/bin/sh
# Paints the citadel: art/town/render.sh OUT.png [TIERS] [WIDTH HEIGHT SAMPLES]
# Needs Blender, and Python with numpy, scipy and Pillow (SITE: their folder, when they are not on the usual path).
# sky.jpg is app/resources/scenes/frostfire/background@2x.jpg of open-duelyst (CC0). One at a time: a Mac has other things to do.
set -e
here="$(cd "$(dirname "$0")" && pwd)"; work="$(mktemp -d)"
taskpolicy -b blender -b --factory-startup -P "$here/citadel.py" -- "$work/a.exr" --size "${3:-1320}" "${4:-2160}" --samples "${5:-28}" --tiers "${2:-}" > /dev/null
blender -b --factory-startup -P "$here/unpack.py" -- "$work/a.exr" "$work/a.npz" > /dev/null
python3 -I "$here/paint.py" "$work/a.npz" "$1" "$here/sky.jpg" ${SITE:+"$SITE"}
rm -rf "$work"
