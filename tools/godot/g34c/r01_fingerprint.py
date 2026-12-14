import hashlib
import json
import stat
from pathlib import Path

root = Path.home() / "Library/Application Support/Godot/app_userdata/Tidehaven TE-G10"
slots = ["tidehaven_save_v2.json", *[f"tidehaven_{tag}_candidate_save.json" for tag in ("g31", "g32", "g33", "g33b", "g34c")]]
c = slots[-1]
def fingerprint(file):
    try:
        info = file.lstat()
    except FileNotFoundError:
        return {"type": "absent", "bytes": None, "sha256": None}
    if not stat.S_ISREG(info.st_mode):
        return {"type": stat.filemode(info.st_mode)[0], "bytes": info.st_size, "sha256": None}
    with file.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    return {"type": "file", "bytes": info.st_size, "sha256": digest}
paths = [s + suffix for s in slots for suffix in ("", ".bak")]
aux = [c + suffix for suffix in (".tmp", ".bak.tmp", ".g34c-previous", ".g34c-previous.tmp",
    ".g34c-transaction", ".g34c-transaction/intent", ".g34c-transaction/backup")]
print(json.dumps({group: {name: fingerprint(root / name) for name in names}
    for group, names in [("primaryAndBackup", paths), ("auxiliary", aux)]}, indent=2))
