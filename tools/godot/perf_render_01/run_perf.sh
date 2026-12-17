#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
base_src=1f0ebac9226e87ed2738f9582195a9c8bff5e37c
qa_head=3c3c4929468c060b664d24d7cfb92d0fcce1a898

[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$qa_head" -- tools/godot/ocean_art_01 tools/godot/ocean_art_01_qa tools/godot/ocean_art_01_r01 tools/godot/ocean_art_01_r01_qa tools/godot/ocean_art_01_r02 tools/godot/ocean_art_01_r02_qa handoff/evidence/ocean-art-01 handoff/evidence/ocean-art-01-qa handoff/evidence/ocean-art-01-r01 handoff/evidence/ocean-art-01-r01-qa handoff/evidence/ocean-art-01-r02 handoff/evidence/ocean-art-01-r02-qa

export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal

case "$1" in
  p0-diag)
    git diff --quiet "$base_src" -- godot
    d=$(mktemp -d "/tmp/perf-render-01-p0-diag.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/perf_render_01/p0_diag.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check perf_render_01 --g32-source "$base_src" --g34c-case ocean_art_01 --oa01-no-clips
    ;;
  ablation)
    ab_case="${2:-vis_budget}"
    git diff --quiet "$base_src" -- godot
    d=$(mktemp -d "/tmp/perf-render-01-ab-${ab_case}.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/perf_render_01/ablation.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check perf_render_01 --g32-source "$base_src" --g34c-case ocean_art_01 --oa01-no-clips \
      --ablation-case "$ab_case"
    ;;
  candidate-aba)
    d=$(mktemp -d "/tmp/perf-render-01-cand-aba.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/perf_render_01/ablation.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check perf_render_01 --g32-source "$(git rev-parse HEAD)" --g34c-case ocean_art_01 --oa01-no-clips \
      --ablation-case candidate_aba --no-perf-render-01
    ;;
  formal)
    pcase="${2:-surface_on}"
    prod_sha=cba49922210124209b7a5b0041650c387b8e87c7
    git diff --quiet "$prod_sha" -- godot
    d=$(mktemp -d "/tmp/perf-render-01-formal-${pcase}.XXXXXXXX")
    echo "$d"
    [[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }
    extra=()
    case "$pcase" in
      surface_on|reef_on|rain_night_on) ;;
      surface_off) extra=(--no-perf-render-01) ;;
      surface_oa_off) extra=(--no-ocean-art-01) ;;
      *) echo "unknown formal case: $pcase" >&2; exit 2 ;;
    esac
    exec bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
      --runner "$PWD/tools/godot/perf_render_01/formal_perf.gd" -- \
      --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
      --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
      --g32-check perf_render_01 --g32-source "$prod_sha" --g34c-case ocean_art_01 --oa01-no-clips \
      --perf-case "$pcase" ${extra[@]+"${extra[@]}"}
    ;;
  *)
    echo "usage: $0 {p0-diag|ablation <case>|candidate-aba|formal <case>}" >&2
    exit 2
    ;;
esac
