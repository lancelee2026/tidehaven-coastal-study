#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
src=1f0ebac9226e87ed2738f9582195a9c8bff5e37c
hist_ref=8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf
hist_sha256=13e3d80cc226f8df37a460fa23968620fe9533bb2b5fd4df9c59d347360b7e5f
r01_ref=26b08b63a9db1f0c3e27241d77d334912c94aa9d
r01_sha256=4f4a35b4630d2b5df46cc2fc76a5f59b8bf958de62c0a75deec84f7a848beb35

[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$src" -- godot
git diff --quiet 2f08d0c6 -- tools/godot/ocean_art_01 tools/godot/ocean_art_01_qa tools/godot/ocean_art_01_r01 tools/godot/ocean_art_01_r01_qa

export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal

mkdir -p /tmp/oa01-r02-ref-shaders

case "$1" in
  r1-ho)
    hfile=/tmp/oa01-r02-ref-shaders/coastal_ocean_8848c1f2.gdshader
    git show "$hist_ref:godot/shaders/coastal_ocean.gdshader" > "$hfile"
    [[ "$(shasum -a 256 "$hfile" | awk '{print $1}')" == "$hist_sha256" ]]
    d=$(mktemp -d "/tmp/oa01-r02-r1-ho.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02/r1_short.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02 --g32-source "$src" --g34c-case ocean_art_01 \
      --no-ocean-art-01 --r02-r1-mode ho --r02-ref-shader "$hfile" --oa01-no-clips
    ;;
  r1-cnc)
    rfile=/tmp/oa01-r02-ref-shaders/coastal_ocean_26b08b63.gdshader
    git show "$r01_ref:godot/shaders/coastal_ocean.gdshader" > "$rfile"
    [[ "$(shasum -a 256 "$rfile" | awk '{print $1}')" == "$r01_sha256" ]]
    d=$(mktemp -d "/tmp/oa01-r02-r1-cnc.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02/r1_short.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02 --g32-source "$src" --g34c-case ocean_art_01 \
      --r02-r1-mode cnc --r02-ref-shader "$rfile" --oa01-no-clips
    ;;
  g34c-off)
    d=$(mktemp -d "/tmp/oa01-r02-g34c-off.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02/r3_g34c_off.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --no-g34c-dive-journal \
      --g32-check oa01_r02 --g32-source "$src" --g34c-case outer-off --oa01-only flags
    ;;
  views-off)
    hfile=/tmp/oa01-r02-ref-shaders/coastal_ocean_8848c1f2.gdshader
    git show "$hist_ref:godot/shaders/coastal_ocean.gdshader" > "$hfile"
    [[ "$(shasum -a 256 "$hfile" | awk '{print $1}')" == "$hist_sha256" ]]
    d=$(mktemp -d "/tmp/oa01-r02-views-off.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02/r2_views.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02 --g32-source "$src" --g34c-case ocean_art_01 \
      --no-ocean-art-01 --r02-views-mode off --r02-ref-shader "$hfile" --oa01-no-clips
    ;;
  views-on)
    rfile=/tmp/oa01-r02-ref-shaders/coastal_ocean_26b08b63.gdshader
    git show "$r01_ref:godot/shaders/coastal_ocean.gdshader" > "$rfile"
    [[ "$(shasum -a 256 "$rfile" | awk '{print $1}')" == "$r01_sha256" ]]
    d=$(mktemp -d "/tmp/oa01-r02-views-on.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02/r2_views.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02 --g32-source "$src" --g34c-case ocean_art_01 \
      --r02-views-mode on --r02-ref-shader "$rfile"
    ;;
  protect-on|protect-off)
    tag=on
    extra=()
    if [[ "$1" == "protect-off" ]]; then
      tag=off
      extra+=(--no-ocean-art-01)
    fi
    d=$(mktemp -d "/tmp/oa01-r02-$1.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02/r2_r3_protect.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02 --g32-source "$src" --g34c-case ocean_art_01 \
      --oa01-case protect --oa01-tag "$tag" --oa01-no-clips ${extra[@]+"${extra[@]}"}
    ;;
  surface-on|surface-off|reef-on|reef-off|v09-on)
    case_name="${1%-*}"
    tag="${1##*-}"
    extra=()
    if [[ "$tag" == "off" ]]; then
      extra+=(--no-ocean-art-01)
    fi
    d=$(mktemp -d "/tmp/oa01-r02-$1.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/ocean_art_01_r02/r4_perf.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check oa01_r02 --g32-source "$src" --g34c-case ocean_art_01 \
      --oa01-case "$case_name" --oa01-tag "$tag" --oa01-no-clips ${extra[@]+"${extra[@]}"}
    ;;
  *)
    echo "usage: $0 {r1-ho|r1-cnc|g34c-off|views-off|views-on|protect-on|protect-off|surface-on|surface-off|reef-on|reef-off|v09-on}" >&2
    exit 2
    ;;
esac
