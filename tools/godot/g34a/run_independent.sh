#!/usr/bin/env bash
# Usage: run_independent.sh <new run directory> <active|off|restore_old|redive|voyage|lifecycle>.
set -euo pipefail
dir="$1"
case_name="$2"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
runner="$repo/tools/godot/g34a/independent.gd"
candidate=--g34a-wreck-exploration
case "$case_name" in
  active|restore_old|redive) ;;
  off) candidate=--no-g34a-wreck-exploration ;;
  voyage) runner="$repo/tools/godot/g34a/independent_voyage.gd"; case_name=active ;;
  lifecycle) runner="$repo/tools/godot/g34a/independent_lifecycle.gd"; case_name=active ;;

  *) exit 2 ;;
esac
git -C "$repo" diff --quiet 039200119b52cfa404c1d746258063d44434f246 -- godot/
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$repo/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$dir" --runner "$runner" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents "$candidate" \
  --g34a-case "$case_name" --g32-check g34a_independent \
  --g32-source 039200119b52cfa404c1d746258063d44434f246
