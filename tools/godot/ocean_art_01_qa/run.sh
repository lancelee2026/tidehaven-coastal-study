#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
src=11f9ac060c4beb33ad23804d4b56cabf2d2fdda9
[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$src" -- godot
git diff --quiet 123010e -- tools/godot/ocean_art_01
export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal
case "$1" in
  surface|reef|v09|protect) runner=paired ;;
  views) runner=views ;;
  *) exit 2 ;;
esac
args=(--oa01-case "$1" --oa01-tag "$2")
case "$2" in off) args+=(--no-ocean-art-01);; on) ;; *) exit 2;; esac
d=$(mktemp -d "/tmp/oa01-l2-$1-$2.XXXXXXXX")
echo "$d"
[[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
 --runner "$PWD/tools/godot/ocean_art_01_qa/$runner.gd" -- \
 --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
 --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
 --g32-check oa01_independent --g32-source "$src" --g34c-case ocean_art_01 "${args[@]}"
