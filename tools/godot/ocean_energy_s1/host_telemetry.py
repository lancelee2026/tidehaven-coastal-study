#!/usr/bin/env python3
"""
Non-sudo macOS host telemetry logger for TE-OCEAN-ENERGY-01 S1-A.
Polls Godot PID %CPU & RSS, AppleSmartBattery SystemPowerIn/SystemLoad (SYSTEM total wall power,
explicitly NOT game-exclusive), NSProcessInfo.thermalState via /tmp/check_thermal, and pmset -g therm.
"""
import json, os, re, subprocess, sys, time
from pathlib import Path

def read_power():
    try:
        out = subprocess.check_output(["ioreg", "-rc", "AppleSmartBattery"], text=True, timeout=3)
        def get_mw(key):
            m = re.search(rf'"{key}"\s*=\s*(-?\d+)', out)
            return round(int(m.group(1)) / 1000.0, 3) if m else None
        return {
            "systemPowerInW": get_mw("SystemPowerIn"),
            "systemLoadW": get_mw("SystemLoad"),
            "batteryPowerW": get_mw("BatteryPower"),
        }
    except Exception:
        return {"systemPowerInW": None, "systemLoadW": None, "batteryPowerW": None}

def read_thermal():
    st = None
    try:
        if os.path.exists("/tmp/check_thermal"):
            st = int(subprocess.check_output(["/tmp/check_thermal"], text=True, timeout=2).strip())
    except Exception:
        pass
    names = {0: "nominal", 1: "fair", 2: "serious", 3: "critical"}
    pm = ""
    try:
        pm = subprocess.check_output(["pmset", "-g", "therm"], text=True, timeout=2).strip()
    except Exception:
        pass
    return {"thermalStateRaw": st, "thermalState": names.get(st, "NOT_AVAILABLE"), "pmsetThermWarn": ("warning level" in pm.lower() and "no thermal warning" not in pm.lower())}

def read_pid(pid):
    try:
        out = subprocess.check_output(["ps", "-o", "%cpu=,rss=", "-p", str(pid)], text=True, timeout=2).strip()
        if not out:
            return None
        parts = out.split()
        return {"cpuPct": round(float(parts[0]), 1), "rssMiB": round(int(parts[1]) / 1024.0, 1)}
    except Exception:
        return None

def main():
    pid = int(sys.argv[1])
    out_json = Path(sys.argv[2])
    marker_file = Path(sys.argv[3])
    interval = float(sys.argv[4]) if len(sys.argv) > 4 else 5.0
    abort_file = Path(sys.argv[5]) if len(sys.argv) > 5 else Path("/tmp/s1a_thermal_abort")
    if abort_file.exists():
        abort_file.unlink()

    t0 = time.monotonic()
    samples = []
    serious_streak = 0
    while True:
        ps = read_pid(pid)
        if ps is None:
            break
        phase = marker_file.read_text().strip() if marker_file.exists() else "init"
        pwr = read_power()
        thm = read_thermal()
        if thm["thermalStateRaw"] is not None and thm["thermalStateRaw"] >= 2:
            serious_streak += 1
            if serious_streak >= 6:
                abort_file.write_text(f"THERMAL_{thm['thermalState']}\n")
        else:
            serious_streak = 0
        samples.append({
            "tSec": round(time.monotonic() - t0, 1),
            "phase": phase,
            "godotCpuPct": ps["cpuPct"],
            "godotRssMiB": ps["rssMiB"],
            "systemTotalPowerInW": pwr["systemPowerInW"],
            "systemTotalLoadW": pwr["systemLoadW"],
            "batteryPowerW": pwr["batteryPowerW"],
            "thermalState": thm["thermalState"],
            "thermalStateRaw": thm["thermalStateRaw"],
            "pmsetThermWarn": thm["pmsetThermWarn"],
        })
        out_json.write_text(json.dumps({
            "note": "systemTotalPowerInW & systemTotalLoadW are TOTAL macOS system input watts (not game-exclusive); SoC/ambient temperatures are NOT_AVAILABLE without sudo.",
            "sampleCount": len(samples),
            "samples": samples,
        }, indent=2))
        time.sleep(interval)

if __name__ == "__main__":
    main()
