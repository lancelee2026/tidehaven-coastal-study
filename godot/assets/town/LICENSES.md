# G08 coastal assets

The lighthouse, quay, clinker dinghy and original dimensions come from the owner's T01 source at `95d766ba8e51bf6cc111c126832e98349aebce28`. [Source record and hashes](t01-coastal-transit.source.json). Continuous route and asset conversion use the existing project. The original open dinghy has benches and a cargo ledger rather than a separate enclosed cabin mesh.

- Coast Land Rocks 01, Rob Tuytel and Rico Cilliers. Original G08 runtime JPEGs from T01, CC0. [Poly Haven](https://polyhaven.com/a/coast_land_rocks_01)
- Rocky Trail, Amal Kumar. Original G08 runtime JPEGs from T01, CC0. [Poly Haven](https://polyhaven.com/a/rocky_trail)
- Recovered Northlight plaster and timber maps come from the project archive. Its credits record CC0 Poly Haven plaster and oak/wood, with project-generated fieldstone. Original material factors remain in the GLB and the maps bind through the Godot material profile. See [hashes and credits](material-sources.json).
- Other existing Godot assets keep their G07 provenance, including the local-only cat asset. It remains excluded from Git.

## G11-A onshore scans

- **Coast Rocks 05**, Rob Tuytel, and **Namaqualand Boulder 04**, Jenelle van Heerden. The CC0 scans and source records already present in `art/asset-manifest.json` provide the editable input. `g11a-coast-scans.glb` restores the original albedo, normals and packed surface maps at 1024 px while keeping the A8 ground-centered dimensions. The 3,199- and 2,700-triangle meshes share the existing A8 instance placements. The scan bases remain buried by those placements.
- From the workspace root run Blender in background with `--python tools/blender/g11a_coast_scans.py`, then run `python3 tools/blender/g11a_coast_scans.py --pack /tmp/tidehaven-coast-scans-master.glb` with Pillow. The Blender entry accepts the directory of the two source glTF files' parent folders and an explicit intermediate output after `--`. The Godot import embeds the maps using [Basis Universal](https://docs.godotengine.org/en/4.7/classes/class_gltfstate.html).
- The verge grass and track maps reuse the existing A8 and G08 assets. The town layout limits the inherited Pelican Light tower removal to the playable town. The G10 standalone and source remain the frozen historical references.

- G11-B.1 的 `scenes/assets/coastal_roof_boarding.tscn` 为项目自制的屋顶木铺板。材质复用同一模块 GLB 内的 Northlight `Dark roof oak` 色图与法线，不另行打包纹理。

## SEA-ART-A02 · Scene Entity & Coastal Flora/Rock Assets (CC0-1.0)

- `coast_assets_a02_cc0.glb` (149.2 KiB, SHA-256 `7e3e2f95c58a2a9c5db7bf044de5afd8dcc9c6b6c0becef72c1616ac8af26744`): 100% project-original procedural/sculpted CC0-1.0 Blender 5.3.0 meshes (`CoastMarramGrass_Tall`, `CoastFescue_Tuft`, `CoastRosemaryScrub`, `CoastSeaThrift`, `CoastLimestone_OutcropA`, `CoastLimestone_OutcropB`, `CoastCobble_Cluster`, `CoastDriftwood_Log`), deterministically reproducible via `/Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_sea_art_a02_assets.py` (script SHA-256 `e657a3b4f477d89a9c27f31bde6b4a838bfeb3e79967cce5e15bbd3c60e7e7e3`).
- Rock and driftwood surfaces reuse the already-audited CC0 Poly Haven `coast_land_rocks_01.jpg` / `-n.jpg`, `floor-c.webp` / `-n.webp`, and `g11a-coast-scans.glb` boulders documented above; vegetation uses pure vertex-color metadata (`coast_flora_a02.gdshader`, zero restricted textures).

## TE-G29 · Coastal Cruiser Bicycle Asset (CC0-1.0)

- `coastal_bicycle_g29_cc0.glb` (115.7 KiB, SHA-256 `00091d45e5f8c384ed38f187e6c391771b3cf3f3ec9f23f0615d247c63c395f9`): 100% project-original procedural/articulated CC0-1.0 Blender 5.3.0 coastal cruiser bicycle (`BikeFrame`, `BikeForkSteering`, `BikeFrontWheel`, `BikeRearWheel`, `BikeCrankset`, `BikeKickstand`, woven rattan front basket, oak rear rack, brass bell & vintage headlamp; pure procedural PBR materials, zero restricted textures), deterministically reproducible via `/Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_g29_bicycle_asset.py` (script SHA-256 `9fab5969372d2bfb5c01a9eb13323fb836e8b2ee7cb631c6da9e49e9a40ec573`). Historical `bluetime`/`tidehaven` archives contained no bicycle mesh.
