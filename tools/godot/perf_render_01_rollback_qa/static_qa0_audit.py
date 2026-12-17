#!/usr/bin/env python3
"""QA-0 Offline Independent Audit for TE-PERF-RENDER-01-ROLLBACK (L2 QA).

Verifies:
1. Local full godot/ tree vs R02 (474/474 blobs) and public filtered godot/ tree vs R02 (467/467 blobs) separately.
2. Zero diff between locked production source (b58ff448) and dev handoff HEAD (fd3e50dc).
3. Zero untracked production files, zero residual perf_render_01 symbols, historical tools & evidence intact.
4. Independent GI node-identity reference built from cottage_a87_phase1.glb + exact asset_library.gd load-time
   material semantics + cottage_a87_phase1.json / world_loader.gd:1348-1354 front-door reparenting rules.
5. Dev errata: preserves original two false checks, gameExit=1, prelaunch refused dir, corrects dev's GI
   classifier flaws & wrong 4-mesh pruning attribution, and explains RESUME vs verification-summary.json MAD delta.
"""
from __future__ import annotations

import gzip
import hashlib
import json
import pathlib
import struct
import subprocess
import numpy as np
from PIL import Image

REPO = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
SNAPSHOT_REPO = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/.hs09-github-snapshot")
OUT_DIR = REPO / "handoff/evidence/perf-render-01-rollback-qa"

LOCKED_PROD_SHA = "b58ff448c307ac7fa614f312c768b80d82def9f4"
DEV_HANDOFF_HEAD = "fd3e50dc9dd57b11831b35b402b938d5da8b57f3"
R02_PROD_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
FAILED_CANDIDATE_SHA = "cba49922210124209b7a5b0041650c387b8e87c7"
PRIOR_LOCAL_QA_HEAD = "c8783b50b4f9e25a5fccd815c2530376c560c602"
PUBLIC_DEV_SNAP_SHA = "2f49614e27ed38beb903cc3289bda7ac6a4bbc77"
PUBLIC_PRIOR_QA_SHA = "b56e98ed5bc7052f19cadb045b648e7ea64cc8ea"
PUBLIC_R02_QA_SHA = "a2ade2b9332ee59d159a8e49c04b0dcd6a17a7eb"


def git_out(repo: pathlib.Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(repo), *args], text=True).strip()


