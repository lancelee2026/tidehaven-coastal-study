#!/usr/bin/env python3
"""
Non-sudo macOS host telemetry logger for TE-OCEAN-ENERGY-01 (S1 / S2-A).
Polls Godot PID %CPU & RSS, AppleSmartBattery OS API power telemetry (system-level API readings,
NOT an external wattmeter and NOT game-exclusive wattage), AC charging vs battery discharge state,
NSProcessInfo.thermalState via /tmp/check_thermal, and pmset -g therm.

S2-A0 upgrades:
- v1/v2 JSON schema compatibility via normalize_sample() (never turns missing values into 0).
- Thermal stop-loss: critical on 1st valid sample, serious on 2 consecutive samples (default 5s),
  or pmset thermal warning immediately writes abort_file. NOT_AVAILABLE is never treated as nominal.
- Real OS verification: CurrentCapacity confirmed 0..100% (checked against MaxCapacity==100).
"""
import json, os, re, subprocess, sys, tempfile, time
from pathlib import Path

MAX_PLAUSIBLE_WATTS = 200.0
SERIOUS_STREAK_LIMIT = 2


def _decode_signed_i64(raw_val: int) -> int:
    """macOS ioreg emits negative 64-bit signed values as unsigned two's-complement integers."""
    if raw_val >= (1 << 63):
        return raw_val - (1 << 64)
    return raw_val


def _parse_ioreg_mw(out: str, key: str):
    """Parse an AppleSmartBattery milliwatt field with signed 64-bit decoding and outlier guard."""
    m = re.search(rf'"{key}"\s*=\s*(-?\d+)', out)
    if not m:
        return None, None
    raw_int = int(m.group(1))
    signed_mw = _decode_signed_i64(raw_int)
    watts = round(signed_mw / 1000.0, 3)
    if abs(watts) > MAX_PLAUSIBLE_WATTS:
        return None, {"key": key, "raw": raw_int, "decodedW": watts, "reason": "outlier_exceeds_200W"}
    return watts, None


def _parse_ioreg_bool(out: str, key: str):
    m = re.search(rf'"{key}"\s*=\s*(Yes|No|true|false|0|1)', out)
    if not m:
        return None
    return m.group(1) in ("Yes", "true", "1")


def _parse_ioreg_int(out: str, key: str):
    m = re.search(rf'"{key}"\s*=\s*(-?\d+)', out)
    return _decode_signed_i64(int(m.group(1))) if m else None


def normalize_sample(sample: dict) -> dict:
    """
    Normalize v1 (S1: systemTotalPowerInW/systemTotalLoadW/batteryPowerW) and
    v2 (S2-A: systemPowerInApiW/systemLoadApiW/batteryPowerSignedApiW) host telemetry samples
    into a unified comparison view WITHOUT fabricating 0 for missing fields.
    """
    is_v2 = ("systemPowerInApiW" in sample) or ("powerMode" in sample)
    sys_in = sample.get("systemPowerInApiW") if is_v2 else sample.get("systemTotalPowerInW")
    sys_load = sample.get("systemLoadApiW") if is_v2 else sample.get("systemTotalLoadW")
    batt = sample.get("batteryPowerSignedApiW") if is_v2 else sample.get("batteryPowerW")
    # Guard legacy v1 unsigned-negative outliers on read without overwriting archived files
    if isinstance(batt, (int, float)) and abs(batt) > MAX_PLAUSIBLE_WATTS:
        batt = None
    if isinstance(sys_in, (int, float)) and abs(sys_in) > MAX_PLAUSIBLE_WATTS:
        sys_in = None
    if isinstance(sys_load, (int, float)) and abs(sys_load) > MAX_PLAUSIBLE_WATTS:
        sys_load = None
    return {
        "schemaVersion": "v2" if is_v2 else "v1",
        "tSec": sample.get("tSec"),
        "phase": sample.get("phase"),
        "godotCpuPct": sample.get("godotCpuPct"),
        "godotRssMiB": sample.get("godotRssMiB"),
        "systemPowerInApiW": sys_in,
        "systemLoadApiW": sys_load,
        "batteryPowerSignedApiW": batt,
        "powerMode": sample.get("powerMode", "LEGACY_V1_UNSPECIFIED"),
        "thermalState": sample.get("thermalState", "NOT_AVAILABLE"),
        "thermalStateRaw": sample.get("thermalStateRaw"),
        "pmsetThermWarn": sample.get("pmsetThermWarn"),
    }


