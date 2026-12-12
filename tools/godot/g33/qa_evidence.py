"""Verify G33-A development report provenance and recompute the frozen short window."""
import collections
import gzip
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess

EVIDENCE = Path("handoff/evidence/g33/a")
RAW = Path("handoff/g30_trial_evidence/g33/a/strict-runs")
SOURCE = "c6bb1c9908336355a0c2c63fb66bb70ae1a227e2"
DEV = "044a93933e14101fc5297e24d3e9c72d06cc70b0"
BASE = "c21119aef31aef56b78fbe0b2bd7638d617db072"
SNAP = ["git", "-C", "../.hs09-github-snapshot"]
RUN_IDS = ("g33_play.hzNAGP", "g33_play.jWyoKf", "g33_play.LiHeEP",
           "g33_replay.bARvTI", "g33_off.vA2PpT", "g33_perf.AIlIul")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    return json.loads(path.read_bytes())


def redact(value):
    if isinstance(value, str):
        if re.match(r"^(?:/Users/[^/]+/|/(?:private/)?tmp/)", value):
            return "[isolated reference]/" + Path(value).name
    if isinstance(value, list):
        return [redact(item) for item in value]
    if isinstance(value, dict):
        return {k: redact(item) for k, item in value.items()}
    return value


def metrics(run, host):
    measured = []
    for w in run.get("windows", []):
        samples = [s for s in host["samples"] if w["startUnix"] <= s["unixSec"] <= w["endUnix"]
                   and s["phase"] == w["label"]]
        ms = sorted(w["rawFrameMs"])
        duration = math.fsum(ms) / 1000
        measured.append({
            "label": w["label"], "elapsed": duration, "frames": len(ms), "fps": len(ms)/duration,
            "p95": ms[math.floor((len(ms)-1)*.95)], "p99": ms[math.floor((len(ms)-1)*.99)],
            "max": ms[-1], "gt23_012": sum(x > 23.012 for x in ms),
            "gt50": sum(x > 50 for x in ms), "gt100": sum(x > 100 for x in ms),
            "gte1000": sum(x >= 1000 for x in ms), "gpuTimer": w["gpuTimerStatus"],
            "window": [w["startUnix"], w["endUnix"]],
            "focused": [e["focused"] for e in (w["before"], w["after"])],
            "thermal": dict(collections.Counter(s["thermalState"] for s in samples)),
            "power": dict(collections.Counter(s["powerMode"] for s in samples)),
            "sampleTimes": [s["unixSec"] for s in samples],
        })
    return measured


def main():
    index = read(EVIDENCE/"index.json")
    assert len(index["strictRuns"]) == len(RUN_IDS) == 6
    assert len(subprocess.check_output([*SNAP,"diff","--name-only",BASE,DEV]).splitlines()) == 31
    for name in subprocess.check_output([*SNAP,"diff","--name-only",BASE,DEV,"--","godot/"],text=True).splitlines():
        assert subprocess.check_output([*SNAP,"show",f"{DEV}:{name}"]) == subprocess.check_output(["git","show",f"{SOURCE}:{name}"])
    result = []
    for row, suffix in zip(index["strictRuns"], RUN_IDS):
        folder = RAW/("tidehaven-g32-r01."+suffix)
        path = EVIDENCE/row["publicFile"]
        data = path.read_bytes()
        assert sha(data) == row["publicFileSha256"]
        assert data == subprocess.check_output([*SNAP,"show",f"{DEV}:{path}"])
        report = json.loads(gzip.decompress(data))
        hashes = {}
        for key in ("run","host","supervisor"):
            raw = (folder/f"{key}.json").read_bytes()
            assert redact(json.loads(raw)) == report[key]
            hashes[key] = sha(raw)
        run,host,sup = [report[k] for k in ("run","host","supervisor")]
        assert row["gamePid"] == host["pid"] == sup["gamePid"]
        assert sup["gameBirth"] == row["pidBirth"]
        head = row["runtimeHead"]
        subprocess.run(["git","merge-base","--is-ancestor",head,"ff19399"],check=True)
        runner = subprocess.check_output(["git","show",f"{head}:tools/godot/g33/story_runner.gd"])
        assert sha(runner) == row["runnerSha256"]
        diffs = subprocess.check_output(["git","diff","--numstat",head,SOURCE,"--","godot/"],text=True).splitlines()
        if man := run.get("manifest"):
            assert man["pid"] == sup["gamePid"] and man["sourceSha"] == head
        result.append({"case":row["id"],"head":head,"pid":host["pid"],"birth":sup["gameBirth"],
                       "source":row["source"],"runnerSha256":row["runnerSha256"],"diff":diffs,
                       "originalHashes":hashes,"publicGzipSha256":sha(data),"checks":run.get("checks"),
                       "exit":sup["gameExit"],"stop":sup["stop"],"performance":metrics(run,host),
                       "townWalk":run.get("townDynamic")})
    pending = sha((RAW/("tidehaven-g32-r01."+RUN_IDS[2])/"pending.json").read_bytes())
    completed = sha((RAW/("tidehaven-g32-r01."+RUN_IDS[2])/"slot.json").read_bytes())
    assert pending == index["strictRuns"][3]["stagedInputSha256"] == sha((RAW/("tidehaven-g32-r01."+RUN_IDS[3])/"slot.json").read_bytes())
    assert completed == index["strictRuns"][4]["stagedInputSha256"] and completed != pending
    print(json.dumps({"source":SOURCE,"devPublic":DEV,"devPendingSha256":pending,
                      "devCompletedSha256":completed,"runs":result},indent=2))


if __name__ == "__main__":
    main()
