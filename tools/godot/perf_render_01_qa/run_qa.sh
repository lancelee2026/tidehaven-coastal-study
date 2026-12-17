#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
prod_sha=cba49922210124209b7a5b0041650c387b8e87c7
dev_head=47796fc33dd4897b00b54f90b0fb4d8582e37ed8

[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$prod_sha" -- godot
git diff --quiet "$dev_head" -- \
  tools/godot/ocean_art_01 tools/godot/ocean_art_01_qa \
  tools/godot/ocean_art_01_r01 tools/godot/ocean_art_01_r01_qa \
  tools/godot/ocean_art_01_r02 tools/godot/ocean_art_01_r02_qa \
  tools/godot/perf_render_01 \
  handoff/evidence/ocean-art-01 handoff/evidence/ocean-art-01-qa \
  handoff/evidence/ocean-art-01-r01 handoff/evidence/ocean-art-01-r01-qa \
  handoff/evidence/ocean-art-01-r02 handoff/evidence/ocean-art-01-r02-qa \
  handoff/evidence/perf-render-01

export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal

phase="${1:-}"
extra=()
case "$phase" in
  p1_gi_off_1|p3_gi_off_2)
    extra=(--no-perf-render-01-gi)
    ;;
  p2_gi_on)
    ;;
  *)
    echo "usage: $0 {p1_gi_off_1|p2_gi_on|p3_gi_off_2}" >&2
    exit 2
    ;;
esac

d=$(mktemp -d "/tmp/perf-render-01-qa-${phase}.XXXXXXXX")
echo "$d"
[[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }

exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
  --runner "$PWD/tools/godot/perf_render_01_qa/qa_runner.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
  --g32-check perf_render_01_qa --g32-source "$prod_sha" --g34c-case ocean_art_01 --oa01-no-clips \
  --qa-phase "$phase" ${extra[@]+"${extra[@]}"}
