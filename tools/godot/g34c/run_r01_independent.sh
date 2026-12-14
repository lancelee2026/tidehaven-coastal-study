#!/usr/bin/env bash
set -euo pipefail
dir="$1"; case_id="$2"; shift 2
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
runner=r01_independent_save
resolution=1920x1080
candidate=--g34c-dive-journal
case "$case_id" in
  gear|gear720) runner=r01_independent_modal ;;
  preflight|home|town|return|rest) runner=r01_independent_route ;;
  off) candidate=--no-g34c-dive-journal ;;
esac
if [[ "$case_id" == gear720 ]]; then resolution=1280x720; fi
if [[ "$case_id" == matrix || "$case_id" == restart || "$case_id" == variants || "$case_id" == pending-only ]]; then
  set -- --g34c-import-fixture "$dir/b-source.json" "$@"
fi
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$dir" --resolution "$resolution" \
  --runner "$root/tools/godot/g34c/$runner.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology "$candidate" \
  --g32-check g34c_r01_independent --g32-source 4bb8b58264cc9100f7009f48ba095d116e8b3198 \
  --g34c-case "$case_id" "$@"
