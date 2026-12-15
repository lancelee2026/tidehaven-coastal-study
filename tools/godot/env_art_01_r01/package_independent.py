"""Package scoped QA evidence and independently recompute paired metrics."""
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import statistics

ROOT = Path(__file__).resolve().parents[3]
OUTPUT = ROOT / "handoff/evidence/env-art-01/r01/qa"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def write_json(name, value):
    (OUTPUT/name).write_text(json.dumps(value,ensure_ascii=False,indent=2)+"\n")


def scrub(data, path):
    return re.sub(r"/(?:private/)?tmp/te-env-[\w.-]+", "/tmp/<isolated-run>",
                  data.replace(str(path),"/tmp/<isolated-run>").replace(str(ROOT),"<production-tree>")
                  .replace(str(Path.home()),"<home>"))


def archive_file(label, name, raw, run):
    data=raw.read_bytes()
    if name.endswith(".json"):
        text=json.dumps(json.loads(data),ensure_ascii=False,separators=(",",":"))
    else:
        text=data.decode(errors="replace")
    artifact=f"{label}-{name}.gz"
    zipped=gzip.compress(scrub(text,run).encode(),mtime=0)
    (OUTPUT/artifact).write_bytes(zipped)
    return {"file":artifact,"sha256":digest(zipped),"originalSha256":digest(data)}


def stats(report, host):
    win=report["windows"][0]
    frames=sorted(win["rawFrameMs"])
    n=len(frames)
    total=math.fsum(frames)/1000
    samples=[s for s in host["samples"] if win["startUnix"]<=s["unixSec"]<=win["endUnix"]]
    rss=[s["godotRssMiB"] for s in samples if s.get("godotRssMiB") is not None]
    results={"frames":n,"durationS":total,"fps":n/total,
             "p95Ms":frames[math.floor((n-1)*.95)],"p99Ms":frames[math.floor((n-1)*.99)],
             "nearestP95Ms":frames[math.ceil(n*.95)-1],"nearestP99Ms":frames[math.ceil(n*.99)-1],
             "maxMs":frames[-1],"overMs":{str(t):sum(v>t for v in frames) for t in (33.333,50,100)},
             "movementM":report["formalMotion"]["meters"],"waypoints":report["formalMotion"]["waypointsInWindow"],
             "visible":{k:win.get(k) for k in ("before","after","finalCounters","gpuRenderMs","gpuTimerStatus","cpuRenderMs")},
             "source":report["manifest"]["productionSourceSha"],"hostSamples":samples,
             "rssWindowMiB":rss,"rssWindowMedianMiB":statistics.median(rss) if rss else None,
             "savedStartSha":report["matchedStart"]["slotSha"]}
    results["withinThreshold"]=results["fps"]>=45 and results["p95Ms"]<=23.012
    results["validMovement"]=total>=30 and results["movementM"]>=29 and results["waypoints"]>=5 and report["checks"]["formalNativeMovement"]
    return results


def budgets(data):
    peaks={}
    poses={}
    for mode in ("geometry-on","geometry-off","geometry-a0"):
        if mode not in data:
            return {}
        peaks[mode]={}
        poses[mode]={}
        for name, view in data[mode]["views"].items():
            counts=view["counters"]
            poses[mode][name]={k:v for k,v in view.items() if k!="counters"}
            peaks[mode][name]={key:max(c[key] for c in counts) for key in counts[0]}
    match=all(poses["geometry-on"][k]==poses["geometry-off"][k]==poses["geometry-a0"][k] for k in poses["geometry-on"])
    delta={}
    for mode in ("geometry-off","geometry-a0"):
        delta[mode]={k:{metric:n-peaks[mode][k][metric] for metric,n in count.items()}
                     for k,count in peaks["geometry-on"].items()}
    return {"matchedCameraWeatherAndExposure":match,"poses":poses,"peaks":peaks,"deltasFromControl":delta,
            "maxIncreaseByControl":{mode:{key:max(row[key] for row in by_view.values()) for key in next(iter(by_view.values()))}
               for mode,by_view in delta.items()}}


def package(private, photos):
    OUTPUT.mkdir(exist_ok=True,parents=True)
    records, reports, performance, images = {},{},{},{}
    for link in sorted(private.glob("*.path")):
        label=link.stem
        run=Path(link.read_text().strip())
        original=private/"originals"/label
        if not original.exists():
            shutil.copytree(run,original)
        row={"files":{},"exit":int((private/f"{label}.exit").read_text())}
        items={}
        for name in ("run.json","host.json","supervisor.json","phase","abort"):
            path=original/name
            if path.is_file():
                row["files"][name]=archive_file(label,name,path,run)
                if name.endswith(".json"):
                    items[name]=json.loads(path.read_bytes())
        report=items.get("run.json",{})
        supervisor=items.get("supervisor.json",{})
        host=items.get("host.json",{})
        log=private/f"{label}.console.log"
        row["consoleSha"]=digest(log.read_bytes())
        if row["exit"] or not report:
            row["files"]["console"]=archive_file(label,"console.txt",log,run)
        samples=host.get("samples",[])
        row["attested"]=bool(supervisor.get("gameBirth") and supervisor.get("loggerPid")
            and supervisor["gamePid"]==host.get("pid")==report.get("manifest",{}).get("pid") and samples
            and all(s["godotCpuPct"] is not None and s["thermalStateRaw"] is not None for s in samples)
            and all(0<b["tSec"]-a["tSec"]<=15 for a,b in zip(samples,samples[1:])))
        row.update(checks=report.get("checks",{}),stop=supervisor.get("stop"),gameExit=supervisor.get("gameExit"))
        records[label]=row
        if report:
            reports[label]=report
        if label.startswith("perf-") and report.get("windows"):
            performance[label]=stats(report,host)
            performance[label]["supervised"]=row["attested"] and not row["stop"]
    for label in ("geometry-on","geometry-off"):
        for name in photos:
            original=private/"originals"/label/(name+".jpg")
            if original.is_file():
                output=OUTPUT/(label+"-"+name+".jpg")
                shutil.copyfile(original,output)
                images[output.name]={"run":label,"sha256":digest(output.read_bytes())}
    write_json("performance.json",{"runs":performance,"budget":budgets(reports)})
    before=json.loads((private/"real-before.json").read_bytes())
    after=json.loads((private/"real-after.json").read_bytes())
    write_json("real-save-fingerprints.json",{"before":before,"after":after,"identical":before==after})
    write_json("index.json",{"role":"independent L2","source":"c7078db8744f9509024f49be09d2f29c2f5686ec",
        "development":"0839ffd0c7cb9b0dc4ba7bcb7b5bc905af5bc168","runs":records,"images":images,
        "geometry":"geometry.json","performance":"performance.json","gates":"gates.json","report":"REVIEW.md",
        "realSaves":"real-save-fingerprints.json","saveCompatibility":"save-compatibility.json","workspace":"workspace.json",
        "productionProof":"production-proof.json"})


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive",type=Path)
    parser.add_argument("--photo",action="append",default=[])
    args=parser.parse_args()
    package(args.archive,args.photo)
