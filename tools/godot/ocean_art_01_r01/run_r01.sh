#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
src=26b08b63a9db1f0c3e27241d77d334912c94aa9d
hist_ref=8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf
hist_sha256=13e3d80cc226f8df37a460fa23968620fe9533bb2b5fd4df9c59d347360b7e5f

[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$src" -- godot
git diff --quiet e381671 -- tools/godot/ocean_art_01 tools/godot/ocean_art_01_qa

export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal

case "$1" in
  surface|protect) runner=paired_r01 ;;
  views|flags) runner=views_r01 ;;
  *) echo "unknown case: $1" >&2; exit 2 ;;
esac

args=(--oa01-case "$1" --oa01-tag "$2")
if [[ "$1" == "flags" ]]; then
  args+=(--oa01-only flags)
else
  args+=(--oa01-no-clips)
fi

case "$2" in
  on) ;;
  off) args+=(--no-ocean-art-01) ;;
  hist)
    mkdir -p /tmp/oa01-r01-hist-shader
    hfile=/tmp/oa01-r01-hist-shader/coastal_ocean_8848c1f2.gdshader
    git show "$hist_ref:godot/shaders/coastal_ocean.gdshader" > "$hfile"
    actual_sha="$(shasum -a 256 "$hfile" | awk '{print $1}')"
    [[ "$actual_sha" == "$hist_sha256" ]] || { echo "HIST SHA MISMATCH: $actual_sha" >&2; exit 4; }
    args+=(--no-ocean-art-01 --r01-hist-shader "$hfile")
    ;;
  s2b-off) args+=(--no-ocean-s2b) ;;
  g34c-off) args+=(--no-g34c-dive-journal) ;;
  *) echo "unknown mode: $2" >&2; exit 2 ;;
esac

d=$(mktemp -d "/tmp/oa01-r01-$1-$2.XXXXXXXX")
echo "$d"
[[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }

exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
  --runner "$PWD/tools/godot/ocean_art_01_r01/$runner.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
  --g32-check oa01_r01 --g32-source "$src" --g34c-case ocean_art_01 "${args[@]}"
