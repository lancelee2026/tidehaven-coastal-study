# Reef Canyon runtime credits

The Godot meshes are conversions of the owner's historical Reef Canyon sources and archived playable build. Coordinates were rigidly reoriented, the original coast was blended into the current cottage shelf, some repetitions were removed, and rendering was converted to Godot. Only the derived runtime inventory below ships in source control.

| Contents | Credit, rights and source |
|---|---|
| Historical shelf, sandstone banks, normal placement, kelp, seagrass, caustics texture and transformation script | Tidehaven / Blue Hour project originals. Shaped rock profiles used [Namaqualand Boulder 02](https://polyhaven.com/a/namaqualand_boulder_02) and [Rock 07](https://polyhaven.com/a/rock_07). Reef stone and sand are derived from [Rock Face 03](https://polyhaven.com/a/rock_face_03) and [Sand 03](https://polyhaven.com/a/sand_03), [CC0](https://creativecommons.org/publicdomain/zero/1.0/). |
| Crown conch game mesh and color | Smithsonian National Museum of Natural History, [USNM 877275](https://3d.si.edu/es/object/3d/melongena-rexmela-corona-corona%3A86d47c75-f311-466e-823b-98610d132007), CC0. Original processed mesh decoded, rested on its side and placed at the historical 3.9× presentation scale. |
| Spiky sea cucumber and Pacific herring | ffish.asia / floraZia.com. [Apostichopus japonicus](https://sketchfab.com/3d-models/cc0-japanese-spiky-sea-cucumber-6f011a5c78cf4a1296d537156bd2769b) and [Clupea pallasii](https://sketchfab.com/3d-models/cc0-pacific-herring-clupea-pallasii-e36819a39e5841f5971a01e1af6bf399), CC0 as documented in the archive's source manifests. |
| Scallop geometry and part of benthic atlas | Tyler Jackson, [Sea Scallop Shell](https://sketchfab.com/3d-models/sea-scallop-shell-26563b2166ce49d6a80b77d02983357d), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Decimated and retextured in the historic build, decoded and rotated to expose the ribbed exterior for G07. |
| Two coral meshes and color maps | TheRLab, [Pocillopora verrucosa](https://sketchfab.com/3d-models/pocillopora-verrucosa-fresh-sample-2c193de29f7f4f88baf4d9075c07403f) and [Porites lutea](https://sketchfab.com/3d-models/porites-lutea-fresh-sample-c68ad1a0a150487db1207627fc2deceb), CC BY 4.0. Historical decimated meshes and reprojected photos decoded for placement on original bank attachment sites. |
| Water ambience | timsc, [Under water sounds while scuba diving](https://freesound.org/people/timsc/sounds/274491/), CC0. Historic underwater background only, decoded from the archived companded recording. See [audio manifest](../audio/g07_reef_audio_license.json). |

The original archives, full editable third-party sources, restricted G06 cat model, internal video, and native packages are kept locally. Public source recovery uses the project conversion script and retained upstream source records.

G08 restores the archived preview's packed sand and stone relief, with linear height in red and roughness in green. Both come from the CC0 Rock Face 03 and Sand 03 production chain above. The archived and converted input method is in `tools/godot/recover_g08_transit_maps.py`.

G11-B restores two inherited textures. The archive member `apps/blue-hour/studies/reef-canyon/material-textures/wave-focus.webp` is the project's 48-frame refraction bake from `authoring/bake-wave-focus.py`. Restore it with `tar -xOf reef-source.tar.gz <member>`. SHA-256 `d109aae9a568d6cbcb48923fc5cf127197152d5f5f17fedc5b6bbcf6f6eb76cf`. The playable archive already contains the cropped, project-generated living-tissue leaf texture atlas at `assets/textures/living-tissue-atlas.jpg`. Restore with `unzip -p reef-preview.zip <member>`. SHA-256 `4e3ddfe5d19cc7bf23997e4210f3e3e8f3b87c4f88f7c271e6de130c1e7f58e6`. The latter is sampled as color and the former as linear water-optics data.

The two `Apostichopus japonicus` instances use the same licensed scan and stable IDs. Their display lengths are approximately 0.21 m and 0.24 m, based on the model's measured X extent and the species size reference. [FAO identification guide](https://www.fao.org/4/i1918e/i1918e.pdf#page=96)

## G15 shallow reef life

- `pacific-herring.glb` retains the licensed **Clupea pallasii** mesh and texture above. Derived from `School_0` in the G07 ecology pack, input SHA-256 `9d85e1afb21c46a3b04b04b55b2acb3fd41c228807c6359d1c887d9ce90fffb4`. Added two tail blend shapes based on archived `sea-life.ts`, with threshold taper and normal deltas, and adjusted standard-material roughness and metallic response. No emission. Runtime length nominally 0.26 m. Output SHA-256 `1797e5150a4d558d2a8a1d01508ec10e55a39e313fa12324d3b6bc809dba8ad6`. CC0 geometry/texture, the conversion and motion code are project originals.
- `reef_canyon_scallop_sand_pocket_01` uses the same CC BY 4.0 Tyler Jackson scan above. The historical `shore-models.ts` paired-valve approach was adapted using the G07 runtime scan orientation and 0.30 scale (~0.14 m wide). The lower valve is a shallower mirror of the ribbed scan, the upper valve swings around its narrow hinge. Retain the above source, attribution, license and modifications when redistributing.
- Rebuild herring with `python3 tools/godot/build_g15_herring.py godot/assets/reef/reef-canyon-ecology.glb godot/assets/reef/pacific-herring.glb`. The existing `herring-color.jpg` must be beside it. The original G07 packs are preserved. Configure populations in `reef-life.json`, and persistent shell sites in `reef-canyon-waters.json`.

G16 uses the same owned survey and Poly Haven CC0 rock profiles, unchanged original
`open-water.ts` bedHeight, sectorPlants and `landscape.ts` makeOasisReef.
Re-run the G07 converter with the same four arguments plus `--coast` to write
only coast.json, coast/*.glb and conch-normal.jpg. Keep adjacent Godot import
settings (no automatic LOD or compression for streamed border meshes).
The Smithsonian CC0 crown conch normal is identical to preview member
`assets/textures/conch-normal.jpg`, SHA256
`79f978305bda911ce811807385201da4b8d6d650c27b348948c737c46f90acfb`.
The historical engine uses opaque color + normal strength 0.65, roughness
0.72, flipY=false. Runtime restores original V, regenerates tangents and retains
G07 size/placement. No additional roughness or opacity texture in this material.
The water pickup tone adapts the project's Blue Hour 72c124f src/audio.ts
photo ping. No dedicated sound call found in Reef Canyon snorkel.ts capture.

### G17 · Point Reyes Shipwreck

- **Point Reyes Shipwreck - Marin County** by **David Antalek**, [source model](https://sketchfab.com/3d-models/point-reyes-shipwreck-marin-county-b93140adf486475db064eab7da4a675a), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Historical authoring manifest source SHA-256 `f8126d7f0b7df7612af2b02f8f39dd74ffb7993aa9bfc8aed381997880d2c972`. Sketchfab model API also confirms creator and license. The historical project trimmed the photographed beach, simplified and retextured the scan. G17 uses the processed geometry archived in `audited-models.ts`, inherited metre scale and yaw from `wreck.ts`, relocates it from the historic wreck site to the finite coast sector, conforms its settlement grade to the surveyed seabed, and imports matching triangle collision. The fictional wreck in-game is an adaptation of the scan.
- **Weathered Peeling Timber** by **Dimitrios Savva / Poly Haven**, [source](https://polyhaven.com/a/weathered_peeling_timber), CC0. Historical preview members `wreck-timber-color.webp` and `wreck-timber-relief.jpg` retain the scanned wood color and packed linear height/roughness. `wreck-color.webp` retains the original wreck's UV paint re-bake. The production shader adapts the original projected wood finish and uses existing Godot water optics. Historical individual barnacles and scan interior navigation were not migrated.
- Reproduce with the G07 converter using the same four arguments plus `--discovery`; it reads the existing licensed cottage GLB's surveyed far meadow and the frozen reef archives. Keep the existing import settings. The new wreck is in `coast/s2_0.glb`. Preview member SHA-256s, in scan color, wood color and relief order: `367bfb26e89b9c91ec81058f696e870802b918476f86396ac8dedc13f189fac9`, `d38cf58769b10ad2da8c3f2f5be8b6c75839634ff52e882d09797000c9c278db`, `7b8be87a0ae9dab052bb2a501d6e608aa7883ca7452e96668e678f711b1e6c06`.

### G21 · Reef Life Recovery (Mudflat Crab, Moon Jellyfish, Shallow Seagrass, Optional Scuba Breaths)

- **Mudflat crab (`Chasmagnathus convexus`), male** by **ffish.asia / floraZia.com**, [Sketchfab source](https://sketchfab.com/3d-models/cc0-mudflat-crab-c-convexus-18274b2d31cb4c58aba07c5f9c6fa950), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Upstream archive SHA-256 `ea6cb330576fdbbf0845bde94a2332a3538bba542a4a8dfa7b14c50e80dd9e49`. Restored from frozen `bluetime@72c124f` (`audited-models.ts` + `shore-models.ts`) via `tools/godot/g21/build_g21_assets.py` into `mudflat-crab.glb` (SHA-256 `2fa9e35d3fd6add1f56c44a25dd0b0fff28620594412020f9fcbd83f0abda5de`) and `crab-color.webp` (SHA-256 `55b1f36e1f474e177828d1c45ba51fe9dd4d2dca5c6d2d0cd759555d754f0774`), paired with project-original procedural articulated claws and 8-leg IK gait in `godot/scripts/reef_g21_life.gd`. Retain creator attribution, license link, and modification note when redistributing.
- **Moon Jellyfish (`Aurelia`)** and **Shallow Seagrass Meadow tuft**: Project-original procedural geometry and shaders ported from frozen `bluetime@72c124f` (`moon-jellies.ts`, `ecology.ts`). Zero external third-party restrictions.
- **Optional Scuba Regulator Breaths (`scuba_breath_01..04.mp3`)**: timsc, [Under water sounds while scuba diving](https://freesound.org/people/timsc/sounds/274491/), **CC0-1.0** (upstream SHA-256 `fac0c26fe3c7ded27bd063c45f88d958ed94b58d3f93239c73fd89ed7419f56b`). Decoded from `bluetime@72c124f:scuba-recording.ts` (`recordedBreaths` indices 0, 2, 4, 6) via `tools/godot/g21/build_g21_assets.py` for the OFF-by-default optional scuba audio mode. Full hashes in `godot/assets/reef/g21_provenance.json`.

The pinned archive records the crab under CC BY 4.0. The [current Sketchfab model API](https://api.sketchfab.com/v3/models/18274b2d31cb4c58aba07c5f9c6fa950) lists CC0 for the same model ID and creator. Retain the historical attribution and modification notice for the archived derivative, including its extracted Godot import texture.

### G28 · Point Reyes Wreck Interior Exploration (Breached Aft Hold & Acorn Barnacles)

- Retains the G17 **Point Reyes Shipwreck - Marin County** scan by **David Antalek** ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), source SHA-256 `f8126d7f0b7df7612af2b02f8f39dd74ffb7993aa9bfc8aed381997880d2c972`) and **Weathered Peeling Timber** by **Dimitrios Savva / Poly Haven** (CC0, `wreck-timber-color.webp` SHA-256 `d38cf58769b10ad2da8c3f2f5be8b6c75839634ff52e882d09797000c9c278db`, `wreck-timber-relief.jpg` SHA-256 `7b8be87a0ae9dab052bb2a501d6e608aa7883ca7452e96668e678f711b1e6c06`) unmodified.
- **Breached Aft Hold Structure & Light Shafts** (`godot/scripts/wreck_interior_g28.gd`, `wreck_interior_timber_g28.gdshader`, `wreck_light_shaft_g28.gdshader`): Project-original procedural aft hold timbers, chart chest/compass/lantern/helm wheel, and volumetric light shafts reusing the above Poly Haven CC0 timber textures and shared `reef_optics.gdshaderinc`. Zero new third-party binary assets.
- **Hull Acorn Barnacles (`hullBarnacles`)**: Project-original procedural 6-plate acorn barnacle shell geometry ported from frozen `bluetime@72c124f6` (`apps/blue-hour/studies/reef-canyon/wreck.ts`, CC0-1.0 / project original).
- **Reused Local CC0 Props & Sheltering Marine Life**: Reuses existing project-original CC0 `coastal_forage_props.glb` crate/jars/pitcher/bottle and already-audited CC0-1.0 `pencil_urchin_cc0.glb`, `sand_star_cc0.glb`, and `pacific-herring.glb` (zero new binary copies).

### SEA-ART-A02 · Shallow Reef Botanical Seagrass, Oceanic Kelp, Seamless Brain/Plate Corals & Stratified Limestone (CC0-1.0)

- `reef_assets_a02_cc0.glb` (145.0 KiB, SHA-256 `1d404a1b1c6fed87b1ed1c392f6c83b62310fa950bae884cd0332bfc2063c61e`): 100% project-original procedural/sculpted CC0-1.0 Blender 5.3.0 meshes (`Seagrass_CoreTall`, `Seagrass_MidCluster`, `Seagrass_EdgeShoots`, `Kelp_OceanFrond`, `BrainCoral_DomeA`, `BrainCoral_DomeB`, `PlateCoral_Shelf`, `ReefStratified_Ledge`), deterministically reproducible via `/Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_sea_art_a02_assets.py` (script SHA-256 `e657a3b4f477d89a9c27f31bde6b4a838bfeb3e79967cce5e15bbd3c60e7e7e3`).
- Shaded via project-original `reef_brain_coral_a02.gdshader` (seamless 3D procedural labyrinthine brain coral & tiered plate coral, zero UV atlas seams) and `reef_foliage.gdshader` (`a02_meadow_mode`), reusing shared `reef_optics.gdshaderinc` and CC0 `wave-focus.webp` / `reef-stone-color.webp`. Zero new restricted third-party binaries.

### SEA-ART-A03 · Marine Motion, Point Reyes Curved Hold Ribs & Dinghy Bow Trim (CC0-1.0)

- `wreck_assets_a03_cc0.glb` (119.3 KiB, SHA-256 `a918bd1ef27314dbb0d51730f0ab0168ff2e614c0961e4c7ab2477bbe2515933`): 100% project-original procedural/sculpted CC0-1.0 Blender 5.3.0 meshes (`WreckCurvedRib_Port`, `WreckCurvedRib_Stbd`, `WreckBrokenStrake_A`, `WreckBrokenStrake_B`, `WreckBrokenBeam_Curved`, `WreckSiltDrift_Port`, `WreckSiltDrift_Stbd`, `WreckHelmWheel_Sculpt`, `DinghyBowStemTrim`), deterministically reproducible via `/Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_sea_art_a03_assets.py` (script SHA-256 `40f086d1156f3e35223f09e211ab8d8f4588c8e2a0c111427ebdf0fe6f4b92a4`).
- Shaded via project-original `wreck_barnacle_prop_a03.gdshader`, `wreck_interior_timber_g28.gdshader` (`a03_art_weight`), `boat_hull_a03.gdshader`, `surf_spray_a03.gdshader`, and bounded `coastal_ocean.gdshader` (`a03_surf_weight` inside `g24_cove_bounds`), reusing shared `reef_optics.gdshaderinc` and existing CC0 textures (`wreck-timber-color.webp`, `wreck-timber-relief.jpg`, `wave-focus.webp`, `floor-c.webp`, `floor-n.webp`). Zero new third-party restricted binaries.
