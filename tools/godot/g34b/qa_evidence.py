"""Package independent QA evidence with private paths and slot bytes filtered."""
import argparse
import gzip
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import re
import shutil
import subprocess

HERE = Path(__file__).resolve()
ROOT = HERE.parents[3]
OUT = ROOT / "handoff/evidence/g34b/independent"
SOURCE = "934658a7b88eef051c148b4bb955d505d69dc79f"
DEVELOPMENT = "f79ced15e8aa2c2f9a80838b1c15a5e81fdfac76"
BUILD = "6afba315a8d2f8f4007b097adda942b86147ff47"
SHOTS = ("qa_whale_pass", "qa_dolphin_pass", "qa_reef_copperband", "qa_reef_abalone", "05_crab_returns")

spec = importlib.util.spec_from_file_location("qa_shared", HERE.parents[1] / "g34a/qa_evidence.py")
shared = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shared)


def redact(value, run):
    if isinstance(value, dict):
        return {k: redact(v, run) for k, v in value.items()}
    if isinstance(value, list):
        return [redact(v, run) for v in value]
    if isinstance(value, str):
        return re.sub(r"/(?:private/)?tmp/te-g34b-iqa-[A-Za-z0-9._-]+",
                      "/tmp/<isolated-run>", shared.scrub(value, run))
    return value


def package_run(marker):
    run = Path(marker.read_text().strip())
    archive = marker.parent
    label = marker.stem
    console = archive / (label + ".console.log")
    received = {}
    files = {}
    for kind in ("run", "host", "supervisor"):
        source = run / (kind + ".json")
        if not source.is_file():
            continue
        data = json.loads(source.read_bytes())
        received[kind] = data
        leaf = label + "-" + kind + ".json.gz"
        target = OUT / leaf
        target.write_bytes(gzip.compress(json.dumps(
            redact(data, run), ensure_ascii=False, separators=(",", ":")).encode(), mtime=0))
        files[kind] = {"file": leaf, "originalSha256": shared.sha(source), "publishedSha256": shared.sha(target)}
    axes = received.get("run", {})
    manifest = axes.get("manifest", {})
    host = received.get("host", {})
    supervisor = received.get("supervisor", {})
    matching_pids = bool(supervisor.get("gameBirth") and supervisor.get("loggerPid")
                         and supervisor.get("gamePid") == host.get("pid") == manifest.get("pid"))
    details = {"checks": axes.get("checks", {}), "manifestErrors": axes.get("manifestErrors", []),
               "source": manifest.get("productionSourceSha"), "gameExit": supervisor.get("gameExit"),
               "stop": supervisor.get("stop"), "attested": matching_pids and not supervisor.get("stop"),
               "thermal": sorted({x["thermalState"] for x in host.get("samples", [])}),
               "power": sorted({x["powerMode"] for x in host.get("samples", [])}), "files": files}
    if console.is_file():
        details["privateConsole"] = {"bytes": console.stat().st_size, "sha256": shared.sha(console)}
        details["startupAndErrors"] = [
            redact(line, run) for line in console.read_text(errors="replace").splitlines()
            if line.startswith(("Godot Engine", "Metal ", "TE_G08_READY", "SCRIPT ERROR", "ERROR:", "THERMAL "))
        ][:35]
    details["executionState"] = (
        "ATTESTED_WITH_FAILED_CHECK" if details["attested"] and False in details["checks"].values()
        else "ATTESTED" if details["attested"] and details["checks"]
        else "TEST_INVALID")
    return run, received, details


