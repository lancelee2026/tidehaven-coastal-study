from pathlib import Path
from hashlib import sha256
import json,sys
archive=Path(sys.argv[1])
output=Path(sys.argv[2])
def run(label): return Path((archive/(label+".path")).read_text().strip())
def history(label,name):
    return json.loads((run(label)/"run.json").read_bytes()).get(name)
def artifact(label):
    d=run(label)
    slot=d/"slot.json"
    value=json.loads(slot.read_bytes())
    paths={}
    for suffix in ["",".bak",".tmp",".bak.tmp",".g34c-previous",".g34c-previous.tmp",".g34c-transaction",".g34c-transaction/intent",".g34c-transaction/backup"]:
        p=d/("slot.json"+suffix)
        paths[suffix or "primary"]={"type":"file","sha256":sha256(p.read_bytes()).hexdigest(),"size":p.stat().st_size} if p.is_file() else {"type":"directory" if p.is_dir() else "absent"}
    return value,paths
seed,a=artifact("seed-off")
candidate,b=artifact("exercise-on")
rollback,c=artifact("rollback-off")
locked_fields={
  "schema":"schemaVersion","story":"townStory","weather":"weather",
  "placements":"placedByWorld","journal":"diveJournal","observations":"diveObservationsV1",
}
summary={"artifacts":{"seed":a,"candidate":b,"rollback":c},
  "chain":{"seedByteMatch":a["primary"]["sha256"]==history("exercise-on","oldSlotOnCandidate")["slotSha"],
    "rotationCopiedPriorBytes":a["primary"]==b[".bak"],"rollbackByteMatch":b["primary"]==c["primary"],
    "candidateLocalReloadByteMatch":b["primary"]["sha256"]==history("exercise-on","candidateSeamF5F9")["slotSha"]},
  "compatibility":{k:seed.get(f)==candidate.get(f)==rollback.get(f) for k,f in locked_fields.items()},
  "residentVersion": [x["residentLife"]["version"] for x in (seed,candidate,rollback)],
  "inventoryStableKeys":{key:seed["inventory"].get(key)==candidate["inventory"].get(key)==rollback["inventory"].get(key)
    for key in ("stacks","renewable","collectedForage")},
  "backupReadOnlyRollbackInNewSlot":c[".bak"]["type"]=="absent",
  "scope":"Isolated fixture. Primary alone staged in subsequent run; no unexercised claim about backup restore or production economy."}
for name,label in [("oldToOn","exercise-on"),("candidateF5F9","exercise-on"),("candidateToOff","rollback-off")]:
    key={"oldToOn":"oldSlotOnCandidate","candidateF5F9":"candidateSeamF5F9","candidateToOff":"candidateOnOldGeometry"}[name]
    summary[name]=history(label,key)
if (archive/"seam-exit-on.exit").exists():
    summary["secondSeamFromOff"]=history("seam-exit-on","seamF9")
    summary["secondSeamSeed"]=history("seam-seed-off","fixture")
output.write_text(json.dumps(summary,ensure_ascii=False,indent=2)+"\n")
