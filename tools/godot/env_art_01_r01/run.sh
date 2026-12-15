#!/usr/bin/env bash
set -euo pipefail
run_dir="$1"
source_sha="$2"
shift 2
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$repo_root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$run_dir" --resolution 1920x1080 \
  --runner "$repo_root/tools/godot/env_art_01_r01/shoulder.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
  --g32-check env_art_01_r01_shoulder --g32-source "$source_sha" --g34c-case env_art_01_r01 "$@"
