#!/usr/bin/env python3
"""
Builds labeled SEA-ART-A01 -> SEA-ART-A02 real player.camera side-by-side A/B plates
and selects compact native AFTER JPEGs for handoff/screenshots/sea-art-a02/ (<= 2 MiB total).
"""
import os
import shutil
from PIL import Image, ImageDraw, ImageFont

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = "/tmp/a02_ab"
OUT = os.path.join(REPO, "handoff", "screenshots", "sea-art-a02")
os.makedirs(OUT, exist_ok=True)


def get_font(size):
    for p in [
        "/System/Library/Fonts/Helvetica.ttc",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    ]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def make_grid_plate(rows, title, out_path):
    """rows: [(label, before_path, after_path), ...]"""
    tw, th = 720, 405
    pad = 14
    hdr_h = 46
    row_lbl_h = 26
    W = pad * 3 + tw * 2
    H = hdr_h + pad + len(rows) * (row_lbl_h + th + pad)
    canvas = Image.new("RGB", (W, H), (18, 22, 26))
    draw = ImageDraw.Draw(canvas)
    f_title = get_font(22)
    f_lbl = get_font(16)
    f_badge = get_font(15)

    draw.text((pad, 11), title, fill=(238, 244, 248), font=f_title)
    y = hdr_h + pad
    for label, b_path, a_path in rows:
        draw.text((pad, y), label, fill=(195, 220, 232), font=f_lbl)
        y += row_lbl_h
        im_b = Image.open(b_path).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
        im_a = Image.open(a_path).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
        canvas.paste(im_b, (pad, y))
        canvas.paste(im_a, (pad * 2 + tw, y))
        for bx, txt, bg in [(pad + 8, "BEFORE · SEA-ART-A01", (36, 46, 56)), (pad * 2 + tw + 8, "AFTER · SEA-ART-A02", (20, 88, 76))]:
            draw.rectangle([bx, y + 8, bx + 206, y + 32], fill=bg)
            draw.text((bx + 8, y + 11), txt, fill=(246, 250, 252), font=f_badge)
        y += th + pad

    canvas.save(out_path, "JPEG", quality=86, optimize=True)
    print(f"WROTE {out_path} ({os.path.getsize(out_path)/1024:.1f} KiB)")


def main():
    make_grid_plate(
        [
            ("View 1 · Cottage Doorway Looking Seaward (Smoothed Road, Berm Flora & Clean Stepping Path)",
             os.path.join(SRC, "a01_before_01_cottage_doorway.jpg"),
             os.path.join(SRC, "a02_final_01_cottage_doorway.jpg")),
            ("View 2 · Porch Terrace & Berm Slope (Zero Polygonal Trapezoid, Organic Coastal Flora & Outcrops)",
             os.path.join(SRC, "a01_before_02_porch_terrace_berm.jpg"),
             os.path.join(SRC, "a02_final_02_porch_terrace_berm.jpg")),
            ("View 4 · Cove Shoreline & Headland Bluff (Dressed Bluff Mound, Stratified Rocks & Wet Cobbles)",
             os.path.join(SRC, "a01_before_04_cove_shoreline.jpg"),
             os.path.join(SRC, "a02_final_04_cove_shoreline.jpg")),
        ],
        "SEA-ART-A02 Private Coast Before / After (Real player.camera, Fixed-Pose Fixture, Medium FSR2-77)",
        os.path.join(OUT, "a02_ab_private_coast.jpg"),
    )

    make_grid_plate(
        [
            ("View 5 · Shallow Reef Seagrass Meadow (Botanical 3-Tier Meadow, Zero Banana-Palm Kelp / Stiff Strips)",
             os.path.join(SRC, "a01_before_05_reef_seagrass_meadow.jpg"),
             os.path.join(SRC, "a02_final_05_reef_seagrass_meadow.jpg")),
            ("View 6 · North Coral Terrace Close-Up (Seamless 3D Brain Coral, Plate Coral, Stratified Ledges)",
             os.path.join(SRC, "a01_before_06_reef_coral_colony_closeup.jpg"),
             os.path.join(SRC, "a02_final_06_reef_coral_colony_closeup.jpg")),
        ],
        "SEA-ART-A02 Shallow Reef Before / After (Real player.camera, Fixed-Pose Fixture, Medium FSR2-77)",
        os.path.join(OUT, "a02_ab_shallow_reef.jpg"),
    )

    # Save 3 crisp standalone native AFTER shots (1280x720 JPEG ~150-220 KiB each) + rain-night protect
    for src_name, dst_name in [
        ("a02_final_01_cottage_doorway.jpg", "a02_after_01_cottage_doorway.jpg"),
        ("a02_final_04_cove_shoreline.jpg", "a02_after_04_cove_shoreline.jpg"),
        ("a02_final_05_reef_seagrass_meadow.jpg", "a02_after_05_reef_seagrass_meadow.jpg"),
        ("a02_final_06_reef_coral_colony_closeup.jpg", "a02_after_06_reef_coral_colony.jpg"),
        ("a02_final_07_rain_night_cottage_protect.jpg", "a02_after_07_rain_night_protect.jpg"),
    ]:
        im = Image.open(os.path.join(SRC, src_name)).convert("RGB")
        dst = os.path.join(OUT, dst_name)
        im.save(dst, "JPEG", quality=84, optimize=True)
        print(f"WROTE {dst} ({os.path.getsize(dst)/1024:.1f} KiB)")

    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".jpg"))
    print(f"TOTAL SCREENSHOTS: {total/1024:.1f} KiB")


if __name__ == "__main__":
    main()
