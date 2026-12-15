#!/usr/bin/env bash
set -euo pipefail
run_dir="$1"; shift
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$run_dir" --resolution 1920x1080 \
 --runner "$root/tools/godot/life_art_01/independent.gd" -- \
 --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
 --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
 --g32-check life_art_01_independent --g32-source c62fffdeea0519a3cfb441d9c8f7b5912c022b60 --g34c-case life_art_01 "$@"
