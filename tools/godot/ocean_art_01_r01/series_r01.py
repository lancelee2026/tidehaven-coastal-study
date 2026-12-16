"""One bounded serial pass for TE-OCEAN-ART-01-R01. No automatic retries."""
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
os.chdir(ROOT)
sys.path.insert(0, str(ROOT / "tools/godot/ocean_energy_s1"))
from host_telemetry import read_power, read_thermal  # noqa: E402

os.environ["TIDEHAVEN_THERM_HELPER"] = "/tmp/tidehaven-thermal-01/check_thermal"


def wait_nominal(min_consecutive: int = 5) -> tuple[float, str]:
    started = time.time()
    stable = 0
    pmode = "UNKNOWN"
    for _ in range(72):
        t = read_thermal()
        pmode = read_power()["powerMode"]
        if t["thermalState"] not in ("nominal", "fair") or t["pmsetThermWarn"] is not False:
            sys.exit(f"STOP thermal: {t}")
        stable = stable + 1 if (t["thermalState"] == "nominal" and pmode in ("AC_FULL", "AC_CHARGING")) else 0
        if stable >= min_consecutive:
            return round(time.time() - started, 2), pmode
        time.sleep(5)
    sys.exit("STOP no cool nominal start after 360s")


def main() -> int:
    results = []
    for item in sys.argv[1:]:
        case, mode = item.split(":", 1)
        wait_s, pmode = wait_nominal(5)
        with tempfile.NamedTemporaryFile(prefix=f"r01-{case}-{mode}-", dir="/tmp", delete=False) as f:
            log_path = f.name
            print(f"[START] {case}:{mode} wait={wait_s}s power={pmode} log={log_path}", flush=True)
            res = subprocess.run(
                ["bash", "tools/godot/ocean_art_01_r01/run_r01.sh", case, mode],
                stdout=f,
                stderr=subprocess.STDOUT,
            )
        log = Path(log_path).read_text(errors="replace")
        run_dir = Path(log.splitlines()[0].strip()) if log.splitlines() else None
        script_err = "SCRIPT ERROR" in log or "Parse Error" in log or "SHADER ERROR" in log
        print(f"[DONE] {case}:{mode} rc={res.returncode} dir={run_dir} scriptErr={script_err}", flush=True)
        entry = {"case": case, "mode": mode, "rc": res.returncode, "dir": str(run_dir), "log": log_path, "scriptErr": script_err}
        if run_dir and (run_dir / "run.json").exists():
            d = json.loads((run_dir / "run.json").read_bytes())
            s = json.loads((run_dir / "supervisor.json").read_bytes())
            entry["stop"] = d.get("stop")
            entry["manifestErrors"] = d.get("manifestErrors")
            entry["checks"] = d.get("checks")
            entry["supervisor"] = s
            if d.get("windows"):
                w0 = d["windows"][0]
                entry["windowSummary"] = {"label": w0.get("label"), "n": len(w0.get("rawFrameMs", [])), "secs": w0.get("secs"), "fps": w0.get("fps")}
            print(json.dumps(entry, ensure_ascii=False), flush=True)
        results.append(entry)
        if script_err:
            sys.exit(f"STOP script/shader error in {case}:{mode}, see {log_path}")
        if case != "protect" and res.returncode != 0:
            sys.exit(f"STOP non-zero exit {res.returncode} in {case}:{mode}, see {log_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
