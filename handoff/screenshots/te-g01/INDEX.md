# TE-G01 Curated Inspection Screenshots (`Godot 4.7.2 Forward+ Metal`)

All 5 curated boards below were captured directly from clean-checkout runs of `godot/` (`TE-G01`), with 100% sanitized glTF 2.0 core-spec textures (zero missing assets, zero white-box placeholders) and calibrated lighting/fog/exposure.

| # | File | Size | What It Proves |
| --- | --- | --- | --- |
| 1 | `te-g01-day-indoor-outdoor.jpg` | ~155 KB | Cafe Day interior under SDFGI bounded auto-exposure (`0.4881` sRGB Y far wall) vs locked `0 EV` (`0.2663`), clean exterior without blowout, and local `VoxelGI` control (`571.3 ms` bake, `0.5636` far wall). |
| 2 | `te-g01-solo-luminaires.jpg` | ~126 KB | All 5 formal luminaires lit individually (`pendant`, `table lamp`, `floor lamp`, `flashlight`, `candlestick`) + all-removed moonless night baseline (`0.0000` display sRGB Y residual). |
| 3 | `te-g01-night-dynamic-move.jpg` | ~181 KB | Night clearcoat window glass specular reflections (candle flame + table/floor lamp cones), VoxelGI night bounce control, and 4 dynamic luminaires BEFORE vs AFTER live move + rotate + `user://` save/reload roundtrip (`4/4 exactMatch`). |
| 4 | `te-g01-grocery-cross-building.jpg` | ~53 KB | Cross-building reuse on `coastal_grocery_01` with zero per-building rendering code: open doorway night illumination vs sealed partition storage room isolation (`0.0570` sealed vs `0.2616` moved inside = `4.6×`). |
| 5 | `te-g01-coexist-3bld-clean.jpg` | ~267 KB | 3-building coexist (`rendering_lab_01` + `coastal_cafe_01` + `coastal_grocery_01`) daylight full view: olive tree bark, rocky outcrop, gravel, terracotta roofs, clear glass windows — 100% textured, `60.00 fps` @ 720p & `60.06 fps` @ 1080p. |