def evaluate_thermal_stop(thm: dict, serious_streak: int) -> tuple:
    """
    Returns (new_serious_streak, abort_reason_or_None).
    - critical (raw == 3): 1st valid sample triggers immediate stop.
    - serious (raw == 2): SERIOUS_STREAK_LIMIT (2) consecutive samples triggers stop.
    - pmsetThermWarn == True: immediate stop.
    - NOT_AVAILABLE (raw is None): resets serious streak, NEVER treated as nominal.
    """
    if thm.get("pmsetThermWarn") is True:
        return serious_streak, "PMSET_THERMAL_WARNING"
    raw = thm.get("thermalStateRaw")
    if raw is None:
        return 0, None
    if raw >= 3:
        return serious_streak + 1, "THERMAL_critical"
    if raw == 2:
        nxt = serious_streak + 1
        if nxt >= SERIOUS_STREAK_LIMIT:
            return nxt, f"THERMAL_serious_streak_{nxt}"
        return nxt, None
    return 0, None


def read_power():
    try:
        out = subprocess.check_output(["ioreg", "-rc", "AppleSmartBattery"], text=True, timeout=3)
        outliers = []

        sys_in_w, o1 = _parse_ioreg_mw(out, "SystemPowerIn")
        sys_load_w, o2 = _parse_ioreg_mw(out, "SystemLoad")
        batt_w, o3 = _parse_ioreg_mw(out, "BatteryPower")
        for o in (o1, o2, o3):
            if o is not None:
                outliers.append(o)

        ext_conn = _parse_ioreg_bool(out, "ExternalConnected")
        is_charging = _parse_ioreg_bool(out, "IsCharging")
        fully_charged = _parse_ioreg_bool(out, "FullyCharged")
        cap_cur = _parse_ioreg_int(out, "CurrentCapacity")
        cap_max = _parse_ioreg_int(out, "MaxCapacity")
        cap_is_pct = (cap_max == 100 and cap_cur is not None and 0 <= cap_cur <= 100)

        if ext_conn is False:
            power_mode = "BATTERY_DISCHARGE"
        elif ext_conn is True and is_charging is True:
            power_mode = "AC_CHARGING"
        elif ext_conn is True and fully_charged is True:
            power_mode = "AC_FULL"
        elif ext_conn is True:
            power_mode = "AC_CONNECTED"
        else:
            power_mode = "UNKNOWN"

        batt_charge_w = round(batt_w, 3) if (batt_w is not None and batt_w > 0.0) else 0.0 if batt_w is not None else None
        batt_discharge_w = round(-batt_w, 3) if (batt_w is not None and batt_w < 0.0) else 0.0 if batt_w is not None else None

        return {
            "systemPowerInApiW": sys_in_w,
            "systemLoadApiW": sys_load_w,
            "batteryPowerSignedApiW": batt_w,
            "batteryChargeApiW": batt_charge_w,
            "batteryDischargeApiW": batt_discharge_w,
            "externalConnected": ext_conn,
            "isCharging": is_charging,
            "fullyCharged": fully_charged,
            "batteryCapacityPct": cap_cur if cap_is_pct else None,
            "batteryCapacityRaw": cap_cur,
            "batteryMaxCapacityRaw": cap_max,
            "powerMode": power_mode,
            "outliersFiltered": outliers,
        }
    except Exception:
        return {
            "systemPowerInApiW": None,
            "systemLoadApiW": None,
            "batteryPowerSignedApiW": None,
            "batteryChargeApiW": None,
            "batteryDischargeApiW": None,
            "externalConnected": None,
            "isCharging": None,
            "fullyCharged": None,
            "batteryCapacityPct": None,
            "batteryCapacityRaw": None,
            "batteryMaxCapacityRaw": None,
            "powerMode": "NOT_AVAILABLE",
            "outliersFiltered": [],
        }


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
    return {
        "thermalStateRaw": st,
        "thermalState": names.get(st, "NOT_AVAILABLE"),
        "pmsetThermWarn": ("warning level" in pm.lower() and "no thermal warning" not in pm.lower()),
    }


def read_pid(pid):
    try:
        out = subprocess.check_output(["ps", "-o", "%cpu=,rss=", "-p", str(pid)], text=True, timeout=2).strip()
        if not out:
            return None
        parts = out.split()
        return {"cpuPct": round(float(parts[0]), 1), "rssMiB": round(int(parts[1]) / 1024.0, 1)}
    except Exception:
        return None


