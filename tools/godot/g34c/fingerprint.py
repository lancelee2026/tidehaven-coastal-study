"""Read-only real save fingerprints for six slots and their backups."""
import hashlib
import json
from pathlib import Path

root = Path.home() / "Library/Application Support/Godot/app_userdata/Tidehaven TE-G10"
slots = ["tidehaven_save_v2.json"]
slots.extend(f"tidehaven_{tag}_candidate_save.json" for tag in ("g31", "g32", "g33", "g33b", "g34c"))
fingerprints = {}
for slot in slots:
    for suffix in ("", ".bak"):
        name = slot + suffix
        file = root / name
        try:
            data = file.read_bytes()
        except FileNotFoundError:
            fingerprints[name] = {"exists": False, "bytes": None, "sha256": None}
        else:
            fingerprints[name] = {"exists": True, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
print(json.dumps(fingerprints, indent=2))
