#!/usr/bin/env python3
"""
One-shot bounded /usr/bin/sample arming helper for TE-PERF-RENDER-02-DIAGNOSTIC (D1).

Strictly fail-closed:
- Waits for Godot to write <aux-dir>/sample_trigger.json (at Leg 4, x <= 22.8).
- Verifies trigger PID matches <run-dir>/host.json PID, ps comm is Godot, pid birth time is recorded,
  no <run-dir>/abort exists, and latest host sample is nominal + AC_FULL + pmsetThermWarn=False.
- Invokes /usr/bin/sample <pid> <duration> <interval-ms> -mayDie -file <aux-dir>/sample_raw.txt ONCE.
- Never retries, never elevates privileges, never attaches to any other PID.
- Terminates immediately if <run-dir>/abort appears or parent signals termination.
"""
import argparse
import json
import os
import re
import signal
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path


def pid_birth(pid: int):
    try:
        out = subprocess.check_output(["ps", "-o", "lstart=", "-p", str(pid)], text=True, timeout=2).strip()
        return out or None
    except Exception:
        return None


def pid_comm(pid: int):
    try:
        out = subprocess.check_output(["ps", "-o", "comm=", "-p", str(pid)], text=True, timeout=2).strip()
        return out or None
    except Exception:
        return None


