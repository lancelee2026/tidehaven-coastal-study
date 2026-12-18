#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."

prod_sha="b58ff448c307ac7fa614f312c768b80d82def9f4"
r02_sha="1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
prior_qa_head="93d3b3b8e643c65a7abd9f74c23f29e72a5cffa7"
proto="handoff/evidence/perf-render-03-sun-csm-diagnostic/preregistered-protocol.json"

[[ "$(git branch --show-current)" == te-g31/home-life ]]
git diff --quiet "$prod_sha" -- godot
git diff --quiet "$r02_sha" -- godot
git diff --quiet "$prior_qa_head" -- \
  tools/godot/perf_render_01 \
  tools/godot/perf_render_01_qa \
  tools/godot/perf_render_01_rollback \
  tools/godot/perf_render_01_rollback_qa \
  tools/godot/perf_render_02_diagnostic \
  tools/godot/perf_render_02_diagnostic_qa \
  handoff/evidence/perf-render-01 \
  handoff/evidence/perf-render-01-qa \
  handoff/evidence/perf-render-01-rollback \
  handoff/evidence/perf-render-01-rollback-qa \
  handoff/evidence/perf-render-02-diagnostic \
  handoff/evidence/perf-render-02-diagnostic-qa

[[ -f "$proto" ]] || { echo "MISSING_PREREGISTERED_PROTOCOL" >&2; exit 2; }
echo "PREREGISTERED_PROTOCOL_SHA256=$(shasum -a 256 "$proto" | awk '{print $1}')"

export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal
if [[ ! -x "$TIDEHAVEN_THERM_HELPER" ]]; then
  echo "MISSING_THERMAL_HELPER" >&2
  exit 3
fi

# Verify zero stray Godot processes before launch
if pgrep -x Godot >/dev/null 2>&1; then
  echo "STRAY_GODOT_PROCESS_PRESENT" >&2
  exit 4
fi

d=$(mktemp -d "/tmp/perf-render-03-csm-aba.XXXXXXXX")
aux=$(mktemp -d "/tmp/perf-render-03-csm-aba-aux.XXXXXXXX")
echo "RUN_DIR=$d"
echo "AUX_DIR=$aux"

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
pathlib.Path(sys.argv[1]).write_text(json.dumps(flat, sort_keys=True), encoding="utf-8")
' "$out_file"
}

# 1. Read-only 19-path real-save fingerprint BEFORE launch (in separate AUX_DIR so RUN_DIR stays empty!)
snapshot_saves "$aux/saves_before.json"
echo "SAVES_BEFORE_CANON_SHA=$(shasum -a 256 "$aux/saves_before.json" | awk '{print $1}')"

# 2. Verify nominal thermal state before launch
[[ "$("$TIDEHAVEN_THERM_HELPER")" == 0 ]] || { echo NOT_NOMINAL > "$aux/refused"; exit 3; }

# 3. Single supervised production-default Godot process (180 s safety cap, NO profiler/sample/xctrace!)
export TIDEHAVEN_THERM_TIMEOUT=180
set +e
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$d" --resolution 1920x1080 \
  --runner "$PWD/tools/godot/perf_render_03_sun_csm_diagnostic/sun_csm_aba.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
  --g32-check perf_render_03_sun_csm_diagnostic --g32-source "$prod_sha" --g34c-case ocean_art_01 --oa01-no-clips
rc=$?
set -e

# 4. Read-only 19-path real-save fingerprint AFTER exit
snapshot_saves "$aux/saves_after.json"
echo "SAVES_AFTER_CANON_SHA=$(shasum -a 256 "$aux/saves_after.json" | awk '{print $1}')"

echo "SUPERVISOR_RC=$rc"
exit "$rc"
