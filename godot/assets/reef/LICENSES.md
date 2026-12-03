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
