# TE-G02 Curated Inspection Screenshots (`Detached Standalone macOS .app · Godot 4.7.2 Forward+`)

All 5 boards below were captured directly inside the **detached standalone macOS `.app` bundle** copied outside the repository (`/tmp/te-g02-detached-app/Tidehaven-TE-G02-macOS.app`), proving zero `repo_root` dependency and full A8.5/A8.7 Seaside Cottage Phase 1 + Cafe/Grocery/Coexist shared-engine rendering.

| # | File | Size | What It Proves |
| --- | --- | --- | --- |
| 1 | `te-g02-cottage-living-day-night.jpg` | ~200 KB | Cottage Living Room Day High vs Low (`0.75×` render scale + 2 SDFGI cascades, same camera), Living Room Night (A8.5 fixtures + dynamic coffee-table/corner lamps), and Kitchen/Dining/Hearth + Open Bedroom Pocket Door. |
| 2 | `te-g02-cottage-bedroom-day-night.jpg` | ~85 KB | Cottage Bedroom Day & Night: inherited A8.5/A8.7 bedframe & sheet albedo fixes, desk/chair, curtains, warm bedside lamp glow, and closed pocket door. |
| 3 | `te-g02-cottage-courtyard-exterior.jpg` | ~224 KB | Full `1280×720` Seaside Cottage Phase 1 exterior: pergola porch beam shadows, slatted green shutters, stone steps, sloped coastal courtyard (`HeightMapShape3D`), clear glass view into living room. |
| 4 | `te-g02-item-placement-contract.jpg` | ~94 KB | Unified Item/Luminaire Placement Contract (`items_contract.json` v1.0.0): physics-validated tabletop & floor placement (`9/9` valid/rejection/isolation checks pass) + flush coffee-table lamp in Cottage. |
| 5 | `te-g02-cross-building-regression.jpg` | ~111 KB | Zero-hack cross-building regression on Cafe Night, Grocery Night, and 3-Building Coexist Day (`118.34 fps` @ 720p, `60.00 fps` @ 1080p in standalone release `.app`). |
