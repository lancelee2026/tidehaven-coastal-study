#!/usr/bin/env bash
# Usage: run_independent.sh <fresh /tmp dir> <outer|reef|outer_off|voyage|habitat|crab|wreck|save|rollback|replay>
set -euo pipefail
dir="$1"
task="$2"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
source_sha=934658a7b88eef051c148b4bb955d505d69dc79f
runner="$repo/tools/godot/g34b/independent_performance.gd"
candidate=--g34b-marine-ecology
zone=outer
compact=no
g34b_case="$task"
case "$task" in
  outer|reef) zone="$task" ;;
  outer_off) candidate=--no-g34b-marine-ecology; g34b_case=rollback ;;
  voyage|voyage_compact) runner="$repo/tools/godot/g34b/independent_voyage.gd"; if [[ "$task" == voyage_compact ]]; then compact=yes; fi ;;
  habitat|crab|save|rollback|replay) runner="$repo/tools/godot/g34b/independent_behavior.gd" ;;
  wreck) runner="$repo/tools/godot/g34b/wreck_regression.gd" ;;
  *) exit 2 ;;
esac
if [[ "$task" == rollback ]]; then candidate=--no-g34b-marine-ecology; fi
git -C "$repo" diff --exit-code "$source_sha" -- godot/ docs/story/
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$repo/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$dir" --runner "$runner" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents --g34a-wreck-exploration "$candidate" \
  --g34b-case "$g34b_case" --qa-zone "$zone" --qa-voyage-compact "$compact" --g32-check g34b_independent --g32-source "$source_sha"
