# Tidehaven residents

The cafe keeper, grocery keeper and bay fisher use the Microsoft Rocketbox Avatar Library (MIT) and its motion capture, via the Blender conversions by Rohit Biradar (MIT). The base avatars are `Female_Adult_03`, `Male_Adult_11`, and `Male_Adult_01`. The prepared GLBs keep each original outfit with the skin, hair, and footwear, and trim unused wardrobe geometry, facial morphs, and clips. Actor identity, outfits and gameplay configuration are independent of the upstream demo names.

[Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) · [Pinned Blender conversion](https://github.com/memoriesrohit/avatar-studio/tree/2fd9ec82fbe1613d40ae38aadcca3f410725f740/tools/rocketbox) · [Source and output hashes](sources.json) · [Copyright and MIT license](THIRD_PARTY_NOTICES.md) · [Conversion project license](LICENSE-avatar-studio.txt)

`python3 tools/godot/prepare_g09_residents.py SOURCE_DIR godot/assets/residents` recreates all runtime GLBs from the three licensed upstream files. The glTF originals remain at their pinned upstream URLs and are not duplicated in this repository.

G11-B restores the existing `Think` motion from the same pinned, verified cafe keeper source. The station's activity cadence is data-driven and resumes locomotion and conversation through the previous actor. The supplied source does not include seated work or a complete workstation motion. The preparation command above remains the same.

## G33-B candidate assets

The three independent avatars are the original `Gardener_Male_01`, `Female_Adult_12`, and `Female_Adult_08` (`priya_casual`). They are MIT-licensed Rocketbox assets. The first two derive from [Microsoft Rocketbox at 0943055](https://github.com/microsoft/Microsoft-Rocketbox/tree/0943055db6ec570bcef9f2c8b41c9e5467c808f9). The third uses the [pinned avatar-studio conversion](https://github.com/memoriesrohit/avatar-studio/blob/2fd9ec82fbe1613d40ae38aadcca3f410725f740/models/priya_casual.glb). Keep both existing MIT notices. The runtime files reuse the verified Gate 0 trims. [Hashes and sources](sources.json) · [Static inspection](../../../handoff/evidence/g33b/gate0-static.json).