def classify_cottage_glb() -> dict:
    glb_path = REPO / "godot/assets/glb/cottage_a87_phase1.glb"
    data = glb_path.read_bytes()
    chunk_len, _ = struct.unpack_from("<II", data, 12)
    gltf = json.loads(data[20 : 20 + chunk_len].decode("utf-8"))

    cottage_cfg = json.loads((REPO / "godot/assets/data/worlds/cottage_a87_phase1.json").read_text(encoding="utf-8"))
    hinged_hints: list[str] = []
    for dcfg in cottage_cfg.get("doors", []):
        if str(dcfg.get("kind", "hinged")) != "pocket_slide":
            hinged_hints.extend(dcfg.get("nodeHints", []))

    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    materials = gltf.get("materials", [])

    entries = []
    counts_raw = {"STATIC": 0, "DYNAMIC": 0, "DISABLED": 0}
    counts_glb_root = {"STATIC": 0, "DYNAMIC": 0, "DISABLED": 0}
    counts_hinge = {"STATIC": 0, "DYNAMIC": 0, "DISABLED": 0}
    by_reason_raw: dict[str, int] = {}
    reparented_nodes = []
    critical_occluders = []

    for idx, n in enumerate(nodes):
        if "mesh" not in n:
            continue
        name = n.get("name", "")
        nm = name.lower()
        m = meshes[n["mesh"]]
        mat_names = [
            materials[pr["material"]].get("name", "") if pr.get("material") is not None else ""
            for pr in m.get("primitives", [])
        ]

        # Exact asset_library.gd:_configure_cottage_subtree load-time material semantics & priority
        is_glass = False
        is_fixture_emit = False
        is_curtain = False
        is_door_or_prop = any(
            k in nm for k in ("door", "pocket", "chair", "cup", "book", "kettle", "aspidistra")
        )
        for mname_raw in mat_names:
            mname = mname_raw.lower()
            if "casement glass" in mname or "casement glass" in nm:
                is_glass = True
            elif (
                mname.startswith("a5 light")
                or mname.startswith("a85 light")
                or mname == "a5 bedside linen"
                or mname == "glass lamp"
            ):
                is_fixture_emit = True
            elif "curtain" in nm or "curtains_open" in mname:
                is_curtain = True

        if is_glass:
            expected_gi, reason = "DISABLED", "casement_glass"
        elif is_fixture_emit:
            expected_gi, reason = "DYNAMIC", "fixture_emit"
        elif is_curtain:
            expected_gi, reason = "DYNAMIC", "curtain"
        elif is_door_or_prop:
            expected_gi, reason = "DYNAMIC", "legacy_door_or_prop"
        else:
            expected_gi, reason = "STATIC", "structural_or_static_occluder"

        is_reparented = any(name.startswith(h) for h in hinged_hints)
        mount_parent = "cottage_front_door_Hinge" if is_reparented else "cottage_glb_root"

        is_critical = (
            ("sash" in nm and "a85" in nm)
            or "firebrick" in nm
            or "hearth" in nm
            or "fireplace dressing" in nm
            or "charcoal cavity" in nm
            or "pendant" in nm
            or "worktop" in nm
        )

        rec = {
            "gltfNodeIndex": idx,
            "name": name,
            "materials": mat_names,
            "expectedGiMode": expected_gi,
            "semanticReason": reason,
            "mountParent": mount_parent,
            "isCriticalOccluder": is_critical,
        }
        entries.append(rec)
        counts_raw[expected_gi] += 1
        by_reason_raw[reason] = by_reason_raw.get(reason, 0) + 1
        if is_reparented:
            counts_hinge[expected_gi] += 1
            reparented_nodes.append(rec)
        else:
            counts_glb_root[expected_gi] += 1
        if is_critical:
            critical_occluders.append(rec)

    return {
        "glbPath": "godot/assets/glb/cottage_a87_phase1.glb",
        "glbSha256": hashlib.sha256(glb_path.read_bytes()).hexdigest(),
        "totalRawGlbMeshes": len(entries),
        "rawGlbCounts": counts_raw,
        "rawGlbBySemanticReason": by_reason_raw,
        "mountedUnderCottageGlbRootCounts": {
            "total": sum(counts_glb_root.values()),
            **counts_glb_root,
        },
        "reparentedUnderFrontDoorHingeCounts": {
            "total": sum(counts_hinge.values()),
            **counts_hinge,
        },
        "reparentedFrontDoorMeshes": reparented_nodes,
        "criticalOccludersCount": len(critical_occluders),
        "criticalOccludersExpectedAllStatic": all(c["expectedGiMode"] == "STATIC" for c in critical_occluders),
        "criticalOccluders": critical_occluders,
        "expectedByNodeName": {e["name"]: e["expectedGiMode"] for e in entries},
        "expectedReasonByNodeName": {e["name"]: e["semanticReason"] for e in entries},
        "expectedParentByNodeName": {e["name"]: e["mountParent"] for e in entries},
    }


def img_diff(p_base: pathlib.Path, p_test: pathlib.Path) -> dict:
    a = np.asarray(Image.open(p_base).convert("RGB"), dtype=np.float32)
    b = np.asarray(Image.open(p_test).convert("RGB"), dtype=np.float32)
    d = np.abs(a - b)
    la = 0.2126 * a[:, :, 0] + 0.7152 * a[:, :, 1] + 0.0722 * a[:, :, 2]
    lb = 0.2126 * b[:, :, 0] + 0.7152 * b[:, :, 1] + 0.0722 * b[:, :, 2]
    return {
        "madRgb255": round(float(d.mean()), 3),
        "meanLumBase": round(float(la.mean()), 2),
        "meanLumTest": round(float(lb.mean()), 2),
    }


