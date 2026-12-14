"""Package R01 independent traces without distributing any save payloads."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

from package_development import ROOT, shared

OUT = ROOT / "handoff/evidence/g34c/r01/independent"
SOURCE = "4bb8b58264cc9100f7009f48ba095d116e8b3198"
DEVELOPMENT = "68ce408f6f5e8189c0282b93fc4b328a8a9a0d00"
PUBLIC = "c112fadd124feefc71d17e0238bb3f97df9487d4"
ORIGINAL = "1e0019e7683d526d362ba7b2369095e458efe9b1"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def scrub(value, run_path):
    if isinstance(value, dict):
        return {key: scrub(item, run_path) for key, item in value.items()}
    if isinstance(value, list):
        return [scrub(item, run_path) for item in value]
    if isinstance(value, str):
        source = shared.scrub(value, run_path)
        return re.sub(r"/(?:private/)?tmp/te-g34c-[\w.-]+", "/tmp/<isolated-qa-fixture>", source)
    return value


def publish(leaf, data, original, run):
    value = scrub(data, run)
    if not isinstance(value, str):
        value = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    destination = OUT / leaf
    destination.write_bytes(gzip.compress(value.encode(), mtime=0))
    return {"file": leaf, "sha256": shared.sha(destination), "originalSha256": shared.sha(original),
            "bytes": destination.stat().st_size}


def attestation(game, supervisor, host):
    proof = supervisor.get("gameBirth") and supervisor.get("loggerPid")
    pid_match = supervisor.get("gamePid") == host.get("pid") == game.get("manifest", {}).get("pid")
    samples = host.get("samples", [])
    gaps = [b["tSec"] - a["tSec"] for a, b in zip(samples, samples[1:])]
    accurate = all(row.get("thermalStateRaw") is not None and row.get("godotCpuPct") is not None for row in samples)
    return bool(proof and pid_match and samples and accurate and all(0 < x <= 15 for x in gaps))


def package(archive, images):
    OUT.mkdir(parents=True, exist_ok=True)
    records = {}
    photos = {}
    for pointer in sorted(archive.glob("*.path")):
        run = Path(pointer.read_text().strip())
        label = pointer.stem
        log = archive / f"{label}.console.log"
        original = archive / "originals" / label
        if not original.exists():
            shutil.copytree(run, original)
        files = {}
        data = {}
        for kind in ("run", "host", "supervisor", "interruption"):
            source = original / (kind + ".json")
            if source.is_file():
                data[kind] = json.loads(source.read_bytes())
                files[kind] = publish(f"{label}-{kind}.json.gz", data[kind], source, run)
        game, supervisor, host = (data.get(key, {}) for key in ("run", "supervisor", "host"))
        status = int((archive / f"{label}.exit").read_text())
        if status:
            content = log.read_text(errors="replace")
            if supervisor.get("gameExit") == -9 and data.get("interruption"):
                content = "\n".join(row for row in content.splitlines() if row.startswith(("Godot Engine", "Metal ", "TE_G08_READY", "SCRIPT ERROR")))
            files["console"] = publish(f"{label}-console.txt.gz", content, log, run)
        if (original / "abort").is_file():
            abort = original / "abort"
            files["abort"] = publish(f"{label}-abort.txt.gz", abort.read_text(), abort, run)
        records[label] = {"files": files, "launcherExit": status, "gameExit": supervisor.get("gameExit"),
                          "stop": supervisor.get("stop"), "samePidBirthAndFreshHost": attestation(game,supervisor,host),
                          "manifestErrors": game.get("manifestErrors"), "checks": game.get("checks", {}),
                          "intentionalInterruption": data.get("interruption",{}).get("boundary"),
                          "productionSource": game.get("manifest",{}).get("productionSourceSha"),
                          "fullConsoleSha256": shared.sha(log)}

    for entry in images:
        label, original_stem, output_stem = entry.split(":")
        assert records[label]["samePidBirthAndFreshHost"]
        original = archive/"originals"/label/(original_stem+".jpg")
        out = OUT/(output_stem+".jpg")
        shutil.copyfile(original,out)
        photos[out.name] = {"run":label,"camera":"player.camera","sha256":shared.sha(out)}

    before = json.loads((archive/"real-before.json").read_bytes())
    after = json.loads((archive/"real-after.json").read_bytes())
    shared.write_json(OUT/"real-save-fingerprints.json",{"before":before,"after":after,"identical":before==after,
        "mainAndBackupCount":len(before["primaryAndBackup"]),"auxiliaryCount":len(before["auxiliary"])})
    assert len(before["primaryAndBackup"])==12 and len(before["auxiliary"])==7
    assert git("diff","--name-only",SOURCE,"--","godot","docs/story") == b""
    assert git("ls-files","--others","--exclude-standard","--","godot","docs/story") == b""
    assert git("diff","--name-only",ORIGINAL,SOURCE,"--","godot","docs/story").decode().splitlines()==["godot/scripts/main.gd"]
    assert git("diff","--name-only",DEVELOPMENT,"--","handoff/evidence/g34c/independent") == b""
    tree = git("ls-tree","-r",SOURCE,"--","godot","docs/story")
    shared.write_json(OUT/"production-proof.json",{"source":SOURCE,"developmentHead":DEVELOPMENT,
        "publicDevelopment":PUBLIC,"originalSource":ORIGINAL,"productionTreeListingSHA256":hashlib.sha256(tree).hexdigest(),
        "productionTreeEntries":len(tree.splitlines()),"qaProductionAssetAndStoryDiff":[],
        "r01ProductionDelta":["godot/scripts/main.gd"],"historicalIndependentEvidenceDiff":[]})
    shared.write_json(OUT/"index.json",{"role":"R01 independent L3","source":SOURCE,"development":DEVELOPMENT,
        "publicParent":PUBLIC, "runs":records,"screenshots":photos,"scope":"Three targeted QA packages. No save payloads in the publication.",
        "review":"REVIEW.md","gates":"gates.json","realSaveProtection":"real-save-fingerprints.json",
        "sourceProof":"production-proof.json","inheritance":"inheritance-proof.json","workspace":"workspace.json",
        "manualRecoveryArchiveProof":"operator-archive-proof.json",
        "interruptionProof":"interruption-proof.json","saveFieldDiff":"save-field-diff.json"})


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("archive", type=Path)
    cli.add_argument("--image", action="append", default=[])
    args = cli.parse_args()
    package(args.archive, args.image)
