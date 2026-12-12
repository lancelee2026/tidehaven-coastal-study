"""Recompute pose and short-window metrics from authenticated raw reports."""
import collections
import gzip
import hashlib
import json
import math
from pathlib import Path
import subprocess

ROOT = Path("handoff/evidence/g32/r01")
SOURCE = "bda9662e323b0d08b3d926436147e8f6b273bdf4"
PUBLIC = "ff5844bd733e3dad0648f09d62ba63b949f8ef6d"
SNAP = ["git", "-C", "../.hs09-github-snapshot"]


def digest(data):
    return hashlib.sha256(data).hexdigest()


def horizontal(a, b):
    return math.hypot(a[0] - b[0], a[2] - b[2])


def pose(run):
    evidence = run.get("restoreEvidence", {})
    if not evidence:
        return None
    summary = {}
    for actor, row in evidence["actors"].items():
        disk, observed = row["disk"], row["p0"]
        geom = row["p0Geometry"]
        previous = observed
        steps = []
        for after in row["postPhysics"]:
            limit = 1.18 * (after["physicsFrame"] - previous["physicsFrame"]) / evidence["physicsTPS"] + .08
            steps.append({"observed": horizontal(after["at"], previous["at"]), "limit": limit})
            previous = after
        summary[actor] = {"p0XZ": horizontal(disk["at"], observed["at"]),
                          "p0Y": abs(disk["at"][1] - observed["at"][1]),
                          "p0Yaw": abs(math.remainder(disk["yaw"] - observed["yaw"], 2 * math.pi)),
                          "supportGap": abs(observed["at"][1] - geom["supportAt"][1]) if geom["supportAt"] else None,
                          "overlaps": geom["capsuleOverlaps"], "steps": steps}
    walk = evidence.get("fisherWalk", {})
    if walk.get("samples"):
        last = walk["samples"][-1]
        summary["fisherArrival"] = {"gap": horizontal(last["actor"]["at"], walk["targetAt"]),
                                    "grounded": last["grounded"], "state": last["actor"]["state"]}
    save = evidence.get("freshSave", {})
    if save:
        summary["freshF5"] = {"poseError": math.dist(save["beforeF5"]["at"], save["savedFisher"]["at"]),
                              "sha256": save["sha256"], "target": save["savedFisher"]["target"],
                              "dwell": save["savedFisher"]["dwell"]}
    return summary


def frames(run, host):
    rows = []
    for win in run.get("windows", []):
        ms = sorted(win["rawFrameMs"])
        if not ms:
            continue
        start, end, label = win["startUnix"], win["endUnix"], win["label"]
        samples = [s for s in host["samples"] if start <= s["unixSec"] <= end and s["phase"] == label]
        elapsed = math.fsum(ms) / 1000
        rows.append({"label": label, "startUnix": start, "endUnix": end,
                     "n": len(ms), "seconds": elapsed, "fps": len(ms)/elapsed,
                     "p95": ms[math.floor((len(ms)-1)*.95)], "p99": ms[math.floor((len(ms)-1)*.99)],
                     "max": ms[-1], "gt50": sum(x > 50 for x in ms), "gt100": sum(x > 100 for x in ms),
                     "ge1000": sum(x >= 1000 for x in ms), "gpuTimer": win["gpuTimerStatus"],
                     "focused": [e.get("focused") for e in (win["before"], win["after"])],
                     "thermal": dict(collections.Counter(s["thermalState"] for s in samples)),
                     "power": dict(collections.Counter(s["powerMode"] for s in samples)),
                     "times": [s["unixSec"] for s in samples]})
    return rows


def read_report(folder, report, private=None):
    p = folder / report["file"]
    data = p.read_bytes()
    assert digest(data) == report["sha256"]
    assert data == subprocess.check_output([*SNAP, "show", f"{PUBLIC}:{p}"])
    return json.loads(gzip.decompress(data))


def audit_development():
    result = {}
    for label in ("runtime", "pose_closure", "pose_closure_e2"):
        folder = ROOT / label
        index = json.loads((folder / "index.json").read_text())
        rows = []
        for collection in ("preflight", "preflightAndGeometry"):
            entries = index.get(collection, [])
            if isinstance(entries, list):
                for r in entries:
                    if "file" in r:
                        read_report(folder, r)
        for row in index["runs"]:
            head = row.get("runtimeHead")
            if head:
                subprocess.run(["git","merge-base","--is-ancestor",head,"a9b56ad"],check=True)
            files = {}
            raw_verified = []
            for r in row.get("files", []):
                f = r["file"]
                kind = f.split(".")[-3]
                files[kind] = read_report(folder,r)
                original = Path("/tmp") / (row.get("id") or row.get("runId") or "_") / (kind + ".json")
                expected = r.get("originalSha256") or r.get("rawSha256") or r.get("localRawSha256")
                if original.exists() and expected:
                    assert digest(original.read_bytes()) == expected, original.name
                    raw_verified.append(kind)
            run, host = files.get("run") or {}, files.get("host") or {}
            man = run.get("manifest") or {}
            if host and man.get("pid"):
                assert host["pid"] == man["pid"] == files["supervisor"]["gamePid"]
            if head and man.get("sourceSha"):
                assert head == man["sourceSha"]
            diff = subprocess.check_output(["git","diff","--numstat",head,SOURCE,"--","godot/"],text=True).splitlines() if head else None
            rows.append({"label":row.get("case",row.get("mode")),"head":head,"pid":man.get("pid"),
                         "diff":diff,"rawHashesVerified":raw_verified,"runnerSha256":row.get("runnerSha256"),
                         "files":row.get("files",[]),"checks":run.get("checks"),
                         "pose":pose(run),"windows":frames(run,host) if host else []})
        result[label] = rows
    return result


if __name__ == "__main__":
    print(json.dumps(audit_development(),indent=2))
