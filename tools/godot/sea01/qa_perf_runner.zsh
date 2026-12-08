#!/bin/zsh
set -eu
unsetopt BG_NICE
cd "${0:A:h}/../../.."

mode=${1:?Provide make-rain-fixture, reef-dive, sunny-sailing, or rain-cottage}
godot_bin=/Applications/Godot.app/Contents/MacOS/Godot
run_dir=$(mktemp -d "/tmp/hs09-sea01-qa.$mode.XXXXXX")
printf 'RUN_DIR=%s\n' "$run_dir"

if [[ $mode == rain-cottage ]]; then
  fixture=${2:?Provide the isolated rain-cottage slot to copy}
  cp "$fixture" "$run_dir/slot.json"
  shasum -a 256 "$run_dir/slot.json" | cut -d ' ' -f1 > "$run_dir/fixture-sha256.txt"
fi

godot_pids() { ps -axo pid=,comm= | awk '$2 ~ /(^|\/)Godot$/ {print $1}'; }
{
  printf 'before: %s\n' "$(godot_pids)"
  pmset -g batt
  pmset -g custom | awk '/AC Power:/{seen=1} seen && /lowpowermode/{print;exit}'
  "$godot_bin" --version
  git rev-parse HEAD
} > "$run_dir/conditions.txt"

if [[ -n "$(godot_pids)" ]]; then
  printf 'Another Godot process is present. No sample taken.\n' | tee -a "$run_dir/conditions.txt"
  exit 3
fi

"$godot_bin" --path godot --log-file "$run_dir/engine.log" --resolution 1920x1080 \
  --script "$PWD/tools/godot/sea01/qa_performance.gd" -- --world town \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life \
  --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior \
  --quality medium --upsampling fsr2-77 \
  --g10-qa-slot "$run_dir/slot.json" --qa-mode "$mode" --out-dir "$run_dir" \
  > "$run_dir/stdout.log" 2>&1 &
godot_pid=$!
sleep 1
printf 'launch: %s (expected %s)\n' "$(godot_pids | paste -sd, -)" "$godot_pid" >> "$run_dir/conditions.txt"
set +e
wait "$godot_pid"
child_rc=$?
set -e
printf 'after: %s\n' "$(godot_pids)" >> "$run_dir/conditions.txt"
pmset -g batt >> "$run_dir/conditions.txt"
if [[ -f "$run_dir/frames.json" ]]; then
  gzip -9 -c "$run_dir/frames.json" > "$run_dir/frames.json.gz"
fi
grep -E 'SEA01_FORMAL|G24_FORMAL|G23_FORMAL|G22_FORMAL|G24_RAIN_FIXTURE|Metal 4|RIDs of type|ObjectDB|SCRIPT ERROR' "$run_dir/stdout.log" | tail -16 || true
exit "$child_rc"
