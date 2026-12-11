#!/usr/bin/env bash
# Single canonical full-stack launcher for Tidehaven (HS09-TE-G20)
# Safe in both bash and zsh: uses native array expansion "${FULL_FLAGS[@]}"
# so chained flags (--g20-coast .. --g30-cat-companion) and --upsampling fsr2-77
# can NEVER silently collapse into a single string argument.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
RESOLUTION="${RESOLUTION:-1920x1080}"

FULL_FLAGS=(
  --world town
  --quality medium
  --upsampling fsr2-77
  --g12-space
  --g20-coast
  --g22-boating
  --g23-town
  --g23-r01
  --g24-coast-life
  --g25-sea-life
  --g26-reef-habitat
  --g27-dive-experience
  --g28-wreck-interior
  --sea-art-a01
  --sea-art-a02
  --sea-art-a03
  --g29-bicycle-transit
  --g30-cat-companion
  --core-01
)

RUNNER_SCRIPT=""
TELEM_OUT=""
TELEM_INTERVAL="5.0"
QA_SLOT=""
THERMAL_RUN=""
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --runner)
      RUNNER_SCRIPT="$2"; shift 2 ;;
    --telem-out|--telemetry)
      TELEM_OUT="$2"; shift 2 ;;
    --telem-interval)
      TELEM_INTERVAL="$2"; shift 2 ;;
    --slot)
      QA_SLOT="$2"; shift 2 ;;
    --resolution)
      RESOLUTION="$2"; shift 2 ;;
    --thermal-run)
      THERMAL_RUN="$2"; shift 2 ;;
    --)
      shift
      EXTRA_ARGS+=("$@")
      break ;;
    *)
      EXTRA_ARGS+=("$1"); shift ;;
  esac
done

if [[ -n "$THERMAL_RUN" ]]; then
  QA_SLOT="${QA_SLOT:-$THERMAL_RUN/slot.json}"
  if [[ "$THERMAL_RUN" != /tmp/* || ! -d "$THERMAL_RUN" || -z "$RUNNER_SCRIPT" || -e "$THERMAL_RUN/host.json" ]]; then
    printf '%s\n' 'Thermal QA requires a fresh /tmp directory and runner.' >&2
    exit 2
  fi
  export TIDEHAVEN_THERM_STRICT=1 TIDEHAVEN_THERM_RUN_DIR="$THERMAL_RUN"
  export TIDEHAVEN_THERM_TIMEOUT="${TIDEHAVEN_THERM_TIMEOUT:-210}"
  TELEM_OUT="$THERMAL_RUN/host.json"
  MARKER_FILE="$THERMAL_RUN/phase"
  ABORT_FILE="$THERMAL_RUN/abort"
else
  MARKER_FILE=/tmp/s1a_phase_marker.txt
  ABORT_FILE=/tmp/s1a_thermal_abort
fi

if [[ -z "$QA_SLOT" ]]; then
  TMP_DIR="$(mktemp -d /tmp/tidehaven_fullstack.XXXXXX)"
  QA_SLOT="$TMP_DIR/slot.json"
fi

CMD=("$GODOT_BIN" --path "$REPO_ROOT/godot" --rendering-method forward_plus --resolution "$RESOLUTION")
if [[ -n "$RUNNER_SCRIPT" ]]; then
  CMD+=(--script "$RUNNER_SCRIPT")
fi
CMD+=(-- "${FULL_FLAGS[@]}" --g10-qa-slot "$QA_SLOT")
if [[ ${#EXTRA_ARGS[@]} -gt 0 ]]; then
  CMD+=("${EXTRA_ARGS[@]}")
fi

if [[ -n "$THERMAL_RUN" ]]; then
  exec python3 "$SCRIPT_DIR/thermal_supervisor.py" "$THERMAL_RUN" "$TELEM_INTERVAL" "${CMD[@]}"
fi

if [[ -n "$TELEM_OUT" ]]; then
  rm -f "$ABORT_FILE" "$MARKER_FILE"
  "${CMD[@]}" &
  GPID=$!
  python3 "$SCRIPT_DIR/host_telemetry.py" "$GPID" "$TELEM_OUT" "$MARKER_FILE" "$TELEM_INTERVAL" "$ABORT_FILE" &
  TPID=$!
  set +e
  wait "$GPID"
  RC=$?
  wait "$TPID" 2>/dev/null || true
  exit "$RC"
else
  exec "${CMD[@]}"
fi
