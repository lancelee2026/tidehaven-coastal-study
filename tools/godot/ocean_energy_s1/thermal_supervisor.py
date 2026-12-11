"""Own both strict-mode children and stop the run if its monitor disappears."""
import os
from pathlib import Path
import subprocess
import sys
import time

from host_telemetry import pid_birth, write_atomic


def supervise(directory, interval, command):
    if float(interval) != 5:
        raise ValueError("strict thermal sampling requires a 5s interval")
    limit = float(os.environ["TIDEHAVEN_THERM_TIMEOUT"])
    if not 0 < limit <= 210:
        raise ValueError("strict thermal watchdog must be in (0, 210] seconds")
    if directory.is_symlink() or not directory.resolve().is_relative_to(Path("/tmp").resolve()):
        raise ValueError("strict thermal directory must be inside /tmp")
    if any(directory.iterdir()):
        # A deliberate F9 fixture may be staged as slot.json.
        if {p.name for p in directory.iterdir()} != {"slot.json"}:
            raise ValueError("strict thermal run directory contains previous outputs")
    if command.count("--g10-qa-slot") != 1:
        raise ValueError("strict thermal run requires one isolated slot")
    slot = Path(command[command.index("--g10-qa-slot") + 1])
    if slot.resolve() != directory.resolve() / "slot.json" or slot.is_symlink():
        raise ValueError("strict thermal slot must be slot.json inside the run directory")

    host, phase, abort = (directory / name for name in ("host.json", "phase", "abort"))
    started = last_update = time.monotonic()
    last_file = None
    stopped_at = None
    reason = None
    logger = None
    game = subprocess.Popen(command)
    birth = None
    try:
        birth = pid_birth(game.pid)
        logger = subprocess.Popen([sys.executable, str(Path(__file__).with_name("host_telemetry.py")),
                                   str(game.pid), str(host), str(phase), interval, str(abort)])
        while game.poll() is None:
            now = time.monotonic()
            stamp = host.stat().st_mtime_ns if host.exists() else None
            if stamp != last_file:
                last_file, last_update = stamp, now
            if stopped_at is None:
                if abort.exists():
                    reason = abort.read_text().strip()
                if not reason and logger.poll() is not None:
                    reason = "TELEMETRY_PROCESS_EXITED"
                if not reason and now - last_update >= 15:
                    reason = "TELEMETRY_STALE"
                if not reason and now - started >= limit:
                    reason = "WATCHDOG_TIMEOUT"
                if reason:
                    stopped_at = now
                    if not abort.exists():
                        marker = directory / "supervisor-stop.tmp"
                        marker.write_text(reason + "\n")
                        marker.replace(abort)
            elif now - stopped_at >= 7:
                game.terminate()
                break
            time.sleep(0.1)
    finally:
        # Direct children remain owned until wait/poll reaps them. No signal is
        # sent via a PID obtained from a log, marker or external process list.
        if game.poll() is None:
            game.terminate()
            try:
                game.wait(timeout=5)
            except subprocess.TimeoutExpired:
                game.kill()
                game.wait()
        if logger is not None:
            try:
                logger.wait(timeout=2)
            except subprocess.TimeoutExpired:
                logger.terminate()
                try:
                    logger.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    logger.kill()
                    logger.wait()
        reason = reason or (abort.read_text().strip() if abort.exists() else None)
        write_atomic(directory / "supervisor.json", {
            "gamePid": game.pid, "gameBirth": birth, "gameExit": game.returncode,
            "loggerPid": logger.pid if logger else None,
            "loggerExit": logger.returncode if logger else None, "stop": reason,
        })
    return 3 if reason else game.returncode


if __name__ == "__main__":
    sys.exit(supervise(Path(sys.argv[1]), sys.argv[2], sys.argv[3:]))
