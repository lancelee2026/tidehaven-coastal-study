#!/usr/bin/env python3
"""
Non-sudo macOS host telemetry logger for TE-OCEAN-ENERGY-01 (S1 / S2-A).
Polls Godot PID %CPU & RSS, AppleSmartBattery OS API power telemetry (system-level API readings,
NOT an external wattmeter and NOT game-exclusive wattage), AC charging vs battery discharge state,
NSProcessInfo.thermalState via /tmp/check_thermal, and pmset -g therm.
"""
import json, os, re, subprocess, sys, time
from pathlib import Path

MAX_PLAUSIBLE_WATTS = 200.0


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
        cap_pct = _parse_ioreg_int(out, "CurrentCapacity")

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

        # Separate charging vs discharging magnitudes explicitly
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
            "batteryCapacityPct": cap_pct,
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


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "--self-test":
        # Verify signed 64-bit two's-complement decoding, outlier guard, and live ioreg read
        assert _decode_signed_i64(18446744073709542416) == -9200  # -9.2 W discharge
        assert _decode_signed_i64(12285) == 12285
        w_ok, o_ok = _parse_ioreg_mw('"BatteryPower"=18446744073709542416', "BatteryPower")
        assert w_ok == -9.2 and o_ok is None, (w_ok, o_ok)
        w_bad, o_bad = _parse_ioreg_mw('"SystemPowerIn"=999999999', "SystemPowerIn")
        assert w_bad is None and o_bad is not None, (w_bad, o_bad)
        live = read_power()
        print("SELF_TEST_PASS", json.dumps(live))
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
