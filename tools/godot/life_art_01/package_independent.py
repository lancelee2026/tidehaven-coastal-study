"""Export scoped evidence while retaining original traces and save bytes privately."""
import argparse
import gzip
import hashlib
import json
import math
import re
import shutil
from pathlib import Path


def sha(data):
    return hashlib.sha256(data).hexdigest()


def clean(value):
    if isinstance(value, str):
        value = re.sub(r'(?:/private)?/tmp/te-life-iqa-[a-z0-9-]+\.[A-Za-z0-9]+', '<isolated-run>', value)
        value = re.sub(r'/Users/[^/\n]+/Desktop/[^\n"\t]*?/HS09-TE-G20', '<production-tree>', value)
        value = re.sub(r'(?:/private)?/tmp/(?:[\w.#@+-]+/)*[\w.#@+-]+', '<temporary-path>', value)
        return re.sub(r'/Users/[^\s"\]\x27]+', '<private-path>', value)
    if isinstance(value, list):
        return [clean(item) for item in value]
    if isinstance(value, dict):
        return {key: clean(item) for key, item in value.items()}
    return value


def dump(item):
    return (json.dumps(item, ensure_ascii=False, indent=2, allow_nan=False) + "\n").encode()


def meta(path):
    data = path.read_bytes()
    return {"file": path.name, "sha256": sha(data), "bytes": len(data)}


def measure(window, motion, host):
    frames = sorted(window["rawFrameMs"])
    nth = lambda p: frames[math.floor((len(frames)-1)*p)]
    nearest = lambda p: frames[math.ceil(len(frames)*p)-1]
    seconds = sum(frames)/1000
    during = [s for s in host.get("samples",[])
              if window["startUnix"] <= s["unixSec"] <= window["endUnix"]]
    ranges = {}
    for key in ("godotRssMiB","deviceGpuBusy","systemLoadApiW"):
        values = [s[key] for s in during if isinstance(s.get(key),(int,float))]
        ranges[key] = [min(values),max(values)] if values else None
    return {"label":window["label"],"count":len(frames),"secondsFromFrames":seconds,
            "fps":len(frames)/seconds,"floorP95":nth(.95),"floorP99":nth(.99),
            "nearestRankP95":nearest(.95),"nearestRankP99":nearest(.99),
            "maxMs":frames[-1],"longFrames":{str(t):sum(x>t for x in frames) for t in (33.333,50,100)},
            "thermal":sorted({s["thermalState"] for s in during}),
            "power":sorted({s["powerMode"] for s in during}),"hostSamples":len(during),
            "hostSampleRangeUnix":[during[0]["unixSec"],during[-1]["unixSec"]] if during else None,
            "wholeHostAndRssRanges":ranges,"distanceM":motion.get("distanceM"),
            "depth": [min(depths),max(depths)] if (depths := [s["depth"] for s in motion.get("samples",[])]) else None,
            "nativeRouteSamplesValid":motion.get("allSamplesValid"),"gpuTimerStatus":window.get("gpuTimerStatus"),
            "numericFloorPass":seconds>=30 and len(frames)/seconds>=45 and nth(.95)<=23.012}


def package(archive, output):
    from PIL import Image
    output.mkdir(parents=True, exist_ok=True)
    index = {"source":"c62fffdeea0519a3cfb441d9c8f7b5912c022b60","runs":{},"images":{}}
    performance = {}
    for marker in sorted(archive.glob("*.path")):
        label = marker.stem
        directory = Path(marker.read_text().strip())
        exit_path = archive/(label+".exit")
        if not exit_path.exists():
            raise RuntimeError(f"Run {label} is still active")
        wrapper_note = archive/(label+"-wrapper.txt")
        run = {"exit":int(exit_path.read_text()),"files":{},
               "exitProvenance":wrapper_note.read_text().strip() if wrapper_note.exists() else "run wrapper"}
        copied = archive/"originals"/label
        copied.mkdir(parents=True,exist_ok=True)
        host = {}
        report = {}
        for subject in ("run.json","host.json","supervisor.json","console.txt"):
            src = archive/(label+".console.log") if subject=="console.txt" else directory/subject
            if not src.exists():
                continue
            raw = src.read_bytes()
            destination = copied/subject
            if not destination.exists():
                shutil.copyfile(src,destination)
            if subject.endswith(".json"):
                payload = json.loads(raw)
                if subject=="run.json":
                    report=payload
                if subject=="host.json":
                    host=payload
                public_bytes = dump(clean(payload))
            else:
                public_bytes = clean(raw.decode(errors="replace")).encode()
            compressed = output/(label+"-"+subject+".gz")
            compressed.write_bytes(gzip.compress(public_bytes,mtime=0))
            run["files"][subject] = {**meta(compressed),"originalSha256":sha(raw)}
        for name in ("slot.json","slot.json.bak"):
            if (directory/name).exists() and not (copied/name).exists():
                shutil.copyfile(directory/name,copied/name)
        supervisor = json.loads((directory/"supervisor.json").read_bytes()) if (directory/"supervisor.json").exists() else {}
        manifest = report.get("manifest",{})
        abort = (directory/"abort").read_text().strip() if (directory/"abort").exists() else None
        run.update({"stop":report.get("stop"),"checks":report.get("checks",{}),"abortMarker":abort,
                    "bindings":manifest.get("lifeBindings"),"isolated":manifest.get("sessionIsIsolated"),
                    "pidAgreement":bool(host and manifest and supervisor and
                                        host.get("pid")==manifest.get("pid")==supervisor.get("gamePid")),
                    "birth":supervisor.get("gameBirth"),
                    "manifestErrors":report.get("manifestErrors",[])})
        index["runs"][label] = run
        if report.get("windows"):
            performance[label] = [measure(window,report.get("motion",{}),host)
                                  for window in report["windows"] if window.get("rawFrameMs")]
        if label in {"survey-on","bindings-final-off","bindings-matched-on","wreck-on","wreck-matched-off",
                     "catch-final","catch-observation","reef-on","reef-off"}:
            for pattern in ("herring-near","herring-mid","wreck-star","conch","cucumber","wreck-native-headlamp",
                            "reef-native-butterfly","reef-native-journal","reef-up","reef-level","reef-down","reef-surface",
                            "sand-star","abalone"):
                source = directory/(pattern+".jpg")
                if not source.exists():
                    continue
                target = output/(label+"-"+pattern+".jpg")
                with Image.open(source) as image:
                    image.verify()
                shutil.copyfile(source,target)
                index["images"][target.name] = meta(target)
    (output/"performance.json").write_bytes(dump(performance))
    (output/"index.json").write_bytes(dump(index))


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("output", type=Path)
    arguments = parser.parse_args()
    package(arguments.archive,arguments.output)
