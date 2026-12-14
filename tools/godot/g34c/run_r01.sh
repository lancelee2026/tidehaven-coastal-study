#!/usr/bin/env bash
set -euo pipefail
dir="$1"
case_id="$2"
source_sha="$3"
shift 3
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
runner=r01_save
resolution=1920x1080
candidate=--g34c-dive-journal
case "$case_id" in
  gear|gear720) runner=r01_modal ;;
  preflight|home|sea|town|return) runner=r01_route ;;
  off) candidate=--no-g34c-dive-journal ;;
esac
if [[ "$case_id" == gear720 ]]; then resolution=1280x720; fi
if [[ "$case_id" == faults || "$case_id" == recovery ]]; then set -- --g34c-import-fixture "$dir/b-source.json" "$@"; fi
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$dir" --resolution "$resolution" \
  --runner "$root/tools/godot/g34c/$runner.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology "$candidate" \
  --g32-check g34c_r01_development --g32-source "$source_sha" --g34c-case "$case_id" "$@"