def run_qa0() -> dict:
    # 1. Source equivalence (local full tree vs public filtered tree strictly separated)
    local_r02_tree = git_out(REPO, "rev-parse", f"{R02_PROD_SHA}:godot")
    local_prod_tree = git_out(REPO, "rev-parse", f"{LOCKED_PROD_SHA}:godot")
    local_dev_tree = git_out(REPO, "rev-parse", f"{DEV_HANDOFF_HEAD}:godot")
    local_blob_count = len(git_out(REPO, "ls-tree", "-r", LOCKED_PROD_SHA, "--", "godot/").splitlines())

    pub_r02_tree = git_out(SNAPSHOT_REPO, "rev-parse", f"{PUBLIC_R02_QA_SHA}:godot")
    pub_dev_tree = git_out(SNAPSHOT_REPO, "rev-parse", f"{PUBLIC_DEV_SNAP_SHA}:godot")
    pub_blob_count = len(git_out(SNAPSHOT_REPO, "ls-tree", "-r", PUBLIC_DEV_SNAP_SHA, "--", "godot/").splitlines())

    diff_r02_prod = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--exit-code", R02_PROD_SHA, LOCKED_PROD_SHA, "--", "godot/"],
        capture_output=True,
        text=True,
    ).returncode
    diff_prod_dev = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--exit-code", LOCKED_PROD_SHA, DEV_HANDOFF_HEAD, "--", "godot/"],
        capture_output=True,
        text=True,
    ).returncode
    untracked_godot = git_out(REPO, "ls-files", "--others", "--exclude-standard", "--", "godot/")
    grep_res = subprocess.run(
        [
            "git",
            "-C",
            str(REPO),
            "grep",
            "-n",
            r"perf_render_01\|_perf_gi_demoted_meshes\|_perf_offshore_town_cull",
            LOCKED_PROD_SHA,
            "--",
            "godot/",
        ],
        capture_output=True,
        text=True,
    )
    residual_symbols = grep_res.stdout.strip().splitlines() if grep_res.returncode == 0 else []

    old_artifacts_diff = git_out(
        REPO,
        "diff",
        "--name-status",
        PRIOR_LOCAL_QA_HEAD,
        DEV_HANDOFF_HEAD,
        "--",
        "tools/godot/perf_render_01",
        "tools/godot/perf_render_01_qa",
        "handoff/evidence/perf-render-01",
        "handoff/evidence/perf-render-01-qa",
    )

    # 2. Dev raw evidence inspection & errata
    with gzip.open(REPO / "handoff/evidence/perf-render-01-rollback/raw/rb_dev_verify.json.gz", "rt", encoding="utf-8") as f:
        dev_raw = json.load(f)

    # 3. Image stats provenance check (RESUME vs verification-summary.json)
    qa_media = REPO / "handoff/evidence/perf-render-01-qa/media"
    rb_media = REPO / "handoff/evidence/perf-render-01-rollback/media"
    tmp_raw_dir = pathlib.Path("/tmp/perf-render-01-rb-dev.WtGZ5aZ9")
    img_provenance = {}
    for key, fname, qa_ref in [
        ("day", "rb_indoor_hearth_day.jpg", "qa_indoor_hearth_day_gi_off.jpg"),
        ("rain_night", "rb_indoor_hearth_rain_night.jpg", "qa_indoor_hearth_rain_night_gi_off.jpg"),
    ]:
        rec = {
            "publishedQuality84VsQaRef": img_diff(qa_media / qa_ref, rb_media / fname),
        }
        if (tmp_raw_dir / fname).exists():
            rec["rawCaptureInTmpVsQaRef"] = img_diff(qa_media / qa_ref, tmp_raw_dir / fname)
        img_provenance[key] = rec

    gi_ref = classify_cottage_glb()

    return {
        "stage": "TE-PERF-RENDER-01-ROLLBACK",
        "role": "independent_l2_qa_static_audit",
        "anchors": {
            "lockedProductionSourceSha": LOCKED_PROD_SHA,
            "localDevHandoffHead": DEV_HANDOFF_HEAD,
            "r02ProductionReferenceSha": R02_PROD_SHA,
            "revertedFailedCandidateSha": FAILED_CANDIDATE_SHA,
            "priorLocalQaHead": PRIOR_LOCAL_QA_HEAD,
            "publicDevSnapshotSha": PUBLIC_DEV_SNAP_SHA,
            "publicPriorQaSnapshotSha": PUBLIC_PRIOR_QA_SHA,
            "publicR02QaSnapshotSha": PUBLIC_R02_QA_SHA,
        },
        "sourceEquivalence": {
            "localFullGodotTree": {
                "r02TreeSha": local_r02_tree,
                "lockedProdTreeSha": local_prod_tree,
                "devHeadTreeSha": local_dev_tree,
                "trackedBlobCount": local_blob_count,
                "exactMatch": local_r02_tree == local_prod_tree == local_dev_tree,
            },
            "publicFilteredGodotTree": {
                "r02PublicTreeSha": pub_r02_tree,
                "devPublicTreeSha": pub_dev_tree,
                "trackedBlobCount": pub_blob_count,
                "exactMatch": pub_r02_tree == pub_dev_tree,
            },
            "diffR02VsLockedProdExitZero": diff_r02_prod == 0,
            "diffLockedProdVsDevHeadExitZero": diff_prod_dev == 0,
            "untrackedGodotFiles": [] if not untracked_godot else untracked_godot.splitlines(),
            "residualCandidateSymbolsInGodot": residual_symbols,
            "historicalToolsAndEvidenceIntact": old_artifacts_diff == "",
            "verdict": "PASS_SCOPED"
            if (
                local_r02_tree == local_prod_tree == local_dev_tree
                and pub_r02_tree == pub_dev_tree
                and diff_r02_prod == 0
                and diff_prod_dev == 0
                and not untracked_godot
                and not residual_symbols
                and old_artifacts_diff == ""
            )
            else "BLOCKED",
        },
        "devRawEvidencePreservedAndErrata": {
            "devRawChecksPreserved": dev_raw["run"]["checks"],
            "devRawGameExit": dev_raw["supervisor"]["gameExit"],
            "devRawLoggerExit": dev_raw["supervisor"]["loggerExit"],
            "devPrelaunchRefusedPreserved": dev_raw.get("prelaunchRefusedRecord"),
            "devRawGiBuckets": dev_raw["run"]["rbC"]["giAudit"]["cottageGlbAudit"]["buckets"],
            "errata": [
                {
                    "id": "ERRATA-DEV-GI-CLASSIFIER",
                    "summary": "Dev verify_rollback.gd misclassified GI buckets using substring 'glass' in node name (falsely putting 'glass lamp' fixture into GLASS_DISABLED) and runtime daytime emission_energy_multiplier > 0.25 (when lights are off, energy=0.0), instead of production asset_library.gd:_configure_cottage_subtree load-time material semantics & priority.",
                },
                {
                    "id": "ERRATA-DEV-4MESH-ATTRIBUTION",
                    "summary": "Dev verification-summary.json & RESUME falsely claimed world_loader.gd:370-374 (_apply_town_scenery_cut) pruned 4 Pelican Light scenery meshes. In g23_town_enabled=true (fullstack), world_loader.gd:228-233 calls node.hide() on retiredPanoramaGroups and never invokes _apply_town_scenery_cut. The exact 4 meshes absent from cottage_glb_root (437->433, 328->324 STATIC) are front-door visual meshes reparented by _setup_cottage_doors (world_loader.gd:1348-1354, cottage_a87_phase1.json:400-404) onto sibling node cottage_front_door_Hinge under cottage_a87_phase1.",
                },
                {
                    "id": "ERRATA-DEV-F5F9-NO-STATE-MUTATION",
                    "summary": "Dev verify_rollback.gd tested F5 then immediately F9 without mutating player state in between, so f9Sha256Stable=true only proved the file was not overwritten, not that F9 restored player state; additionally it hardcoded giStatic==328 on cottage_glb_root (missing the 4 reparented front-door meshes), causing rbDIsolatedSavePass=false and gameExit=1.",
                },
                {
                    "id": "ERRATA-DEV-IMAGE-STATS-PROVENANCE",
                    "summary": "verification-summary.json (day MAD 2.793, rain_night meanLum 26.29 / MAD 1.452) was computed on re-encoded quality=84 JPEGs in handoff/evidence/perf-render-01-rollback/media/, whereas RESUME.md (day MAD 2.538, rain_night meanLum 26.27 / MAD 1.475) cited numbers computed on the raw quality=92 captures in /tmp/perf-render-01-rb-dev.WtGZ5aZ9/. Both are benign re-encoding differences, not lighting regressions.",
                },
            ],
            "imageStatsProvenanceCheck": img_provenance,
        },
        "independentGiReference": gi_ref,
    }


def main() -> None:
    res = run_qa0()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / "qa0-static-and-gi-reference.json"
    out_path.write_text(json.dumps(res, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("Wrote:", out_path)
    print("sourceEquivalence.verdict:", res["sourceEquivalence"]["verdict"])
    gi = res["independentGiReference"]
    print("Raw GLB:", gi["totalRawGlbMeshes"], gi["rawGlbCounts"], gi["rawGlbBySemanticReason"])
    print("Mounted cottage_glb_root:", gi["mountedUnderCottageGlbRootCounts"])
    print("Reparented front_door_Hinge:", gi["reparentedUnderFrontDoorHingeCounts"])
    print("Critical occluders:", gi["criticalOccludersCount"], "allStatic:", gi["criticalOccludersExpectedAllStatic"])


if __name__ == "__main__":
    main()
