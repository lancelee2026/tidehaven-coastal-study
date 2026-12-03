"""Copy only credited Northlight maps and convert the archived Reef relief."""
import argparse
import hashlib
import json
from pathlib import Path
from zipfile import ZipFile

from PIL import Image

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("northlight", type=Path)
parser.add_argument("reef_preview", type=Path)
parser.add_argument("godot_assets", type=Path)
args = parser.parse_args()
town = args.godot_assets / "town"
names = ("floor-c.webp", "floor-n.webp", "plaster-c.webp", "plaster-n.webp", "fieldstone.webp")
records = {}
with ZipFile(args.northlight) as archive:
    for file in names:
        entry, = [x for x in archive.namelist() if x.endswith("/public/art/" + file)]
        raw = archive.read(entry)
        (town / file).write_bytes(raw)
        records[file] = hashlib.sha256(raw).hexdigest()
    credits, = [x for x in archive.namelist() if x.endswith("/public/credits/assets.json")]
    useful = {"wood_table_worn", "white_plaster_02", "oak_wood_planks", "fieldstone"}
    records["credits"] = [item for item in json.loads(archive.read(credits)) if item["name"] in useful]
for substrate in ("sand", "stone"):
    stem = f"reef-{substrate}-relief"
    source = args.reef_preview / "assets/textures" / (stem + ".jpg")
    records[source.name] = hashlib.sha256(source.read_bytes()).hexdigest()
    with Image.open(source) as image:
        image.thumbnail((768, 768), Image.Resampling.LANCZOS)
        image.save(args.godot_assets / "reef" / (stem + ".webp"), lossless=True, method=5)
(town / "material-sources.json").write_text(json.dumps(records, indent=2, ensure_ascii=False) + "\n")
