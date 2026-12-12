#!/usr/bin/env bash
# Run the readability verification through the canonical strict thermal supervisor.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
source_sha="${1:?usage: run_readability.sh <fixed source SHA> [--720|--1080]}"
shift
case "${1:-}" in
  --720) resolution=1280x720; layout=720 ;;
  --1080) resolution=1920x1080; layout=1080 ;;
  "") resolution=1920x1080; layout=both ;;
  *) exit 2 ;;
esac
[[ "$source_sha" =~ ^[0-9a-f]{40}$ ]]
git -C "$root" merge-base --is-ancestor "$source_sha" HEAD
git -C "$root" diff --quiet "$source_sha" -- godot/
[[ -z "$(git -C "$root" status --porcelain -- godot/)" ]]
run_dir="$(mktemp -d /tmp/tidehaven-uiux-readability.XXXXXX)"
runner="$root/tools/godot/uiux/readability_runner.gd"
{
  printf 'production=%s\nruntime_head=%s\n' "$source_sha" "$(git -C "$root" rev-parse HEAD)"
  printf 'runner_sha256=%s\nresolution=%s\nlayout=%s\n' "$(shasum -a 256 "$runner" | cut -d' ' -f1)" "$resolution" "$layout"
} > "$run_dir.launch.txt"
printf 'Run directory %s\n' "$run_dir"
set +e
bash "$root/tools/godot/ocean_energy_s1/run_fullstack.sh" \
  --runner "$runner" --thermal-run "$run_dir" --resolution "$resolution" --slot "$run_dir/slot.json" \
  -- --g31-home-life --g32-resident-life --g33-town-story \
  --g32-check uiux_readability --g32-source "$source_sha" --ui-layout-only "$layout" > "$run_dir.stdout.log" 2>&1
code=$?
set -e
mv "$run_dir.launch.txt" "$run_dir/launch.txt"
mv "$run_dir.stdout.log" "$run_dir/stdout.log"
printf '%s\n' "$code" > "$run_dir/exit"
exit "$code"
