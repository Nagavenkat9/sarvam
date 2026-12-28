"""Post-process preview renders (run with normal Python + Pillow, not Blender).

  * upscale every <name>_small.png from 480x270 to 960x540 with NEAREST (no smoothing)
  * compose blender/previews/all.png contact sheet (normal + small-upscaled side by side)

Run:  python blender/scripts/make_previews.py
"""

import json
import os
from PIL import Image, ImageDraw, ImageFont

SCRIPTS_DIR = os.path.dirname(os.path.abspath(__file__))
BLENDER_DIR = os.path.dirname(SCRIPTS_DIR)
PREVIEWS = os.path.join(BLENDER_DIR, "previews")

ORDER = [
    # Level 1: records office
    "office", "map_table", "scroll_shelf", "old_map",
    # Level 2: houses + hero granary
    "house_tile_a", "house_tile_b", "porch_avva", "grain_store",
    # Level 2: nature + cart
    "banyan", "palm", "banana", "cart_bullock",
    # Level 2: bridges + stepwell
    "bridge_fixed", "bridge_broken", "stepwell",
    # Level 3: canal gate
    "canal_gate", "trench", "trench_props", "clay_gate", "clay_gate_broken",
    "clay_bank", "water_pot", "writing_seat",
    # small scenery + props
    "grass_clump", "flower_bush", "rock_a", "rock_b", "reeds", "well_pulley",
    "string_cot", "hen", "goat", "resting_bullock", "clothes_line", "firewood",
    "basket_grain", "diya_lamp", "signpost", "small_boat",
    "fence", "pots", "haystack", "market_stall",
    # people
    "hero", "farmer", "merchant", "old_woman", "minister",
    "clerk", "foreman", "builder", "old_man", "worker",
]

BG = (34, 26, 20)
PANEL = (48, 37, 28)
CREAM = (241, 231, 211)
TURMERIC = (227, 167, 47)
TERRACOTTA = (194, 87, 43)
MUTED = (176, 160, 138)


def load_font(size, bold=False):
    candidates = [
        "C:/Windows/Fonts/segoeuib.ttf" if bold else "C:/Windows/Fonts/segoeui.ttf",
        "C:/Windows/Fonts/arialbd.ttf" if bold else "C:/Windows/Fonts/arial.ttf",
        "C:/Windows/Fonts/DejaVuSans-Bold.ttf" if bold else "C:/Windows/Fonts/DejaVuSans.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


def upscale_small():
    for name in ORDER:
        path = os.path.join(PREVIEWS, name + "_small.png")
        if not os.path.exists(path):
            print("missing", path)
            continue
        im = Image.open(path).convert("RGB")
        if im.size == (480, 270):
            im = im.resize((960, 540), Image.NEAREST)
            im.save(path)
            print("upscaled", name, "->", im.size)
        elif im.size == (960, 540):
            print("already upscaled", name)
        else:
            print("unexpected size", name, im.size)


def make_contact_sheet():
    with open(os.path.join(BLENDER_DIR, "verify_report.json"), "r", encoding="utf-8") as fh:
        report = json.load(fh)
    models = report["models"]
    cols = 4
    rows = (len(ORDER) + cols - 1) // cols
    cell_w, cell_h = 960, 270 + 38
    pad = 24
    title_h = 78
    footer_h = 34
    sheet_w = pad + cols * (cell_w + pad)
    sheet_h = title_h + rows * (cell_h + pad) + footer_h
    sheet = Image.new("RGB", (sheet_w, sheet_h), BG)
    draw = ImageDraw.Draw(sheet)
    f_title = load_font(34, bold=True)
    f_sub = load_font(17)
    f_name = load_font(20, bold=True)
    f_meta = load_font(15)
    f_tag = load_font(13, bold=True)

    draw.text((pad, 16), "WHO BROKE YOU  /  All %d models (high detail)" % len(ORDER), font=f_title, fill=CREAM)
    draw.text((pad, 52), "Game camera: orthographic, tilted 35 deg down, turned 45 deg  |  left: normal 960x540  |  right: 480x270 upscaled x2 nearest",
              font=f_sub, fill=MUTED)
    draw.line([(pad, title_h - 8), (sheet_w - pad, title_h - 8)], fill=TERRACOTTA, width=2)

    for idx, name in enumerate(ORDER):
        col = idx % cols
        row = idx // cols
        x0 = pad + col * (cell_w + pad)
        y0 = title_h + row * (cell_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=PANEL)
        info = models.get(name, {})
        tris = info.get("tris", "?")
        limit = info.get("limit", "?")
        kind = info.get("kind", "")
        draw.text((x0 + 12, y0 + 7), name, font=f_name, fill=CREAM)
        meta = "%s tris / limit %s  -  %s" % (tris, limit, kind)
        tw = draw.textlength(meta, font=f_meta)
        draw.text((x0 + cell_w - tw - 12, y0 + 11), meta, font=f_meta, fill=TURMERIC)
        # normal preview (downscaled 2x for the sheet)
        normal = Image.open(os.path.join(PREVIEWS, name + ".png")).convert("RGB").resize((480, 270), Image.LANCZOS)
        small = Image.open(os.path.join(PREVIEWS, name + "_small.png")).convert("RGB").resize((480, 270), Image.NEAREST)
        sheet.paste(normal, (x0, y0 + 38))
        sheet.paste(small, (x0 + 480, y0 + 38))
        draw.line([(x0 + 480, y0 + 38), (x0 + 480, y0 + 38 + 270)], fill=BG, width=2)
        draw.rectangle([x0 + 8, y0 + 44, x0 + 92, y0 + 64], fill=(34, 26, 20))
        draw.text((x0 + 14, y0 + 47), "NORMAL", font=f_tag, fill=CREAM)
        draw.rectangle([x0 + 488, y0 + 44, x0 + 604, y0 + 64], fill=(34, 26, 20))
        draw.text((x0 + 494, y0 + 47), "480x270 x2", font=f_tag, fill=CREAM)

    draw.text((pad, sheet_h - footer_h + 6),
              "%d models  |  smooth shading, bevels, shared flat palette + vertex colours (COLOR_0), no image textures  |  grain_store has child node 'door'  |  all .glb verified by re-import in Blender" % len(ORDER),
              font=f_sub, fill=MUTED)
    out = os.path.join(PREVIEWS, "all.png")
    sheet.save(out)
    print("contact sheet:", out, sheet.size)


if __name__ == "__main__":
    upscale_small()
    make_contact_sheet()
