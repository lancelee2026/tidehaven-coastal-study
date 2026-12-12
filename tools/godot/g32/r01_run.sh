#!/usr/bin/env bash
# TE-G32-R01 supervised launcher (fail-closed).
#
# Every launch gets one fresh `mktemp -d` directory under /tmp. Directories are never
# reused and never deleted; failed, aborted and 0-check runs keep their raw output.
# The only launch path is the canonical run_fullstack.sh --thermal-run supervisor:
# real logger + supervisor, one isolated slot inside the run directory, 210 s watchdog,
# 5 s sampling. There is no unsupervised fallback and `--g32-out` grants nothing.
#
# Usage:
#   tools/godot/g32/r01_run.sh <mode> [--on|--g32-off|--both-off] [--fixture <slot.json>] [-- extra args]
# Modes: life | life_fast | weather | talk | save | restore | rollback | tiers | perf_home | perf_town
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
MODE="${1:?usage: r01_run.sh <mode> [--on|--g32-off|--both-off] [--fixture <slot.json>] [-- extra args]}"
shift
CANDIDATES="on"
FIXTURE=""
SOURCE="2766cd86d328fb7c8b44feb95f26f3c1e0b671d7"
EXTRA=()
RUNNER="life_runner.gd"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --on|--g32-off|--both-off) CANDIDATES="${1#--}"; shift ;;
    --pose-closure) RUNNER="pose_closure.gd"; shift ;;
    --g33-story-check) RUNNER="../g33/story_runner.gd"; shift ;;
    --source) SOURCE="$2"; shift 2 ;;
    --fixture) FIXTURE="$2"; shift 2 ;;
    --) shift; EXTRA+=("$@"); break ;;
    *) EXTRA+=("$1"); shift ;;
  esac
done

case "$CANDIDATES" in
  on)       FLAGS=(--g31-home-life --g32-resident-life) ;;
  g32-off)  FLAGS=(--g31-home-life --no-g32-resident-life) ;;
  both-off) FLAGS=(--no-g31-home-life --no-g32-resident-life) ;;
esac

RUNTIME_HEAD="$(git -C "$ROOT" rev-parse HEAD)"
[[ "$SOURCE" =~ ^[0-9a-f]{40}$ ]]
git -C "$ROOT" merge-base --is-ancestor "$SOURCE" "$RUNTIME_HEAD"
git -C "$ROOT" diff --quiet "$SOURCE" -- godot/
if [[ -n "$(git -C "$ROOT" status --porcelain -- godot/)" ]]; then
  printf '%s\n' "R01_DIRTY_PRODUCTION: commit godot/ first; a run must name a fixed source SHA" >&2
  exit 2
fi

umask 077
RUN_DIR="$(mktemp -d "/tmp/tidehaven-g32-r01.${MODE}.XXXXXX")"
if [[ -e "$RUN_DIR/host.json" || -z "$RUN_DIR" ]]; then
  printf '%s\n' "R01_DIRECTORY_REUSED: refusing to write into $RUN_DIR" >&2
  exit 2
fi
FIX_ARGS=()
if [[ -n "$FIXTURE" ]]; then
  # The strict supervisor only admits a pre-staged slot.json as a deliberate F9 fixture.
  cp "$FIXTURE" "$RUN_DIR/slot.json"
  FIX_ARGS=(--g32-g31-fixture "$RUN_DIR/slot.json")
fi
SLOT="$RUN_DIR/slot.json"

{
  printf 'run_id=%s\n' "$(basename "$RUN_DIR")"
  printf 'mode=%s candidates=%s\n' "$MODE" "$CANDIDATES"
  printf 'source=%s runtime_head=%s started=%s\n' "$SOURCE" "$RUNTIME_HEAD" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf 'supervisor=strict thermal-run (logger + supervisor, 5 s, <=210 s)\n'
  printf 'runner_sha256=%s\n' "$(shasum -a 256 "$ROOT/tools/godot/g32/$RUNNER" | cut -d' ' -f1)"
  if [[ -n "$FIXTURE" ]]; then printf 'input_sha256=%s\n' "$(shasum -a 256 "$SLOT" | cut -d' ' -f1)"; fi
} > "$RUN_DIR.launch.txt"

set +e
bash "$ROOT/tools/godot/ocean_energy_s1/run_fullstack.sh" \
  --runner "$ROOT/tools/godot/g32/$RUNNER" --thermal-run "$RUN_DIR" --slot "$SLOT" \
  -- "${FLAGS[@]}" --g32-check "$MODE" --g32-source "$SOURCE" \
  ${FIX_ARGS[@]+"${FIX_ARGS[@]}"} ${EXTRA[@]+"${EXTRA[@]}"} > "$RUN_DIR.stdout.log" 2>&1
RC=$?
set -e
mv "$RUN_DIR.launch.txt" "$RUN_DIR/launch.txt"
mv "$RUN_DIR.stdout.log" "$RUN_DIR/stdout.log"

{
  printf 'exit=%s ended=%s\n' "$RC" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for f in "$RUN_DIR"/*; do
    [[ -f "$f" ]] || continue
    printf '%s  %s  %s\n' "$(shasum -a 256 "$f" | cut -d' ' -f1)" "$(stat -f %z "$f")" "$(basename "$f")"
  done
} > "$RUN_DIR.index.txt"
mv "$RUN_DIR.index.txt" "$RUN_DIR/index.txt"
printf 'R01_RUN_DIR=%s EXIT=%s\n' "$RUN_DIR" "$RC"
exit "$RC"
