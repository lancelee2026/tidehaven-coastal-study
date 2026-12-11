"""Audit the 22 development runs and independently recompute locked short windows."""
import collections
import gzip
import hashlib
import json
import math
from pathlib import Path
import subprocess

SOURCE = "170cacda7a5bbfb17d22ddb5b5e2e962fb57b631"
CHECKOUT = "0308750fe46b4ec54df3df8319a1ca006a9e76fb"
PUBLIC = "4c6116df43072c1b1136f20bca7b01c744892755"
ROOT = Path("handoff/evidence/g31")
PRIVATE = Path("handoff/g30_trial_evidence/g31")
scratch = Path("/tmp/tidehaven-g31")
aliases = ("route contract route2 furnish furnish2 furnish3 perf restore rollback contract2 "
           "oldcore oldg29 perf2 restore2 oldcore2 cat restore3 yard cat-clear perf3 yard2 perf4").split()


def git(*args):
    return subprocess.check_output(["git", *args])


def sha(blob):
    return hashlib.sha256(blob).hexdigest()


index = json.loads((ROOT / "index.json").read_text())
assert len(index) == len(aliases) == 22
snapshot = ["-C", "../.hs09-github-snapshot"]
assert (ROOT / "index.json").read_bytes() == git(*snapshot, "show", f"{PUBLIC}:{ROOT}/index.json")
assert len(git(*snapshot, "diff", "--name-only", "4e9b8c7", PUBLIC, "--", "godot/").splitlines()) == 12
assert len(git(*snapshot, "diff", "--name-only", "4e9b8c7", PUBLIC).splitlines()) == 86
assert not git("diff", "--name-only", SOURCE, CHECKOUT, "--", "godot/")
for path in git("diff", "--name-only", "abdbdbb", SOURCE, "--", "godot/").decode().splitlines():
    assert git("show", f"{SOURCE}:{path}") == git(*snapshot, "show", f"{PUBLIC}:{path}")

