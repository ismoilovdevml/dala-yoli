#!/bin/bash
# Builds the listed vehicles on the build server and copies the finished models back.
#   tools/build_cars_remote.sh root@<server> <folder with downloaded .glb files> <preview folder> id...
set -e; cd "$(dirname "$0")"; H=$1; SRC=$2; PV=$3; shift 3; D=/data/offroad
rsync -az build_car.py "$H:$D/"; rsync -az "$SRC/" "$H:$D/glb/"; ssh -o BatchMode=yes "$H" "mkdir -p $D/cars $D/pv"; rsync -az ../assets/cars/expedition-4x4.glb "$H:$D/cars/"
ssh -o BatchMode=yes "$H" "cd $D && printf '%s\n' $* | xargs -P 6 -I{} sh -c 'nice -n 10 blender/blender -b --disable-autoexec --python-exit-code 1 --python build_car.py -- {} $D/glb $D/cars $D/pv > pv/{}.log 2>&1; grep -hE \"^##|Error|line [0-9]\" pv/{}.log | sed \"s/^/{} /\"'"
for i in "$@"; do rsync -az "$H:$D/cars/$i.glb" ../assets/cars/; rsync -az "$H:$D/pv/$i.png" "$PV/"; done
