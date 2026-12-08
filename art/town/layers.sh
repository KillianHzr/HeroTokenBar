#!/bin/sh
# Every layer of the citadel: art/town/layers.sh WORK_FOLDER, about ten minutes. What is already in the folder is kept.
# SITE: where numpy, scipy and Pillow are, when they are not on the usual path.
set -e
here="$(cd "$(dirname "$0")" && pwd)"; work="$1"; mkdir -p "$work"
shot() {
    [ -f "$work/$1.npz" ] && return
    taskpolicy -b blender -b --factory-startup -P "$here/citadel.py" -- "$work/$1.exr" --size 1320 2160 --samples 28 --tiers "$2" > "$work/$1.log" 2>&1
    blender -b --factory-startup -P "$here/unpack.py" -- "$work/$1.exr" "$work/$1.npz" >> "$work/$1.log" 2>&1
    rm -f "$work/$1.exr"; echo "$1"
}
shot base all=-1
shot ruins all=0
for t in 1 2 3; do
    shot "A$t" "all=-1,library=$t,maps=$t,forge=$t,infirmary=$t,vault=$t"
    shot "B$t" "all=-1,summon=$t,chapel=$t,reliquary=$t"
done
taskpolicy -b python3 -I "$here/layers.py" "$work" "$here/../../Sources/HeroTokenBar/Resources/Town" "$here/sky.jpg" ${SITE:+"$SITE"}
