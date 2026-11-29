#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
blender="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
python3 tools/blender/sources.py
python3 tools/blender/surfaces.py
python3 tools/blender/textiles.py
python3 tools/blender/skylight.py
python3 tools/blender/ripples.py
"$blender" -b -t 5 --factory-startup --python-exit-code 1 -P tools/blender/herbarium.py
python3 tools/blender/atlas.py
python3 tools/blender/upholstery.py
"$blender" -b -t 5 --factory-startup --python-exit-code 1 -P tools/blender/build.py
"$blender" -b 'art/Tidehaven Cove.blend' -t 4 --python-exit-code 1 -P tools/blender/groundlight.py
