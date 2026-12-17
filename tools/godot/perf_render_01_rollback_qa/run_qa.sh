#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."

prod_sha="b58ff448c307ac7fa614f312c768b80d82def9f4"
r02_sha="1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
dev_head="fd3e50dc9dd57b11831b35b402b938d5da8b57f3"

[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$prod_sha" -- godot
git diff --quiet "$r02_sha" -- godot
git diff --quiet "$dev_head" -- \
  tools/godot/perf_render_01 \
  tools/godot/perf_render_01_qa \
  tools/godot/perf_render_01_rollback \
  handoff/evidence/perf-render-01 \
  handoff/evidence/perf-render-01-qa \
  handoff/evidence/perf-render-01-rollback

export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal

d=$(mktemp -d "/tmp/perf-render-01-rb-qa.XXXXXXXX")
saves_dir=$(mktemp -d "/tmp/perf-render-01-rb-qa-saves.XXXXXXXX")
echo "RUN_DIR=$d"
echo "SAVES_DIR=$saves_dir"

snapshot_saves() {
  local out_file="$1"
  python3 -c '
import json, subprocess, sys, pathlib
raw = subprocess.check_output(["python3", "tools/godot/g34c/r01_fingerprint.py"], text=True)
d = json.loads(raw)
flat = {}
for g in d.values():
    for k, v in g.items():
        flat[k] = v["sha256"] if v["type"] == "file" else v["type"]
pathlib.Path(sys.argv[1]).write_text(json.dumps(flat, indent=2, sort_keys=True) + "\n", encoding="utf-8")
' "$out_file"
}

# 1. Read-only 19-path real-save fingerprint BEFORE launch (outside RUN_DIR so RUN_DIR stays empty!)
snapshot_saves "$saves_dir/before.json"
echo "SAVES_BEFORE_SHA=$(shasum -a 256 "$saves_dir/before.json" | awk '{print $1}')"

# 2. Verify nominal thermal state before launch
[[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$d/refused"; exit 3; }

# 3. Single supervised production-default Godot process (NO --no-perf-render-01* flags!)
set +e
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
  --runner "$PWD/tools/godot/perf_render_01_rollback_qa/qa_rollback_runner.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
  --g32-check perf_render_01_rollback_qa --g32-source "$prod_sha" --g34c-case ocean_art_01 --oa01-no-clips
rc=$?
set -e

# 4. Read-only 19-path real-save fingerprint AFTER exit
snapshot_saves "$saves_dir/after.json"
echo "SAVES_AFTER_SHA=$(shasum -a 256 "$saves_dir/after.json" | awk '{print $1}')"

echo "SUPERVISOR_RC=$rc"
exit "$rc"
