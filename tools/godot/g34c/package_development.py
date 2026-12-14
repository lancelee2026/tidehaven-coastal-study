"""Package strict-supervision G34-C evidence, excluding all save bytes."""
import argparse
import gzip
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import re
import subprocess

HERE = Path(__file__).resolve()
ROOT = HERE.parents[3]
OUT = ROOT / "handoff/evidence/g34c/development"
spec = importlib.util.spec_from_file_location("shared", HERE.parents[1] / "g34a/qa_evidence.py")
shared = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shared)

SELECTED_SHOTS = {
    "01-porch-gear", "02-journal-index", "03-outer-gear-whale",
    "04-abalone-before", "05-actual-exchange",
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def safe(value, run):
    if isinstance(value, str):
        redacted = shared.scrub(value, run)
        redacted = re.sub(r"(/tmp/)(?:te-g34c-[A-Za-z0-9._-]+)", r"\1<isolated-run>", redacted)
        redacted = re.sub(r"(?:<production-worktree>/)?(?:\.\./)?_ARCHIVE/[^ \"\n]+", "<isolated-fixture>", redacted)
        return redacted
    if isinstance(value, list):
        return [safe(v, run) for v in value]
    if isinstance(value, dict):
        return {k: safe(v, run) for k, v in value.items()}
    return value


def window_stats(window, host, positions):
    raw = window.get("rawFrameMs", [])
    if not raw:
        return None
    stat = shared.metrics(raw)
    samples = sorted(raw)
    stat["nearestRankP95Ms"] = samples[(95 * len(samples) + 99) // 100 - 1]
    stat["nearestRankP99Ms"] = samples[(99 * len(samples) + 99) // 100 - 1]
    stat["seconds"] = sum(raw) / 1000
    stat["renderCounters"] = window.get("finalCounters")
    stat["routeSamplePathM"] = math.fsum(math.dist(a, b) for a, b in zip(positions, positions[1:]))
    stat["routeSamples"] = len(positions)
    stat["scene"] = window.get("tag", window.get("label"))
    stat["gpu"] = window.get("gpuRenderMs")
    stat["thermalAndPower"] = [
        {k: row.get(k) for k in ("phase", "thermalState", "powerMode", "systemLoadApiW", "godotRssMiB")}
        for row in host.get("samples", [])
        if window.get("startUnix", 0) <= row.get("unixSec", -1) <= window.get("endUnix", -1)
    ]
    return stat


def package(archive, source):
    from PIL import Image
    OUT.mkdir(parents=True, exist_ok=True)
    index, performance, shots = {}, {}, {}
    for entry in sorted(archive.glob("*.path")):
        label = entry.stem
        run = Path(entry.read_text().strip())
        original = archive / "originals" / label
        if original.is_dir():
            source_files = original
        else:
            source_files = run
        raw, files = {}, {}
        for kind in ("run", "host", "supervisor"):
            file = source_files / (kind + ".json")
            if file.is_file():
                blob = file.read_bytes()
                raw[kind] = json.loads(blob)
                leaf = f"{label}-{kind}.json.gz"
                zipped = gzip.compress(json.dumps(safe(raw[kind], run), ensure_ascii=False,
                                                   separators=(",", ":")).encode(), mtime=0)
                (OUT / leaf).write_bytes(zipped)
                files[kind] = {"file":leaf,"originalSha256":digest(blob),"sha256":digest(zipped)}
        game = raw.get("run", {})
        manifest = game.get("manifest", {})
        logger = raw.get("host", {})
        supervisor = raw.get("supervisor", {})
        matched = bool(supervisor.get("gameBirth") and supervisor.get("loggerPid")
                       and supervisor.get("gamePid") == manifest.get("pid") == logger.get("pid")
                       and logger.get("sampleCount", 0) > 0
                       and all(sample.get("godotCpuPct") is not None for sample in logger.get("samples", [])))
        known = {"files":files, "source":manifest.get("productionSourceSha"), "processAttested":matched,
                 "stop":supervisor.get("stop"), "gameExit":supervisor.get("gameExit"),
                 "manifestErrors":game.get("manifestErrors"), "checks":game.get("checks")}
        console = archive / (label + ".console.log")
        if console.is_file():
            known["consoleSha256"] = shared.sha(console)
            known["importantConsoleLines"] = [safe(line,run) for line in
                console.read_text(errors="replace").splitlines()
                if line.startswith(("TE_G08_READY", "ERROR:", "SCRIPT ERROR", "THERMAL ", "WARNING: 7 RIDs"))][:30]
            if not supervisor:
                leaf = f"{label}-launcher.txt.gz"
                (OUT / leaf).write_bytes(gzip.compress(safe(console.read_text(errors="replace"), run).encode(), mtime=0))
                files["launcher"] = {"file":leaf,"originalSha256":shared.sha(console),"sha256":shared.sha(OUT/leaf)}
                known["preflightRejected"] = True
        index[label] = known
        position_samples = [row["player"] for row in game.get("samples", []) if "player" in row]
        result = [window_stats(window, logger, position_samples) for window in game.get("windows", [])]
        if any(result):
            performance[label] = [r for r in result if r]
        if not matched or supervisor.get("stop") or label.startswith("outer-off"):
            continue
        for path in source_files.glob("*.jpg"):
            if path.stem not in SELECTED_SHOTS:
                continue
            if path.stem == "01-porch-gear" and label != "gear-1":
                continue
            key = path.stem
            # Keep the latest attested shot of each role. Untouched originals remain private.
            leaf = key + ".jpg"
            with Image.open(path) as original_image:
                resized = original_image.convert("RGB")
                resized.thumbnail((1440, 810), Image.Resampling.LANCZOS)
                resized.save(OUT / leaf, quality=86, optimize=True)
            shots[key] = {"file":leaf,"camera":"player.camera","run":label,
                          "originalSha256":shared.sha(path),"publishedSha256":shared.sha(OUT/leaf)}
    before = json.loads((archive/"real-before.json").read_bytes())
    after = json.loads((archive/"real-after.json").read_bytes())
    assert len(before)==12 and before==after
    shared.write_json(OUT/"performance.json", {"method":"FPS=N/sum(seconds); historical floor((n-1)*p), nearest rank sensitivity", "runs":performance})
    shared.write_json(OUT/"real-save-fingerprints.json", {"paths":12,"identical":True,"before":before,"after":after})
    prior = "934658a7b88eef051c148b4bb955d505d69dc79f"
    locked = subprocess.check_output(["git","ls-tree","-r",source,"--","godot","docs/story"],cwd=ROOT)
    frozen_diff = subprocess.check_output(["git","diff","--name-only",prior,source,"--","docs/story"],cwd=ROOT)
    working_diff = subprocess.check_output(["git","diff","--name-only",source,"--","godot","docs/story"],cwd=ROOT)
    source_paths = subprocess.check_output(["git","diff","--name-status",prior,source,"--","godot"],cwd=ROOT,text=True)
    assert not frozen_diff and not working_diff
    shared.write_json(OUT/"production-proof.json", {"source":source,"priorSource":prior,
        "gitTreeListingSHA256":digest(locked),"lockedPathCount":len(locked.splitlines()),
        "frozenStoryUnchanged":True,"productionWorktreeMatchesLockedSource":True,"productionChanges":source_paths.splitlines()})
    shared.write_json(OUT/"index.json", {"source":source,"parentPublicQA":"03f52ab7a2ce908d58d948633367652f310de04c",
        "runs":index,"screenshots":shots,"performance":"performance.json","realSaves":"real-save-fingerprints.json",
        "productionProof":"production-proof.json","report":"REVIEW.md","assetProvenance":"asset-provenance.json",
        "workspace":"workspace.json","postSaleMatrix":"post-sale-matrix.json",
        "scope":"Development self-test, not independent L3 QA."})


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("private_archive", type=Path)
    parser.add_argument("source")
    args = parser.parse_args()
    package(args.private_archive,args.source)