def write_atomic(path: Path, obj: dict) -> None:
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(obj, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    tmp.replace(path)


def parse_sample_headers(raw_path: Path) -> dict:
    info = {}
    if not raw_path.exists():
        return info
    try:
        lines = raw_path.read_text(encoding="utf-8", errors="replace").splitlines()[:40]
    except Exception:
        return info
    for ln in lines:
        for key in ("Process:", "Load Address:", "Identifier:", "Version:", "Code Type:", "Date/Time:", "Launch Time:", "OS Version:", "Analysis Tool:"):
            if ln.startswith(key):
                info[key[:-1]] = ln[len(key):].strip()
    if "Date/Time" in info:
        # Format e.g. '2026-12-17 19:36:49.589 +0800'
        m = re.match(r"^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d+ [+-]\d{4})$", info["Date/Time"])
        if m:
            try:
                dt = datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S.%f %z")
                info["dateTimeUnixSec"] = round(dt.timestamp(), 6)
            except Exception:
                pass
    if "Launch Time" in info:
        m = re.match(r"^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d+ [+-]\d{4})$", info["Launch Time"])
        if m:
            try:
                dt = datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S.%f %z")
                info["launchTimeUnixSec"] = round(dt.timestamp(), 6)
            except Exception:
                pass
    return info


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--run-dir", required=True)
    ap.add_argument("--aux-dir", required=True)
    ap.add_argument("--duration", type=int, default=3)
    ap.add_argument("--interval-ms", type=int, default=1)
    ap.add_argument("--max-wait-sec", type=float, default=90.0)
    args = ap.parse_args()

    if not (1 <= args.duration <= 5):
        raise SystemExit("duration must be in [1, 5] seconds")
    if not (1 <= args.interval_ms <= 10):
        raise SystemExit("interval-ms must be in [1, 10]")

    run_dir = Path(args.run_dir)
    aux_dir = Path(args.aux_dir)
    trigger_path = aux_dir / "sample_trigger.json"
    meta_path = aux_dir / "sampler_meta.json"
    raw_path = aux_dir / "sample_raw.txt"
    abort_path = run_dir / "abort"
    host_path = run_dir / "host.json"
    sup_path = run_dir / "supervisor.json"

    stop_flag = {"stopped": False}
    child_proc = {"proc": None}

    def handle_sig(_signum, _frame):
        stop_flag["stopped"] = True
        p = child_proc["proc"]
        if p is not None and p.poll() is None:
            try:
                p.terminate()
            except Exception:
                pass

    signal.signal(signal.SIGTERM, handle_sig)
    signal.signal(signal.SIGINT, handle_sig)

    meta = {
        "armedAtUnixSec": round(time.time(), 6),
        "armedAtMonoSec": round(time.monotonic(), 6),
        "durationSec": args.duration,
        "intervalMs": args.interval_ms,
        "invoked": False,
        "status": "ARMED",
    }
    write_atomic(meta_path, meta)

    t0 = time.monotonic()
    while not stop_flag["stopped"] and (time.monotonic() - t0) < args.max_wait_sec:
        if abort_path.exists():
            meta["status"] = "ABORTED_BEFORE_TRIGGER"
            meta["abortReason"] = abort_path.read_text(encoding="utf-8", errors="replace").strip()
            write_atomic(meta_path, meta)
            return 0
        if sup_path.exists():
            meta["status"] = "SUPERVISOR_EXITED_BEFORE_TRIGGER"
            write_atomic(meta_path, meta)
            return 0
        if trigger_path.exists():
            break
        time.sleep(0.025)

    if stop_flag["stopped"]:
        meta["status"] = "SIGNALED_BEFORE_TRIGGER"
        write_atomic(meta_path, meta)
        return 0

    if not trigger_path.exists():
        meta["status"] = "TRIGGER_TIMEOUT"
        write_atomic(meta_path, meta)
        return 0

    trigger_seen_unix = time.time()
    trigger_seen_mono = time.monotonic()
    trigger = json.loads(trigger_path.read_text(encoding="utf-8"))
    pid = int(trigger["pid"])
    meta["trigger"] = trigger
    meta["triggerSeenUnixSec"] = round(trigger_seen_unix, 6)
    meta["triggerSeenMonoSec"] = round(trigger_seen_mono, 6)
    meta["triggerIpcLatencyMs"] = round((trigger_seen_unix - float(trigger["godotUnixSec"])) * 1000.0, 3)

    # Fail-closed verification against supervisor host.json and live process identity
    if abort_path.exists():
        meta["status"] = "REFUSED_ABORT_PRESENT"
        write_atomic(meta_path, meta)
        return 0
    if not host_path.exists():
        meta["status"] = "REFUSED_NO_HOST_TELEMETRY"
        write_atomic(meta_path, meta)
        return 0
    host = json.loads(host_path.read_text(encoding="utf-8"))
    if host.get("pid") != pid:
        meta["status"] = "REFUSED_PID_MISMATCH"
        meta["hostPid"] = host.get("pid")
        write_atomic(meta_path, meta)
        return 0
    samples = host.get("samples", [])
    latest = samples[-1] if samples else {}
    if latest.get("thermalState") != "nominal" or latest.get("pmsetThermWarn") is not False or latest.get("externalConnected") is not True:
        meta["status"] = "REFUSED_HOST_CONDITION"
        meta["latestHostSample"] = latest
        write_atomic(meta_path, meta)
        return 0

    birth_before = pid_birth(pid)
    comm_before = pid_comm(pid)
    meta["pid"] = pid
    meta["pidBirthBefore"] = birth_before
    meta["pidCommBefore"] = comm_before
    if not birth_before or not comm_before or "Godot" not in comm_before:
        meta["status"] = "REFUSED_NOT_GODOT_PID"
        write_atomic(meta_path, meta)
        return 0

    cmd = ["/usr/bin/sample", str(pid), str(args.duration), str(args.interval_ms), "-mayDie", "-file", str(raw_path)]
    meta["command"] = cmd
    meta["invoked"] = True
    meta["status"] = "RUNNING"
    pre_unix = time.time()
    pre_mono = time.monotonic()
    meta["sampleLaunchUnixSec"] = round(pre_unix, 6)
    meta["sampleLaunchMonoSec"] = round(pre_mono, 6)
    write_atomic(meta_path, meta)

    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    child_proc["proc"] = proc
    aborted_mid = False
    deadline = pre_mono + args.duration + 18.0
    while proc.poll() is None:
        if stop_flag["stopped"] or abort_path.exists():
            aborted_mid = True
            proc.terminate()
            break
        if time.monotonic() > deadline:
            aborted_mid = True
            proc.terminate()
            break
        time.sleep(0.05)

    try:
        stdout, stderr = proc.communicate(timeout=5)
    except subprocess.TimeoutExpired:
        proc.kill()
        stdout, stderr = proc.communicate()

    post_unix = time.time()
    post_mono = time.monotonic()
    birth_after = pid_birth(pid)

    meta["sampleFinishUnixSec"] = round(post_unix, 6)
    meta["sampleFinishMonoSec"] = round(post_mono, 6)
    meta["sampleWallElapsedSec"] = round(post_mono - pre_mono, 4)
    meta["exitCode"] = proc.returncode
    meta["abortedMidSample"] = aborted_mid
    meta["pidBirthAfter"] = birth_after
    meta["pidBirthMatchedBeforeAfter"] = (birth_before == birth_after) if birth_after else None
    meta["stdout"] = stdout.strip()
    meta["stderr"] = stderr.strip()
    meta["rawFileExists"] = raw_path.exists()
    meta["rawFileBytes"] = raw_path.stat().st_size if raw_path.exists() else 0
    meta["sampleHeaders"] = parse_sample_headers(raw_path)
    meta["status"] = "ABORTED_MID_SAMPLE" if aborted_mid else ("COMPLETED" if proc.returncode == 0 else "SAMPLE_NONZERO_EXIT")
    write_atomic(meta_path, meta)
    return 0


if __name__ == "__main__":
    sys.exit(main())
