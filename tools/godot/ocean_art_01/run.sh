#!/usr/bin/env bash
set -euo pipefail
run_dir="$1"
source_sha="$2"
shift 2
runner=o0_audit
c_case=ocean_art_01
c_flag=--g34c-dive-journal
upsample=fsr2-77
case "${1:-}" in
  --o0|--audit) runner=o0_audit; shift ;;
  --o0-native-res) runner=o0_audit; upsample=native; shift ;;
  --native) runner=native; shift ;;
  --legacy) runner=o0_audit; c_flag=--no-g34c-dive-journal; c_case=outer-off; shift ;;
esac
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$repo_root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$run_dir" --resolution 1920x1080 \
  --upsampling "$upsample" \
  --runner "$repo_root/tools/godot/ocean_art_01/$runner.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology "$c_flag" \
  --g32-check ocean_art_01_optics --g32-source "$source_sha" --g34c-case "$c_case" "$@"