records = {}
for alias, entry in zip(aliases, index):
    label = entry["test"]
    folder = Path((scratch / f"{alias}.dir").read_text().strip())
    row = {"hashes": {}}
    decoded = {}
    for report in entry["reports"]:
        path = ROOT / report["file"]
        kind = path.name.split(".")[1]
        data = path.read_bytes()
        assert sha(data) == report["sha256"]
        assert data == git(*snapshot, "show", f"{PUBLIC}:{path}")
        raw = gzip.decompress(data)
        assert raw == (folder / f"{kind}.json").read_bytes()
        row["hashes"][kind] = {"publicGzipSha256": sha(data), "privateJsonSha256": sha(raw)}
        decoded[kind] = json.loads(raw)
    local_log = gzip.decompress((PRIVATE / f"{label}.log.gz").read_bytes())
    assert local_log == Path(str(folder) + ".log").read_bytes()
    row["privateLogSha256"] = sha(local_log)
    host, supervisor, run = decoded["host"], decoded["supervisor"], decoded.get("run")
    row.update(pid=host["pid"], supervisor=supervisor, thermalStop=host["thermalAbortTriggered"])
    assert row["pid"] == supervisor["gamePid"]
    if not run or not run.get("manifest"):
        row["inheritance"] = "STARTUP_FAILURE_NO_VERIFIABLE_RUNTIME_HEAD"
        records[label] = row
        continue
    manifest = run["manifest"]
    head = manifest["sourceSha"]
    subprocess.run(["git", "merge-base", "--is-ancestor", head, CHECKOUT], check=True)
    diff = git("diff", "--numstat", head, SOURCE, "--", "godot/").decode().splitlines()
    row.update(runtimeHead=head, productionDiff=diff, actualManifestErrors=run["manifestErrors"],
               sourceClaimAtRun=manifest.get("productionSourceSha"), checks=run.get("checks"),
               exit=run["exitCode"], inputSha256=run.get("inputSlotSha256"),
               inheritance=("CHECK_RELEVANT_DIFF_BEFORE_INHERITING" if diff else "ELIGIBLE_AT_RECORDED_SCOPE"))
    assert manifest["pid"] == row["pid"]
    slot = manifest["argv"][manifest["argv"].index("--g10-qa-slot")+1]
    assert slot == str(folder / "slot.json") and manifest["sessionIsIsolated"]
    if label.startswith(("20-", "22-")):
        row["windows"] = []
        for w in run["windows"]:
            frames = sorted(w["rawFrameMs"])
            start, end = w["startUnix"], w["endUnix"]
            samples = [s for s in host["samples"]
                       if start <= s["unixSec"] <= end and s["phase"] == w["label"]]
            elapsed = math.fsum(frames) / 1000
            percentiles = {f"p{p}": round(frames[math.floor((len(frames)-1)*p/100)],3) for p in (95,99)}
            assert all(value == w["frameMs"][key] for key,value in percentiles.items())
            edges = [w["before"],w["after"]]
            metrics = {
                "label":w["label"],"startUnix":start,"endUnix":end,"n":len(frames),"frameSeconds":elapsed,
                "fpsFromFrameSum":len(frames)/elapsed,"fpsFromTimer":len(frames)/w["secs"],
                "p95":percentiles["p95"],"p99":percentiles["p99"],"max":frames[-1],
                "longFramesGt":{"50":sum(x>50 for x in frames),"100":sum(x>100 for x in frames)},
                "thermal":dict(collections.Counter(s["thermalState"] for s in samples)),
                "supply":dict(collections.Counter(s["powerMode"] for s in samples)),
                "sampleUnixSec":[s["unixSec"] for s in samples],
                "pmsetWarnings":[s.get("pmsetThermWarn") for s in samples],
                "edges":[{k:e.get(k) for k in ("focused","eye","direction","seat","weather","hearth",
                                                "placedItems","newItems","enabledLights","cap")} for e in edges],
                "gpuTimer":w["gpuTimerStatus"],"gate":len(frames)/elapsed>=45 and percentiles["p95"]<=23.012,
            }
            row["windows"].append(metrics)
    records[label] = row

save = sha((PRIVATE / "furnished.f5.json").read_bytes())
assert save == "31fd33fc29869073833260edb3971dcb29d920b9fff3729e3463caa961601db5"
catalog_path = "godot/assets/data/items_catalog.json"
catalog = json.loads(git("show", f"{SOURCE}:{catalog_path}"))
prior = json.loads(git("show", f"abdbdbb:{catalog_path}"))
old_offers = prior["groceryOffers"]
assert catalog["groceryOffers"][:5] == old_offers
for offer in old_offers:
    item = offer["reward_item_id"]
    assert catalog["items"][item] == prior["items"][item]
offers = catalog["groceryOffers"][5:]
assert len(offers) == 7 and len({x["offer_id"] for x in catalog["groceryOffers"]}) == 12
contract = json.loads(git("show", f"{SOURCE}:godot/assets/data/items_contract.json"))["items"]
new_items = {}
for offer in offers:
    item = catalog["items"][offer["reward_item_id"]]
    assert item["feature"] == "g31" and offer["reward_qty"] == 1
    assert offer["cost_shell_value"] == item["shellValue"]
    spec = contract.get(item["assetId"], {})
    assert not item["placeable"] or len(spec["halfExtentsM"]) == 3
    new_items[item["item_id"]] = {
        "offer": offer, "license": item["license"], "asset": item["assetId"],
        "use": item["use"], "placeable": item["placeable"], "surfaces": spec.get("allowedSurfaces"),
    }
print(json.dumps({"production":SOURCE,"checkout":CHECKOUT,"developmentPublic":PUBLIC,
                  "furnishedPrivateSha256":save,"existingFiveOfferAndItemDefsIdentical":True,
                  "newCatalog":new_items,"runs":records},indent=2))
