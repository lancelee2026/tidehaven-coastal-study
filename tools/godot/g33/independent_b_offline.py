"""Read-only G33-B fingerprints and independent save comparison."""
import argparse
import gzip
import hashlib
import json
import pathlib
import struct
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[3]
SOURCE = "04234fb5953398f9cb9930455310acd90738c4e4"
A_BASE = "c6bb1c9908336355a0c2c63fb66bb70ae1a227e2"
SCRIPTS = ("CHAPTER01-NARRATIVE-SCRIPT.md", "Tidehaven-G33B-NARRATIVE-SCRIPT-v0.3.md")


def read(path):
    return json.loads(path.read_bytes())


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def git(*args):
    return subprocess.check_output(["git", "-C", ROOT, *args])


def fingerprint():
    root = pathlib.Path.home() / "Library/Application Support/Godot/app_userdata/Tidehaven TE-G10"
    names = ["tidehaven_save_v2.json"]
    names += [f"tidehaven_{stage}_candidate_save.json" for stage in ("g31", "g32", "g33", "g33b")]
    rows = {}
    for name in names:
        for suffix in ("", ".bak"):
            path = root / (name + suffix)
            raw = path.read_bytes() if path.is_file() else None
            rows[path.name] = {"exists": raw is not None, "bytes": len(raw) if raw is not None else None,
                               "sha256": digest(raw) if raw is not None else None}
    return rows


def deltas(a, b, path=""):
    if isinstance(a, dict) and isinstance(b, dict):
        for key in sorted(a.keys() | b.keys()):
            field = f"{path}/{key}"
            if key not in a or key not in b:
                yield {"field": field, "change": "added" if key in b else "removed"}
            else:
                yield from deltas(a[key], b[key], field)
    elif a != b:
        distance = b - a if type(a) in (float, int) and type(b) in (float, int) else None
        yield {"field": path, "change": "modified", "numericDelta": distance}


def compare(a, b):
    old = read(a)
    new = read(b)
    old_life = old["residentLife"]
    new_life = new["residentLife"]
    additions = sorted(set(new_life["poses"]) - set(old_life["poses"]))
    fields = list(deltas(old, new))
    return {"aSha256": digest(a.read_bytes()), "bSha256": digest(b.read_bytes()),
            "aBytes": a.stat().st_size, "bBytes": b.stat().st_size,
            "aMarker": old["townStory"], "bMarker": new["townStory"],
            "aQuests": len(old_life["quests"]), "aItemStackKinds": len(old["inventory"]["stacks"]),
            "aRelationships": len(old_life["relationships"]), "aStoryFacts": len(old_life["story"]["facts"]),
            "newActors": additions, "newScheduleKeys": sorted(set(new_life["schedules"]) - set(old_life["schedules"])),
            "newActorsNotMet": all(key not in new_life["relationships"] for key in additions),
            "delta": fields}


def static():
    docs = ROOT / "docs/story"
    evidence = ROOT / "handoff/evidence/g33b"
    data = ROOT / "godot/assets/data"
    newer = read(data / "g33b_town_story.json")
    nodes = {node["id"]: node for node in newer["nodes"]}
    newer_fields = read(evidence / "text-fields.json")["fields"]
    frozen = (docs / SCRIPTS[1]).read_text().splitlines()
    matched = {}
    for row in newer_fields:
        keys = row["field"].split(".")
        value = newer["contexts"][keys[0]][keys[-1]] if keys[1] == "contexts" else nodes[keys[0]]
        if keys[1] != "contexts":
            for key in keys[1:]:
                value = value[int(key)] if isinstance(value, list) else value[key]
        matched[row["field"]] = value == row["value"] and value in frozen[row["line"] - 1]
    assert len(matched) == 108 and all(matched.values())
    for index, (actor, relationships) in enumerate(newer["relationshipStories"].items()):
        scope = [n for n in nodes.values() if n["speaker"] == actor]
        assert len(scope) == 8
        greeting, opening, first, second, ending, echo, extension, neighbor = scope
        tags = relationships["first"]
        assert [c["when"] for c in greeting["choices"][:4]] == ["story_new", "story_pending", "story_pending", "story_done"]
        for i, branch in enumerate((first, second)):
            assert opening["choices"][i]["setTag"] == greeting["choices"][i + 1]["tag"] == tags[i]
            assert opening["choices"][i]["next"] == greeting["choices"][i + 1]["next"] == branch["id"]
            assert branch["choices"][0]["next"] == ending["id"]
        assert ending["choices"][0]["setTag"] == relationships["done"]
        assert greeting["choices"][3]["next"] == echo["id"]
        assert next(c for c in echo["choices"] if c.get("when") == "knows_resident") == {
            **echo["choices"][1], "resident": ("bay_fisher", "grocery_keeper", "cafe_keeper")[index],
            "next": neighbor["id"]}
        for node in scope:
            assert any(c.get("effect") == "close" and not c.get("when") and not c.get("setTag") for c in node["choices"])
    old_paths = ("godot/assets/data/resident_dialogue.json", "godot/assets/data/g33_town_story.json",
                 "godot/scripts/coastal_story.gd", "godot/assets/data/coastal_story.json", f"docs/story/{SCRIPTS[0]}")
    old_equal = {p: git("diff", "--name-only", A_BASE, SOURCE, "--", p) == b"" for p in old_paths}
    residents = ROOT / "godot/assets/residents"
    models = {}
    for actor, manifest in read(residents / "sources.json").items():
        raw = (residents / f"{actor}.glb").read_bytes()
        size, kind = struct.unpack_from("<II", raw, 12)
        assert raw[:4] == b"glTF" and kind == 0x4E4F534A
        doc = json.loads(raw[20:20 + size])
        clips = {clip["name"]: len(clip["channels"]) for clip in doc.get("animations", [])}
        models[actor] = {"sha256": digest(raw), "bytes": len(raw), "avatar": manifest.get("avatar"),
                         "sourcePin": manifest["source"], "clips": clips,
                         "matches": digest(raw) == manifest["runtimeSHA256"]}
    assert all(row["matches"] for row in models.values())
    assert len({row["sha256"] for row in models.values()}) == 6
    archive = ROOT.parent / "_ARCHIVE/TE-G33B-development-private"
    raw_history = {}
    for gz in sorted((evidence / "runs").glob("*.gz")):
        raw = gzip.decompress(gz.read_bytes())
        obj = json.loads(raw) if gz.name.endswith(".json.gz") else None
        case = gz.name.split("-")[0]
        raw_history[gz.name] = {"bytes": len(raw), "sha256": digest(raw),
                                "source": obj.get("manifest", {}).get("productionSourceSha") if isinstance(obj, dict) else None,
                                "checks": obj.get("checks") if gz.name.endswith("-run.json.gz") else None,
                                "localCasePresent": (archive / case).exists()}
    return {"freeze": {name: digest((docs / name).read_bytes()) for name in SCRIPTS},
            "newExactFields": len(matched), "newFieldMatch": matched, "nodes": len(nodes),
            "tagCount": sum(len(row["first"]) + 1 for row in newer["relationshipStories"].values()),
            "contextCount": sum(len(row) for row in newer["contexts"].values()), "legacyDiffEmptyByFile": old_equal,
            "models": models, "developmentArchives": raw_history}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("mode", choices=("static", "fingerprint", "compare"))
    cli.add_argument("paths", nargs="*", type=pathlib.Path)
    args = cli.parse_args()
    result = compare(*args.paths) if args.mode == "compare" else (static() if args.mode == "static" else fingerprint())
    print(json.dumps(result, indent=2, ensure_ascii=False))