def run_self_test():
    # 1. Signed 64-bit two's-complement decoding
    assert _decode_signed_i64(18446744073709542416) == -9200
    assert _decode_signed_i64(18446744073709550615) == -1001
    assert _decode_signed_i64(12285) == 12285
    w_ok, o_ok = _parse_ioreg_mw('"BatteryPower"=18446744073709542416', "BatteryPower")
    assert w_ok == -9.2 and o_ok is None, (w_ok, o_ok)

    # 2. Outlier guard
    w_bad, o_bad = _parse_ioreg_mw('"SystemPowerIn"=999999999', "SystemPowerIn")
    assert w_bad is None and o_bad is not None, (w_bad, o_bad)

    # 3. v1/v2 schema compatibility without turning missing into 0
    n_v1 = normalize_sample({"tSec": 5.0, "phase": "p1", "systemTotalPowerInW": 17.1, "systemTotalLoadW": None, "batteryPowerW": 18446744073709550.0, "thermalState": "fair", "thermalStateRaw": 1})
    assert n_v1["schemaVersion"] == "v1" and n_v1["systemPowerInApiW"] == 17.1 and n_v1["systemLoadApiW"] is None and n_v1["batteryPowerSignedApiW"] is None
    n_v2 = normalize_sample({"tSec": 5.0, "phase": "p2", "systemPowerInApiW": 12.3, "systemLoadApiW": 12.3, "batteryPowerSignedApiW": -0.5, "powerMode": "AC_FULL", "thermalState": "nominal", "thermalStateRaw": 0})
    assert n_v2["schemaVersion"] == "v2" and n_v2["systemPowerInApiW"] == 12.3 and n_v2["batteryPowerSignedApiW"] == -0.5 and n_v2["powerMode"] == "AC_FULL"

    # 4. Thermal stop-loss policy
    s, r = evaluate_thermal_stop({"thermalStateRaw": 3, "pmsetThermWarn": False}, 0)
    assert r == "THERMAL_critical", (s, r)
    s, r = evaluate_thermal_stop({"thermalStateRaw": 2, "pmsetThermWarn": False}, 0)
    assert s == 1 and r is None, (s, r)
    s, r = evaluate_thermal_stop({"thermalStateRaw": 2, "pmsetThermWarn": False}, s)
    assert s == 2 and r == "THERMAL_serious_streak_2", (s, r)
    s, r = evaluate_thermal_stop({"thermalStateRaw": None, "pmsetThermWarn": False}, 1)
    assert s == 0 and r is None, (s, r)
    s, r = evaluate_thermal_stop({"thermalStateRaw": 0, "pmsetThermWarn": True}, 0)
    assert r == "PMSET_THERMAL_WARNING", (s, r)

    # 5. Live real macOS OS read check
    live_pwr = read_power()
    live_thm = read_thermal()
    print("SELF_TEST_PASS", json.dumps({"livePower": live_pwr, "liveThermal": live_thm}))


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "--self-test":
        run_self_test()
        return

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
    abort_triggered = None
    while True:
        ps = read_pid(pid)
        if ps is None:
            break
        phase = marker_file.read_text().strip() if marker_file.exists() else "init"
        pwr = read_power()
        thm = read_thermal()
        serious_streak, reason = evaluate_thermal_stop(thm, serious_streak)
        if reason is not None and abort_triggered is None:
            abort_triggered = reason
            abort_file.write_text(f"{reason}\n")
        samples.append({
            "tSec": round(time.monotonic() - t0, 1),
            "phase": phase,
            "godotCpuPct": ps["cpuPct"],
            "godotRssMiB": ps["rssMiB"],
            "systemPowerInApiW": pwr["systemPowerInApiW"],
            "systemLoadApiW": pwr["systemLoadApiW"],
            "batteryPowerSignedApiW": pwr["batteryPowerSignedApiW"],
            "batteryChargeApiW": pwr["batteryChargeApiW"],
            "batteryDischargeApiW": pwr["batteryDischargeApiW"],
            "powerMode": pwr["powerMode"],
            "batteryCapacityPct": pwr["batteryCapacityPct"],
            "outliersFiltered": pwr["outliersFiltered"],
            "thermalState": thm["thermalState"],
            "thermalStateRaw": thm["thermalStateRaw"],
            "pmsetThermWarn": thm["pmsetThermWarn"],
        })
        out_json.write_text(json.dumps({
            "schemaVersion": "v2",
            "intervalSec": interval,
            "thermalAbortTriggered": abort_triggered,
            "note": (
                "systemPowerInApiW / systemLoadApiW / batteryPowerSignedApiW are macOS AppleSmartBattery OS API readings "
                "(NOT an external wall wattmeter and NOT game-exclusive wattage). AC charging and battery discharge are "
                "separated via powerMode and batteryChargeApiW/batteryDischargeApiW; unsigned 64-bit negatives are decoded "
                "as signed i64 and >200W outliers are filtered. SoC/ambient temperatures and GPU frame time are NOT_AVAILABLE without sudo/Metal timer."
            ),
            "sampleCount": len(samples),
            "samples": samples,
        }, indent=2))
        time.sleep(interval)


if __name__ == "__main__":
    main()
