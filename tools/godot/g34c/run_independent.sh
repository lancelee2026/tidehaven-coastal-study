#!/usr/bin/env bash
set -euo pipefail
dir="$1"
case_id="$2"
shift 2
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
source_sha=1e0019e7683d526d362ba7b2369095e458efe9b1
switch=--g34c-dive-journal
resolution=1920x1080
runner=independent_behavior
case "$case_id" in
  outer|outer-off|reef) runner=independent_performance ;;
  save|replay|off) runner=independent_save ;;
  home|sea|berth|town|return) runner=independent_navigation ;;
esac
case "$case_id" in
  outer-off|off) switch=--no-g34c-dive-journal ;;
  gear720) resolution=1280x720 ;;
esac
if [[ "$case_id" == save ]]; then set -- --g34c-import-fixture "$dir/b-source.json" "$@"; fi
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$dir" --resolution "$resolution" \
  --runner "$root/tools/godot/g34c/$runner.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology "$switch" \
  --g32-check g34c_independent --g32-source "$source_sha" --g34c-case "$case_id" "$@"