def formal_metrics(report, host, details):
    if not report.get("windows"):
        return None
    window = report["windows"][0]
    raw = window["rawFrameMs"]
    if not raw or "windowValidation" not in report:
        return None
    rows = [s for s in host["samples"] if s["phase"] == window["label"]]
    measurements = shared.metrics(raw)
    order = sorted(raw)
    measurements.update({
        "p95NearestRankMs": order[math.ceil(.95 * len(order)) - 1],
        "p99NearestRankMs": order[math.ceil(.99 * len(order)) - 1],
        "seconds": measurements["sumMs"] / 1000, "gpu": window["gpuTimerStatus"],
        "cpuRenderMs": window["cpuRenderMs"], "before": window["before"], "after": window["after"],
        "renderCounters": window["finalCounters"], "renderCounterSamples": window["counters"],
        "sceneValidation": report["windowValidation"],
        "thermalWindow": sorted({x["thermalState"] for x in rows}),
        "hostSampleCount": len(rows),
        "hostMaxGapS": max((b["tSec"] - a["tSec"] for a, b in zip(rows, rows[1:])), default=None),
        "systemLoadApiW": [x["systemLoadApiW"] for x in rows],
        "rssMiB": [x["godotRssMiB"] for x in rows],
        "powerMode": sorted({x["powerMode"] for x in rows}),
        "batteryDischargeApiW": [x["batteryDischargeApiW"] for x in rows],
        "manifestCatClips": report["manifest"]["catClips"]
    })
    manifest = report["manifest"]
    required = ("g12SpaceEnabled", "g20Coast", "g22Boating", "g23R01", "g23Town", "g24CoastLife",
                "g25SeaLife", "g26ReefHabitat", "g27Dive", "g28Wreck", "g29Bicycle", "g30Cat",
                "seaArtA01", "seaArtA02", "seaArtA03", "g34aEnabled", "g34aNodePresent",
                "catG30Active", "core", "energyOptEnabled", "lightingEnergyOptEnabled", "sessionIsIsolated")
    measurements["stackManifestPass"] = (
        all(manifest.get(key) is True for key in required)
        and manifest["productionSourceSha"] == SOURCE and manifest["catClips"] == 51
        and manifest["g33b"] is True and manifest["g34bEnabled"] is report["candidateOn"]
        and manifest["g34bNodePresent"] is report["candidateOn"] and manifest["version"].startswith("4.7.2-")
        and manifest["window"] == [1920, 1080] and manifest["cap"] == 60 and manifest["vsync"] == 1
        and manifest["driver"] == "metal" and manifest["method"] == "forward_plus"
        and manifest["quality"] == "medium" and abs(manifest["scale"] - .77) < .01)
    measurements["valid"] = bool(
        measurements["stackManifestPass"] and report["checks"]["validWindow"]
        and measurements["seconds"] >= 30 and details["attested"]
        and not details["manifestErrors"] and len(rows) >= 6
        and all(x["powerMode"] == "AC_FULL" and x["thermalState"] in ("nominal", "fair") for x in rows)
    )
    measurements["thresholdPass"] = bool(measurements["valid"] and measurements["fps"] >= 45
                                         and measurements["p95Ms"] <= 23.012)
    return measurements



def slot_continuity(archive, runs):
    source = archive.parent / "TE-G34B-private/save-3/slot.json.bak"
    active = {}
    for key in ("save", "rollback", "replay"):
        for label, details in runs.items():
            if label.startswith(key + "-") and details["attested"] and details["checks"]:
                marker = archive / (label + ".path")
                path = Path(marker.read_text().strip()) / "slot.json"
                if path.is_file():
                    active[key] = path
    if not source.is_file() or len(active) != 3:
        return {"status":"PARTIAL","observedProcesses": sorted(active)}
    sequence = {"oldUnderwaterB": source, **active}
    old = json.loads(source.read_bytes())
    selector = {
        "backpack": lambda d: d["inventory"]["stacks"],
        "cargo": lambda d: d["worldStates"]["town"]["coastalBoat"]["cargo"],
        "collectedIDs": lambda d: d["inventory"]["collectedForage"],
        "renewableIDsAndGeneration": lambda d: d["inventory"]["renewable"],
        "relationshipValues": lambda d: d["residentLife"]["relationships"],
        "residentIDs": lambda d: sorted(d["residentLife"]["poses"]),
        "questProgress": lambda d: d["residentLife"]["quests"],
        "storyFacts": lambda d: d["residentLife"]["story"]["facts"],
    }
    result = {}
    for label, path in sequence.items():
        slot = json.loads(path.read_bytes())
        equal = {key: probe(slot) == probe(old) for key, probe in selector.items()}
        result[label] = {"slotSHA256":shared.sha(path),"bytes":path.stat().st_size,"rowsMatchOld":equal,
                         "schemaVersion":slot["schemaVersion"],"story":slot["townStory"],
                         "residentVersion":slot["residentLife"]["version"],
                         "waterColumnErrorM":math.hypot(slot["player"]["pos"][0] - old["player"]["pos"][0],
                                                        slot["player"]["pos"][2] - old["player"]["pos"][2]),
                         "savedY":slot["player"]["pos"][1]}
    return {"processOrder":["ON","OFF","ON"],"counts":{key:len(probe(old)) for key,probe in selector.items()},
            "slotEvidence":result,"sameBytesOffToFinalRead":shared.sha(active["rollback"])==shared.sha(active["replay"]),
            "allSelectedFieldsMatch":all(all(row["rowsMatchOld"].values()) for row in result.values())}


