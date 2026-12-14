"""Read-only fingerprints for the five real Tidehaven slots and their backups."""
import hashlib
import json
from pathlib import Path

root = Path.home() / "Library/Application Support/Godot/app_userdata/Tidehaven TE-G10"
slots = ["tidehaven_save_v2.json"]
slots += [f"tidehaven_{tag}_candidate_save.json" for tag in ("g31", "g32", "g33", "g33b")]
fingerprints = {}
for name in [slot + suffix for slot in slots for suffix in ("", ".bak")]:
    target = root / name
    try:
        contents = target.read_bytes()
    except FileNotFoundError:
        fingerprints[name] = {"exists": False, "bytes": None, "sha256": None}
    else:
        fingerprints[name] = {"exists": True, "bytes": len(contents),
                              "sha256": hashlib.sha256(contents).hexdigest()}
print(json.dumps(fingerprints, indent=2))
