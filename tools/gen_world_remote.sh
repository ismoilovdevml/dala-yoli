#!/bin/bash
# Runs the heavy world generation on the build server and copies the result back.
#   tools/gen_world_remote.sh root@<server> [preview.png]
set -e; cd "$(dirname "$0")"; H=$1; D=/data/offroad
rsync -az gen_world.py "$H:$D/"
ssh -o BatchMode=yes "$H" "cd $D && mkdir -p world && nice -n 10 venv/bin/python gen_world.py world --preview map.png"
rsync -az "$H:$D/world/" ../assets/world/
if [ -n "$2" ]; then rsync -az "$H:$D/map.png" "$H:$D/map_far.png" "$(dirname "$2")/"; fi