def package(archive):
    OUT.mkdir(parents=True, exist_ok=True)
    rows, perf, pictures = {}, {}, {}
    for marker in sorted(archive.glob("*-attempt*.path")):
        run, received, details = package_run(marker)
        rows[marker.stem] = details
        if marker.stem.startswith(("outer-", "reef-")):
            stats = formal_metrics(received.get("run", {}), received.get("host", {}), details)
            if stats:
                perf[marker.stem] = stats
        if not details["attested"]:
            continue
        for stem in SHOTS:
            source = run / (stem + ".jpg")
            if not source.is_file() or stem in pictures:
                continue
            jpeg = OUT / (stem + ".jpg")
            if source.stat().st_size > 500_000:
                from PIL import Image
                with Image.open(source) as original:
                    image = original.copy()
                    image.thumbnail((1600, 900), Image.Resampling.LANCZOS)
                    image.save(jpeg, quality=88, optimize=True)
            else:
                shutil.copyfile(source, jpeg)
            pictures[stem] = {"file":jpeg.name, "capture":"player.camera", "originalSha256":shared.sha(source),
                              "publishedSha256":shared.sha(jpeg), "run":marker.stem}
    shared.write_json(OUT / "performance.json", {
        "method":"all consecutive game frame intervals, floor((n-1)*p) for gate; nearest rank is sensitivity only",
        "fpsFloor":45, "p95CeilingMs":23.012, "minimumSeconds":30, "runs":perf})
    before = json.loads((archive / "real-before.json").read_bytes())
    after = json.loads((archive / "real-after.json").read_bytes())
    shared.write_json(OUT / "real-save-fingerprints.json", {
        "scope":"Five real Tidehaven user:// slots plus backups, read-only", "before":before,
        "after":after, "pathCount":len(before), "identical":before==after})
    trees = subprocess.check_output(["git","ls-tree","-r",SOURCE,"--","godot","docs/story"], cwd=ROOT)
    recorded_sha = (archive / "locked-tree.sha256").read_text().split()[0]
    working = subprocess.run(["git","diff","--exit-code",SOURCE,"--","godot","docs/story"],cwd=ROOT,
                             capture_output=True, check=True)
    assert not working.stdout and hashlib.sha256(trees).hexdigest() == recorded_sha
    shared.write_json(OUT / "zero-production-diff.json", {
        "lockedProduction":SOURCE,"scope":["godot/","docs/story/"],"diffExit":working.returncode,
        "lockedTreeFileCount":len(trees.splitlines()),"lockedTreeListingSHA256":recorded_sha,
        "untrackedProtectedPaths":subprocess.check_output(
            ["git","ls-files","--others","--exclude-standard","--","godot","docs/story"],cwd=ROOT,text=True).splitlines()})
    shared.write_json(OUT / "isolation-chain.json", slot_continuity(archive, rows))
    shared.write_json(OUT / "index.json", {
        "source":SOURCE,"developmentLocal":BUILD,"developmentSnapshot":DEVELOPMENT,
        "runs":rows,"screenshots":pictures,"framesAndStats":"performance.json",
        "realSaves":"real-save-fingerprints.json","zeroDiff":"zero-production-diff.json",
        "crossProcessIsolation":"isolation-chain.json",
        "assetAudit":"asset-audit.json","aliases":"Only local path identifiers are filtered in published JSON. Numeric samples are preserved."})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("private_archive", type=Path)
    package(parser.parse_args().private_archive)
