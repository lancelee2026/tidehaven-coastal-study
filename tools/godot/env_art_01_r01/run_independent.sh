#!/usr/bin/env bash
set -euo pipefail
dir="$1"; shift
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$dir" --resolution 1920x1080 \
 --runner "$root/tools/godot/env_art_01_r01/independent.gd" -- \
 --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
 --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
 --g32-check env_art_01_r01_independent --g32-source c7078db8744f9509024f49be09d2f29c2f5686ec --g34c-case env_art_01_r01 "$@"
