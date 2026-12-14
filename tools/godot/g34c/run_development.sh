#!/usr/bin/env bash
set -euo pipefail
dir="$1"
task="$2"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
source_sha="${3:-$(git -C "$root" rev-parse HEAD)}"
args=(--g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents
  --g34a-wreck-exploration --g34b-marine-ecology
  --g32-check g34c_development --g32-source "$source_sha" --g34c-case "$task")
profile=1920x1080
if [[ "$task" == off || "$task" == outer-off ]]; then args+=(--no-g34c-dive-journal); else args+=(--g34c-dive-journal); fi
if [[ "$task" == gear720 ]]; then profile=1280x720; fi
if [[ "$task" == save ]]; then args+=(--g34c-import-fixture "$dir/b-source.json" --g34c-seed "$4"); fi
if [[ -n "${TIDEHAVEN_G34C_BACKUP_FIXTURE:-}" ]]; then
  args+=(--g34c-backup-fixture "$TIDEHAVEN_G34C_BACKUP_FIXTURE")
fi
export TIDEHAVEN_THERM_HELPER="${TIDEHAVEN_THERM_HELPER:-/tmp/tidehaven-thermal-01/check_thermal}"
exec bash "$root/tools/godot/ocean_energy_s1/run_fullstack.sh" --thermal-run "$dir" --resolution "$profile" \
  --runner "$root/tools/godot/g34c/development.gd" -- "${args[@]}"
