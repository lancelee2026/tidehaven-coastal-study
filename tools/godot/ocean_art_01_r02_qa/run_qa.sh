#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
src=1f0ebac9226e87ed2738f9582195a9c8bff5e37c
r01_ref=26b08b63a9db1f0c3e27241d77d334912c94aa9d
r01_sha256=4f4a35b4630d2b5df46cc2fc76a5f59b8bf958de62c0a75deec84f7a848beb35
dev_head=8d008215177f723fa3d00924835a9e2dfc57459b

[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$src" -- godot
git diff --quiet "$dev_head" -- tools/godot/ocean_art_01 tools/godot/ocean_art_01_qa tools/godot/ocean_art_01_r01 tools/godot/ocean_art_01_r01_qa tools/godot/ocean_art_01_r02 handoff/evidence/ocean-art-01 handoff/evidence/ocean-art-01-qa handoff/evidence/ocean-art-01-r01 handoff/evidence/ocean-art-01-r01-qa handoff/evidence/ocean-art-01-r02

export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal
mkdir -p /tmp/oa01-r02-qa-ref-shaders
rfile=/tmp/oa01-r02-qa-ref-shaders/coastal_ocean_26b08b63.gdshader
git show "$r01_ref:godot/shaders/coastal_ocean.gdshader" > "$rfile"
[[ "$(shasum -a 256 "$rfile" | awk '{print $1}')" == "$r01_sha256" ]]

case "$1" in
  qa-b-cnc)
    d=$(mktemp -d "/tmp/oa01-r02-qa-b-cnc.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02_qa/qa_b_cnc.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02_qa --g32-source "$src" --g34c-case ocean_art_01 \
      --qa-ref-shader "$rfile" --oa01-no-clips
    ;;
  qa-c-on)
    d=$(mktemp -d "/tmp/oa01-r02-qa-c-on.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02_qa/qa_c_on.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02_qa --g32-source "$src" --g34c-case ocean_art_01 \
      --qa-ref-shader "$rfile" --oa01-no-clips
    ;;
  qa-c-off)
    staged_slot="${2:-}"
    d=$(mktemp -d "/tmp/oa01-r02-qa-c-off.XXXXXXXX")
    echo "$d"
    if [[ -n "$staged_slot" && -f "$staged_slot" ]]; then
      cp "$staged_slot" "$d/slot.json"
    fi
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02_qa/qa_c_off.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02_qa --g32-source "$src" --g34c-case ocean_art_01 \
      --no-ocean-art-01 --oa01-no-clips
    ;;
  *)
    echo "usage: $0 {qa-b-cnc|qa-c-on|qa-c-off [staged_on_slot.json]}" >&2
    exit 2
    ;;
esac
