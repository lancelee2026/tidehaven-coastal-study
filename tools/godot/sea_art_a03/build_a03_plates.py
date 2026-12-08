#!/usr/bin/env python3
"""
SEA-ART-A03 · Builds clean side-by-side A02 (BEFORE) -> A03 (AFTER) comparison plates
from real player.camera captures in /tmp/a03_media -> handoff/screenshots/sea-art-a03/.
"""
import os
from PIL import Image, ImageDraw, ImageFont

SRC_DIR = "/tmp/a03_media"
OUT_DIR = "handoff/screenshots/sea-art-a03"
os.makedirs(OUT_DIR, exist_ok=True)

PLATES = [
    ("01_cove_surf_day", "A03-1 Daytime Cove Surf & Cellular Swash (OUT-05)"),
    ("02_cove_rocks_surf_closeup", "A03-2 Cove Boulders Rock-Contact Impact Foam & Spray (OUT-05)"),
    ("03_cove_rain_night_outdoor", "A03-3 Rain-Night Outdoor Storm Surf & Spatial Audio Contrast"),
    ("04_cottage_rain_night_indoor", "A03-4 Rain-Night Cozy Cottage Indoor Protection & Warm Audio Mix"),
    ("05_wreck_aft_hold", "A03-5 Point Reyes Wreck Curved Oak Ribs, Broken Strakes & Optics Barnacles (G28-AV)"),
    ("06_boat_waterline_berth", "A03-6 Moored Dinghy Wet Waterline, Meniscus Foam & Bow Trim (G22-HULL)"),
    ("07_scuba_bubbles_mask", "A03-7 Underwater Snell TIR (Sailboat Bleed Fix) & Slimmed Scuba Mask (G27-AV)"),
]


def load_font(size):
    for p in [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
        "/System/Library/Fonts/SFNS.ttf",
    ]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


font_title = load_font(19)
font_tag = load_font(16)

for shot_id, title in PLATES:
    p_before = os.path.join(SRC_DIR, f"a02_before_{shot_id}.jpg")
    p_after = os.path.join(SRC_DIR, f"a03_v2_{shot_id}.jpg")
    if not (os.path.exists(p_before) and os.path.exists(p_after)):
        print(f"SKIP missing {shot_id}")
        continue
    im_b = Image.open(p_before).convert("RGB").resize((800, 450), Image.Resampling.LANCZOS)
    im_a = Image.open(p_after).convert("RGB").resize((800, 450), Image.Resampling.LANCZOS)

    pad = 10
    hdr = 34
    canvas = Image.new("RGB", (800 * 2 + pad * 3, 450 + hdr + pad * 2), (16, 20, 24))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad + 4, 8), title, fill=(238, 244, 248), font=font_title)

    canvas.paste(im_b, (pad, hdr))
    canvas.paste(im_a, (pad * 2 + 800, hdr))

    # Corner badges
    draw.rectangle([pad + 8, hdr + 8, pad + 218, hdr + 34], fill=(20, 24, 28))
    draw.text((pad + 16, hdr + 12), "BEFORE (SEA-ART-A02)", fill=(220, 224, 228), font=font_tag)

    x2 = pad * 2 + 800
    draw.rectangle([x2 + 8, hdr + 8, x2 + 216, hdr + 34], fill=(14, 62, 58))
    draw.text((x2 + 16, hdr + 12), "AFTER (SEA-ART-A03)", fill=(230, 255, 248), font=font_tag)

    out_path = os.path.join(OUT_DIR, f"ab_{shot_id}.jpg")
    canvas.save(out_path, quality=82, optimize=True)
    print(f"WROTE {out_path} ({os.path.getsize(out_path) // 1024} KiB)")
