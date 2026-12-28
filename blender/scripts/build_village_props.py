"""Build the remaining high-detail village models:
bridge_fixed, bridge_broken, stepwell (structures, limit 15,000)
fence, pots, haystack, market_stall (small props, limit 2,500).

Run:  blender --background --factory-startup --python blender/scripts/build_village_props.py
      (optional) -- --only bridge_fixed,bridge_broken,stepwell

Same names, footprints, origins, facing and colours as before.
Bridges keep their deck-top origin (z = 0) with posts down to z = -0.55.
Smooth shading, bevels and vertex colours.
"""

import bpy
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
import build_nature as N
from mathutils import Vector

TAU = math.pi * 2.0


# ===========================================================================
# Helpers
# ===========================================================================

def flat_xy(name, pts_xy, z, mat):
    v = [(x, y, z) for x, y in pts_xy]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def flat_xz(name, pts_xz, y, mat):
    v = [(x, y, z) for x, z in pts_xz]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def rope_swag(objs, p0, p1, sag=0.12, r=0.022, mat="sack", segs=5, sides=5):
    """Sagging rope between two points as a chain of short cylinders."""
    p0, p1 = Vector(p0), Vector(p1)
    pts = []
    for i in range(segs + 1):
        t = i / segs
        p = p0.lerp(p1, t)
        p.z -= sag * math.sin(t * math.pi)
        pts.append(p)
    for i in range(segs):
        objs.append(C.beam_cyl("rope", tuple(pts[i]), tuple(pts[i + 1]), r, r, mat, sides=sides, cap=True))


def add_rope_wrap(objs, x, y, z, r=0.13, minor=0.026, mat="sack", turns=2, spacing=0.045):
    """A few rope turns wrapped around a post."""
    for k in range(turns):
        objs.append(C.torus("rope_wrap", r, minor, (x, y, z + k * spacing), mat, major_segs=8, minor_segs=4))


def add_bridge_post(objs, x, y, z_bottom=-0.55, z_top=0.95, cap=True, lashing=True, finial=True):
    """Square wooden bridge post with chamfer, carved collar, rope lashing and pyramid cap."""
    h = z_top - z_bottom
    zc = (z_top + z_bottom) / 2.0
    objs.append(C.box("post", (0.20, 0.20, h), (x, y, zc), "wood", bevel=0.03, bevel_segments=1))
    # iron band at the waterline
    objs.append(C.box("post_iron", (0.225, 0.225, 0.07), (x, y, -0.34), "iron", bevel=0.012))
    # carved collar just above the deck
    objs.append(C.box("post_collar", (0.25, 0.25, 0.06), (x, y, 0.10), "wood_light", bevel=0.015))
    if lashing:
        add_rope_wrap(objs, x, y, 0.78, r=0.125, minor=0.028, mat="sack", turns=2, spacing=0.05)
        objs.append(C.uvsphere("lash_knot", 0.045, (x - 0.12, y - 0.06, 0.81), "sack_dark", segs=6, rings=4))
    if cap:
        # square pyramid cap + turned finial knob
        objs.append(C.cyl("post_cap", 0.155, 0.0, 0.16, (x, y, z_top), "wood_light", sides=4,
                          rot=(0, 0, math.pi / 4.0), bevel=0.0))
        if finial:
            objs.append(C.uvsphere("post_finial", 0.045, (x, y, z_top + 0.17), "gold", segs=6, rings=4,
                                   scale=(1.0, 1.0, 1.15)))


def add_rail(objs, x, y0, y1, z, w=0.14, h=0.14, mat="wood", ends=True, bolts=None):
    """Horizontal rail along Y with beveled edges, rounded end caps and iron bolts."""
    L = abs(y1 - y0)
    yc = (y0 + y1) / 2.0
    objs.append(C.box("rail", (w, L, h), (x, yc, z), mat, bevel=0.022, bevel_segments=1))
    if ends:
        for sy in (-1, 1):
            objs.append(C.uvsphere("rail_end", w * 0.52, (x, yc + sy * L / 2.0, z), "wood_light", segs=6, rings=4,
                                   scale=(1.0, 0.55, 1.0)))
    if bolts:
        for by in bolts:
            for sx in (-1, 1):
                objs.append(C.uvsphere("rail_bolt", 0.028, (x + sx * (w / 2.0 + 0.005), by, z), "iron",
                                       segs=6, rings=3, scale=(0.6, 1.0, 1.0)))


# ===========================================================================
# 1. bridge_fixed: complete plank bridge, origin at deck-top centre
# ===========================================================================

def build_bridge_fixed():
    objs = []
    # --- Stringers under the deck (beveled beams + iron straps) ---
    for sx in (-1, 1):
        objs.append(C.beam_box("stringer", (sx * 0.85, -1.5, -0.19), (sx * 0.85, 1.5, -0.19), 0.18, 0.18, "wood",
                               bevel=0.02))
        for y in (-1.35, 0.0, 1.35):
            objs.append(C.box("stringer_strap", (0.22, 0.07, 0.22), (sx * 0.85, y, -0.19), "iron", bevel=0.012))
    # --- Cross beams under the deck with protruding ends and bolts ---
    for y in (-1.35, 0.0, 1.35):
        objs.append(C.beam_box("cross_beam", (-1.12, y, -0.27), (1.12, y, -0.27), 0.16, 0.16, "wood", bevel=0.02))
        for sx in (-1, 1):
            objs.append(C.box("cross_end", (0.06, 0.20, 0.20), (sx * 1.14, y, -0.27), "wood_light", bevel=0.015))
            objs.append(C.uvsphere("cross_bolt", 0.032, (sx * 1.17, y, -0.27), "iron", segs=6, rings=3,
                                   scale=(0.6, 1.0, 1.0)))
    # --- 8 planks across the span, top at z=0, with nails at both ends ---
    gap = 0.045
    plank = (3.0 - 7 * gap) / 8.0
    for i in range(8):
        yc = -1.5 + plank / 2.0 + i * (plank + gap)
        objs.append(C.box("plank", (2.4, plank, 0.12), (0, yc, -0.06),
                          "wood_light" if i % 2 == 0 else "wood_mid", bevel=0.016))
        for sx in (-1, 1):
            for dy in (-plank * 0.28, plank * 0.28):
                objs.append(C.uvsphere("plank_nail", 0.022, (sx * 1.02, yc + dy, 0.004), "iron", segs=6, rings=3))
    # --- 6 posts (4 corners + 2 mid) ---
    for sx in (-1, 1):
        for y in (-1.35, 0.0, 1.35):
            add_bridge_post(objs, sx * 1.05, y)
    # --- Top and mid rails, outboard of the posts, with bolts ---
    for sx in (-1, 1):
        rx = sx * 1.13
        add_rail(objs, rx, -1.45, 1.45, 0.88, w=0.14, h=0.14, mat="wood", ends=True, bolts=(-1.35, 0.0, 1.35))
        add_rail(objs, rx, -1.45, 1.45, 0.46, w=0.11, h=0.10, mat="wood_light", ends=True, bolts=(-1.35, 0.0, 1.35))
        # diagonal braces at the corner posts
        for sy in (-1, 1):
            objs.append(C.beam_box("brace", (sx * 1.05, sy * 1.35, 0.70), (sx * 1.05, sy * 1.05, 0.02),
                                   0.08, 0.08, "wood_light", bevel=0.012))
            objs.append(C.uvsphere("brace_bolt", 0.026, (sx * 1.13, sy * 1.35, 0.72), "iron", segs=6, rings=3))
        # rope handrail swags between the posts
        rope_swag(objs, (rx, -1.35, 0.97), (rx, 0.0, 0.97), sag=0.10, r=0.022, mat="sack")
        rope_swag(objs, (rx, 0.0, 0.97), (rx, 1.35, 0.97), sag=0.10, r=0.022, mat="sack")
    return [C.join_objs(objs, "bridge_fixed")]


# ===========================================================================
# 2. bridge_broken: two stubs with a 1.0 m gap, broken planks, snapped posts
# ===========================================================================

def build_bridge_broken():
    objs = []
    # --- Stringers under the two stubs (with splintered broken ends) ---
    for sx in (-1, 1):
        objs.append(C.beam_box("stringer_n", (sx * 0.85, 0.30, -0.19), (sx * 0.85, 1.5, -0.19), 0.18, 0.18, "wood",
                               bevel=0.02))
        objs.append(C.beam_box("stringer_s", (sx * 0.85, -1.5, -0.19), (sx * 0.85, -0.70, -0.19), 0.18, 0.18, "wood",
                               bevel=0.02))
        # jagged splinters at the break ends
        objs.append(C.beam_box("stringer_splinter_n", (sx * 0.85, 0.31, -0.19), (sx * 0.85 + 0.03, 0.16, -0.22),
                               0.10, 0.10, "wood_light", bevel=0.0))
        objs.append(C.beam_box("stringer_splinter_s", (sx * 0.85, -0.71, -0.19), (sx * 0.85 - 0.02, -0.56, -0.16),
                               0.09, 0.09, "wood_light", bevel=0.0))
        for y in (-1.35, 1.35):
            objs.append(C.box("stringer_strap", (0.22, 0.07, 0.22), (sx * 0.85, y, -0.19), "iron", bevel=0.012))
    for y in (-1.35, 1.35):
        objs.append(C.beam_box("cross_beam", (-1.12, y, -0.27), (1.12, y, -0.27), 0.16, 0.16, "wood", bevel=0.02))
        for sx in (-1, 1):
            objs.append(C.box("cross_end", (0.06, 0.20, 0.20), (sx * 1.14, y, -0.27), "wood_light", bevel=0.015))
            objs.append(C.uvsphere("cross_bolt", 0.032, (sx * 1.17, y, -0.27), "iron", segs=6, rings=3,
                                   scale=(0.6, 1.0, 1.0)))
    # --- Near (north, +Y) stub planks: 4 planks over 1.2 m ---
    gap = 0.045
    plank = (1.2 - 3 * gap) / 4.0
    for i in range(4):
        yc = 0.30 + plank / 2.0 + i * (plank + gap)
        objs.append(C.box("plank_n", (2.4, plank, 0.12), (0, yc, -0.06),
                          "wood_light" if i % 2 == 0 else "wood_mid", bevel=0.016))
        for sx in (-1, 1):
            objs.append(C.uvsphere("plank_nail", 0.022, (sx * 1.02, yc, 0.004), "iron", segs=6, rings=3))
    # --- Far (south, -Y) stub planks: 3 planks over 0.8 m ---
    plank2 = (0.8 - 2 * gap) / 3.0
    for i in range(3):
        yc = -1.5 + plank2 / 2.0 + i * (plank2 + gap)
        objs.append(C.box("plank_s", (2.4, plank2, 0.12), (0, yc, -0.06),
                          "wood_light" if i % 2 == 0 else "wood_mid", bevel=0.016))
        for sx in (-1, 1):
            objs.append(C.uvsphere("plank_nail", 0.022, (sx * 1.02, yc, 0.004), "iron", segs=6, rings=3))
    # --- Broken planks hanging into the gap (with splintered tips) ---
    objs.append(C.beam_box("broken_plank_a", (-0.95, 0.32, -0.04), (-0.95, -0.12, -0.42), 0.30, 0.10, "wood_light",
                           bevel=0.012))
    objs.append(C.beam_box("broken_plank_a_tip", (-0.95, -0.12, -0.42), (-0.93, -0.26, -0.56), 0.16, 0.06, "wood_mid",
                           bevel=0.0))
    objs.append(C.beam_box("broken_plank_b", (0.55, 0.32, -0.04), (0.60, -0.05, -0.30), 0.28, 0.10, "wood_mid",
                           bevel=0.012))
    objs.append(C.beam_box("broken_plank_b_tip", (0.60, -0.05, -0.30), (0.62, -0.18, -0.40), 0.14, 0.06, "wood_light",
                           bevel=0.0))
    objs.append(C.beam_box("broken_plank_c", (0.20, -0.72, -0.04), (0.25, -0.35, -0.34), 0.30, 0.10, "wood_light",
                           bevel=0.012))
    objs.append(C.beam_box("broken_plank_c_tip", (0.25, -0.35, -0.34), (0.27, -0.22, -0.44), 0.15, 0.06, "wood_mid",
                           bevel=0.0))
    objs.append(C.beam_box("broken_stringer", (0.85, 0.30, -0.19), (0.80, -0.25, -0.72), 0.18, 0.18, "wood",
                           bevel=0.02))
    # --- Posts: 4 corners intact; middle posts snapped ---
    for sx in (-1, 1):
        for y in (-1.35, 1.35):
            add_bridge_post(objs, sx * 1.05, y)
    # left middle post snapped short with jagged splinters
    objs.append(C.box("post_stump", (0.20, 0.20, 0.80), (-1.05, 0.0, -0.15), "wood", bevel=0.03, bevel_segments=1))
    objs.append(C.box("post_iron", (0.225, 0.225, 0.07), (-1.05, 0.0, -0.34), "iron", bevel=0.012))
    objs.append(C.box("post_collar", (0.25, 0.25, 0.06), (-1.05, 0.0, 0.10), "wood_light", bevel=0.015))
    for (dx, dy, h, rot) in ((0.0, 0.0, 0.22, (0.10, 0.05, 0.4)), (0.06, 0.04, 0.14, (0.25, 0.1, 0.9)),
                             (-0.05, -0.03, 0.12, (-0.2, 0.15, 0.2))):
        objs.append(C.cyl("stump_splinter", 0.075, 0.0, h, (-1.05 + dx, dy, 0.25), "wood_light", sides=4,
                          rot=rot, bevel=0.0))
    # right middle post leaning and snapped
    objs.append(C.beam_box("post_leaning", (1.05, 0.0, -0.55), (1.14, 0.08, 0.38), 0.20, 0.20, "wood", bevel=0.03))
    objs.append(C.box("post_iron", (0.225, 0.225, 0.07), (1.06, 0.01, -0.34), "iron", rot=(0, 0.10, 0), bevel=0.012))
    for (dx, dy, h, rot) in ((0.0, 0.0, 0.20, (0.2, 0.3, 0.2)), (0.05, -0.03, 0.13, (0.1, 0.45, 0.6))):
        objs.append(C.cyl("leaning_splinter", 0.07, 0.0, h, (1.14 + dx, 0.08 + dy, 0.38), "wood_light", sides=4,
                          rot=rot, bevel=0.0))
    # --- Rails on the stubs ---
    for sx in (-1, 1):
        rx = sx * 1.13
        add_rail(objs, rx, 0.38, 1.45, 0.88, w=0.14, h=0.14, mat="wood", ends=True, bolts=(1.35,))
        add_rail(objs, rx, 0.38, 1.45, 0.46, w=0.11, h=0.10, mat="wood_light", ends=True, bolts=(1.35,))
        add_rail(objs, rx, -1.45, -0.78, 0.88, w=0.14, h=0.14, mat="wood", ends=True, bolts=(-1.35,))
        add_rail(objs, rx, -1.45, -0.78, 0.46, w=0.11, h=0.10, mat="wood_light", ends=True, bolts=(-1.35,))
        # corner braces
        for sy in (-1, 1):
            objs.append(C.beam_box("brace", (sx * 1.05, sy * 1.35, 0.70), (sx * 1.05, sy * 1.05, 0.02),
                                   0.08, 0.08, "wood_light", bevel=0.012))
    # rope swags on the intact stubs
    for sx in (-1, 1):
        rx = sx * 1.13
        rope_swag(objs, (rx, 0.38, 0.97), (rx, 1.35, 0.97), sag=0.09, r=0.022, mat="sack")
        rope_swag(objs, (rx, -1.35, 0.97), (rx, -0.78, 0.97), sag=0.07, r=0.022, mat="sack")
    # --- Broken rail hanging down on the right, dangling rope on the left ---
    objs.append(C.beam_box("broken_rail", (1.13, 0.36, 0.88), (1.08, -0.22, 0.30), 0.12, 0.12, "wood", bevel=0.015))
    objs.append(C.beam_box("broken_rail_tip", (1.08, -0.22, 0.30), (1.06, -0.34, 0.14), 0.07, 0.06, "wood_light",
                           bevel=0.0))
    N.curved_tube(objs, "dangling_rope", [(-1.13, 0.36, 0.86), (-1.12, 0.24, 0.52), (-1.07, 0.06, 0.22),
                                          (-1.05, 0.0, 0.10)], [0.035, 0.032, 0.030, 0.026], "sack", sides=5)
    objs.append(C.uvsphere("rope_fray", 0.045, (-1.05, 0.0, 0.08), "sack_dark", segs=6, rings=4, scale=(1.0, 1.0, 1.3)))
    return [C.join_objs(objs, "bridge_broken")]


# ===========================================================================
# 3. stepwell: square stepped tank (kalyani), 4.4 x 4.0, height 0.9
# ===========================================================================

def _stone_blocks(objs, x0, x1, y, z0, z1, depth, n, mats=("stone", "stone_light", "stone"), axis="X", seed=0.0):
    """Row of individual stone blocks along X (or Y) at a wall face."""
    L = (x1 - x0) / n
    for k in range(n):
        h = N.hnoise(k + seed, 1.0)
        mat = mats[(k + int(seed)) % len(mats)]
        if axis == "X":
            cx = x0 + (k + 0.5) * L
            objs.append(C.box("wall_block", (L - 0.012, depth, (z1 - z0) - 0.012), (cx, y, (z0 + z1) / 2.0),
                              mat, bevel=0.022))
        else:
            cy = x0 + (k + 0.5) * L
            objs.append(C.box("wall_block", (depth, L - 0.012, (z1 - z0) - 0.012), (y, cy, (z0 + z1) / 2.0),
                              mat, bevel=0.022))


def build_stepwell():
    """Outer 4.4 x 4.0, rim walls 0.72 high with corner posts to 0.90.
    Two step rings descend on all four sides to a central water pool (2.02 x 1.62)."""
    objs = []
    # --- Base course z 0-0.14 ---
    for sy in (-1, 1):
        objs.append(C.box("rim_base_ns", (4.4, 0.25, 0.14), (0, sy * 1.875, 0.07), "stone_dark", bevel=0.025))
    for sx in (-1, 1):
        objs.append(C.box("rim_base_ew", (0.25, 3.5, 0.14), (sx * 2.075, 0, 0.07), "stone_dark", bevel=0.025))
    # --- Rim walls: dark core + two courses of individual stone blocks (z 0.14-0.62) ---
    for sy in (-1, 1):
        objs.append(C.box("rim_core_ns", (4.30, 0.20, 0.48), (0, sy * 1.875, 0.38), "stone_dark", bevel=0.0))
        _stone_blocks(objs, -2.18, 2.18, sy * 1.875, 0.14, 0.38, 0.25, 6, seed=1 + sy)
        _stone_blocks(objs, -2.18, 2.18, sy * 1.875, 0.38, 0.62, 0.25, 6, seed=4 + sy)
    for sx in (-1, 1):
        objs.append(C.box("rim_core_ew", (0.20, 3.40, 0.48), (sx * 2.075, 0, 0.38), "stone_dark", bevel=0.0))
        _stone_blocks(objs, -1.75, 1.75, sx * 2.075, 0.14, 0.38, 0.25, 5, seed=7 + sx, axis="Y")
        _stone_blocks(objs, -1.75, 1.75, sx * 2.075, 0.38, 0.62, 0.25, 5, seed=10 + sx, axis="Y")
    # --- Cap course z 0.62-0.72, overhanging inward by 0.04, with joints ---
    for sy in (-1, 1):
        objs.append(C.box("rim_cap_ns", (4.4, 0.29, 0.10), (0, sy * 1.855, 0.67), "stone_dark", bevel=0.025))
        for jx in (-1.45, -0.72, 0.72, 1.45):
            objs.append(C.box("cap_joint", (0.035, 0.30, 0.012), (jx, sy * 1.855, 0.722), "stone", bevel=0.0))
    for sx in (-1, 1):
        objs.append(C.box("rim_cap_ew", (0.29, 3.5, 0.10), (sx * 2.055, 0, 0.67), "stone_dark", bevel=0.025))
        for jy in (-1.05, 0.0, 1.05):
            objs.append(C.box("cap_joint", (0.30, 0.035, 0.012), (sx * 2.055, jy, 0.722), "stone", bevel=0.0))
    # --- Corner posts to z=0.90 with carved collars, caps and medallions ---
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * 1.95, sy * 1.75
            objs.append(C.box("corner_post", (0.42, 0.42, 0.82), (px, py, 0.41), "stone_dark", bevel=0.03, bevel_segments=1))
            objs.append(C.box("corner_collar", (0.46, 0.46, 0.07), (px, py, 0.30), "stone", bevel=0.02))
            objs.append(C.box("corner_collar2", (0.46, 0.46, 0.07), (px, py, 0.62), "stone", bevel=0.02))
            objs.append(C.box("corner_cap", (0.50, 0.50, 0.08), (px, py, 0.86), "stone", bevel=0.025))
            # turmeric diamond on the front face of the front posts
            if sy < 0:
                d = 0.075
                pts = [(px, py - 0.215, 0.46 - d), (px + d, py - 0.215, 0.46), (px, py - 0.215, 0.46 + d),
                       (px - d, py - 0.215, 0.46)]
                objs.append(C.make_obj("post_diamond", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    # --- Two step rings on all four sides, built from individual slabs ---
    rings = [
        ((1.91, 1.71), (1.46, 1.26), 0.50, "stone", 7, 5),
        ((1.46, 1.26), (1.01, 0.81), 0.28, "stone_light", 6, 3),
    ]
    for (ox, oy), (ix, iy), top, mat, nx, ny in rings:
        # S and N sides: slabs along X
        for sy in (-1, 1):
            yc = sy * (oy + iy) / 2.0
            depth = oy - iy
            L = 2.0 * ox / nx
            for k in range(nx):
                cx = -ox + (k + 0.5) * L
                objs.append(C.box("step_slab", (L - 0.012, depth, top), (cx, yc, top / 2.0), mat, bevel=0.018))
        # W and E sides: slabs along Y (between the S/N slabs)
        for sx in (-1, 1):
            xc = sx * (ox + ix) / 2.0
            width = ox - ix
            L = 2.0 * iy / ny
            for k in range(ny):
                cy = -iy + (k + 0.5) * L
                objs.append(C.box("step_slab", (width, L - 0.012, top), (xc, cy, top / 2.0), mat, bevel=0.018))
        # Dark nosing strips along the inner edges
        objs.append(C.box("nose_s", (2 * ix, 0.07, 0.08), (0, -iy + 0.035, top - 0.04), "stone_dark", bevel=0.012))
        objs.append(C.box("nose_n", (2 * ix, 0.07, 0.08), (0, iy - 0.035, top - 0.04), "stone_dark", bevel=0.012))
        objs.append(C.box("nose_w", (0.07, 2 * iy, 0.08), (-ix + 0.035, 0, top - 0.04), "stone_dark", bevel=0.012))
        objs.append(C.box("nose_e", (0.07, 2 * iy, 0.08), (ix - 0.035, 0, top - 0.04), "stone_dark", bevel=0.012))
    # --- Central water pool + ripples + lotus pads + floating marigolds ---
    objs.append(C.box("water", (2.02, 1.62, 0.04), (0, 0, 0.18), "water", bevel=0.0))
    for (rx, ry, rw, rd) in ((-0.35, 0.15, 0.55, 0.08), (0.30, -0.25, 0.45, 0.07), (0.05, 0.40, 0.35, 0.06),
                             (-0.20, -0.38, 0.40, 0.06)):
        objs.append(C.box("ripple", (rw, rd, 0.012), (rx, ry, 0.203), "water_light", bevel=0.0))
    for (lx, ly, lr) in ((-0.55, -0.30, 0.13), (0.48, 0.34, 0.11), (0.12, -0.42, 0.09)):
        objs.append(C.cyl("lotus_pad", lr, lr, 0.014, (lx, ly, 0.204), "leaf", sides=10, bevel=0.0))
        objs.append(C.uvsphere("lotus_flower", lr * 0.38, (lx + 0.02, ly, 0.225), "marigold", segs=6, rings=4,
                               scale=(1.0, 1.0, 0.8)))
    # --- Carved turmeric diamond on the front rim wall + side diamonds ---
    pts = [(0, -2.005, 0.24), (0.18, -2.005, 0.38), (0, -2.005, 0.52), (-0.18, -2.005, 0.38)]
    objs.append(C.make_obj("rim_diamond", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    objs.append(C.uvsphere("rim_diamond_stud", 0.045, (0, -2.02, 0.38), "gold", segs=6, rings=4, scale=(1.0, 0.5, 1.0)))
    for sx in (-1, 1):
        pts = [(sx * 2.205, 0, 0.24), (sx * 2.205, 0.16, 0.38), (sx * 2.205, 0, 0.52), (sx * 2.205, -0.16, 0.38)]
        objs.append(C.make_obj("rim_diamond_side", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    # --- Small brass diya on the front-left rim cap ---
    dx, dy, dz = -1.05, -1.855, 0.72
    objs.append(C.cyl("diya_base", 0.075, 0.065, 0.025, (dx, dy, dz), "gold", sides=10, bevel=0.008))
    objs.append(C.cyl("diya_bowl", 0.045, 0.085, 0.045, (dx, dy, dz + 0.025), "gold", sides=10, bevel=0.0))
    objs.append(C.uvsphere("diya_flame", 0.035, (dx, dy, dz + 0.10), "turmeric", segs=6, rings=4, scale=(0.8, 0.8, 1.5)))
    # --- Moss patches on the inner step corners near the water ---
    for (mx, my, mz) in ((-0.98, -0.78, 0.283), (0.95, 0.76, 0.283), (-1.42, 1.22, 0.503), (1.40, -1.20, 0.503)):
        objs.append(C.uvsphere("moss", 0.08, (mx, my, mz), "leaf_dark", segs=8, rings=5, scale=(1.3, 1.0, 0.10)))
    return [C.join_objs(objs, "stepwell")]


# ===========================================================================
# 4. fence: post-and-rail fence segment, 2.0 m long
# ===========================================================================

def build_fence():
    objs = []
    # 3 posts with stone bases, pointed caps and rope lashings
    for px in (-0.95, 0.0, 0.95):
        objs.append(C.box("fence_base", (0.24, 0.24, 0.10), (px, 0, 0.05), "stone_dark", bevel=0.025))
        objs.append(C.box("fence_post", (0.14, 0.14, 1.05), (px, 0, 0.525), "wood", bevel=0.022, bevel_segments=1))
        objs.append(C.cyl("fence_cap", 0.115, 0.0, 0.15, (px, 0, 1.05), "wood_light", sides=4,
                          rot=(0, 0, math.pi / 4.0), bevel=0.0))
        objs.append(C.box("fence_collar", (0.18, 0.18, 0.05), (px, 0, 0.18), "wood_light", bevel=0.012))
        for zz in (0.40, 0.78):
            objs.append(C.torus("fence_lash", 0.095, 0.022, (px, -0.02, zz), "sack", major_segs=8, minor_segs=4))
    # 2 horizontal rails on the front (-Y) side of the posts
    for (zz, mat) in ((0.78, "wood_light"), (0.40, "wood_mid")):
        objs.append(C.beam_box("fence_rail", (-1.02, -0.085, zz), (1.02, -0.085, zz), 0.065, 0.11, mat, bevel=0.015))
        for px in (-0.95, 0.0, 0.95):
            for dz in (-0.025, 0.025):
                objs.append(C.uvsphere("fence_nail", 0.022, (px, -0.122, zz + dz), "iron", segs=6, rings=3,
                                       scale=(1.0, 0.6, 1.0)))
    # diagonal brace between the middle and right post
    objs.append(C.beam_box("fence_brace", (-0.95, -0.085, 0.42), (0.0, -0.085, 0.76), 0.055, 0.075, "wood", bevel=0.012))
    # a few grass blades at the base
    for k in range(6):
        a = k * 1.1 + 0.4
        base = Vector((-0.55 + 0.22 * k, 0.10 + 0.04 * math.sin(a), 0.0))
        tip = base + Vector((math.cos(a) * 0.08, 0.05, 0.20 + 0.06 * math.sin(k)))
        N.leaf_card(objs, "fence_grass", base, tip, 0.045, "leaf" if k % 2 == 0 else "leaf_light",
                    normal_hint=(0, 0, 1), fold=0.01)
    return [C.join_objs(objs, "fence")]


# ===========================================================================
# 5. pots: cluster of terracotta pots (water pot, tulsi pot, lidded pot)
# ===========================================================================

def _pot_loft(objs, name, x, y, z, specs, mat, sides=12, cap_start=True, cap_end=False):
    rings = [C.ellipse_ring(x, y, z + zz, rx, ry, n=sides) for (zz, rx, ry) in specs]
    objs.append(C.loft(name, rings, mat, cap_start=cap_start, cap_end=cap_end))


def build_pots():
    objs = []
    # --- Big round water pot (matka) at the back-left ---
    px, py = -0.24, 0.04
    specs = [(0.0, 0.13, 0.13), (0.06, 0.20, 0.20), (0.15, 0.25, 0.25), (0.25, 0.275, 0.275),
             (0.34, 0.265, 0.265), (0.42, 0.22, 0.22), (0.49, 0.15, 0.15), (0.54, 0.14, 0.14),
             (0.58, 0.17, 0.17), (0.61, 0.185, 0.185)]
    _pot_loft(objs, "pot_body", px, py, 0.0, specs, "terracotta", sides=14)
    objs.append(C.torus("pot_band", 0.272, 0.020, (px, py, 0.29), "turmeric", major_segs=14, minor_segs=4))
    objs.append(C.torus("pot_band2", 0.225, 0.016, (px, py, 0.42), "terracotta_dark", major_segs=14, minor_segs=4))
    objs.append(C.torus("pot_rim", 0.185, 0.024, (px, py, 0.61), "terracotta_dark", major_segs=14, minor_segs=4))
    objs.append(C.cyl("pot_water", 0.155, 0.155, 0.02, (px, py, 0.585), "water", sides=14, bevel=0.0))
    objs.append(C.uvsphere("pot_glint", 0.06, (px - 0.05, py - 0.05, 0.607), "water_light", segs=8, rings=4,
                           scale=(1.3, 0.8, 0.15)))
    # painted turmeric dots around the shoulder
    for k in range(6):
        a = k * TAU / 6.0 + 0.3
        objs.append(C.uvsphere("pot_dot", 0.028, (px + math.cos(a) * 0.262, py + math.sin(a) * 0.262, 0.34),
                               "gold", segs=6, rings=3, scale=(1.0, 1.0, 0.6)))
    # --- Medium tulsi pot at the front-right with a leafy plant ---
    tx, ty = 0.30, -0.10
    specs2 = [(0.0, 0.10, 0.10), (0.05, 0.15, 0.15), (0.12, 0.19, 0.19), (0.20, 0.20, 0.20),
              (0.28, 0.17, 0.17), (0.34, 0.13, 0.13), (0.38, 0.15, 0.15), (0.41, 0.165, 0.165)]
    _pot_loft(objs, "tulsi_pot", tx, ty, 0.0, specs2, "terracotta", sides=12)
    objs.append(C.torus("tulsi_band", 0.198, 0.016, (tx, ty, 0.20), "turmeric", major_segs=12, minor_segs=4))
    objs.append(C.torus("tulsi_rim", 0.165, 0.020, (tx, ty, 0.41), "terracotta_dark", major_segs=12, minor_segs=4))
    objs.append(C.cyl("tulsi_soil", 0.14, 0.14, 0.02, (tx, ty, 0.40), "sack_dark", sides=12, bevel=0.0))
    # tulsi stems + leaves
    for s in range(3):
        a = s * TAU / 3.0 + 0.4
        ca, sa = math.cos(a), math.sin(a)
        p0 = Vector((tx + ca * 0.03, ty + sa * 0.03, 0.41))
        p1 = Vector((tx + ca * 0.10, ty + sa * 0.10, 0.62 + 0.04 * s))
        N.curved_tube(objs, "tulsi_stem", [p0, p0.lerp(p1, 0.5) + Vector((0, 0, 0.02)), p1], [0.016, 0.013, 0.008],
                      "leaf_dark", sides=5)
        for j in range(4):
            t = 0.35 + 0.65 * j / 3.0
            base = p0.lerp(p1, t)
            ang = a + j * 2.2
            tip = base + Vector((math.cos(ang) * 0.14, math.sin(ang) * 0.14, 0.08))
            N.leaf_card(objs, "tulsi_leaf", base, tip, 0.075, ("leaf", "leaf_light", "leaf_dark")[(s + j) % 3],
                        normal_hint=(0, 0, 1), fold=0.02)
    # --- Small lidded pot at the front-left ---
    sx, sy = 0.08, 0.26
    specs3 = [(0.0, 0.08, 0.08), (0.04, 0.12, 0.12), (0.10, 0.145, 0.145), (0.17, 0.14, 0.14),
              (0.23, 0.105, 0.105), (0.26, 0.115, 0.115)]
    _pot_loft(objs, "small_pot", sx, sy, 0.0, specs3, "terracotta_dark", sides=10)
    objs.append(C.torus("small_band", 0.142, 0.014, (sx, sy, 0.12), "turmeric", major_segs=10, minor_segs=4))
    objs.append(C.cyl("small_lid", 0.125, 0.06, 0.05, (sx, sy, 0.26), "terracotta", sides=10, bevel=0.012))
    objs.append(C.uvsphere("small_knob", 0.035, (sx, sy, 0.325), "gold", segs=8, rings=4, scale=(1.0, 1.0, 0.8)))
    return [C.join_objs(objs, "pots")]


# ===========================================================================
# 6. haystack: layered conical straw stack with rope bands and a pitchfork
# ===========================================================================

def _hay_tier(objs, name, z0, z1, r0, r1, mat, n=14, rings=5, ragged=0.06, seed=0.0):
    """Conical straw tier with a ragged lower edge."""
    rr = []
    for k in range(rings):
        t = k / (rings - 1.0)
        z = z0 + (z1 - z0) * t
        r = r0 + (r1 - r0) * t
        def mod(a, _t=t, _k=k):
            return 1.0 + (ragged * (0.5 + 0.5 * math.sin(a * 7.0 + seed + _k * 0.7)) if _k == 0 else 0.0)
        rr.append(C.ellipse_ring(0, 0, z, r, r, n=n, mod=mod))
    objs.append(C.loft(name, rr, mat, cap_start=True, cap_end=True))


def build_haystack():
    objs = []
    # --- Three overlapping straw tiers ---
    _hay_tier(objs, "hay_low", 0.0, 0.78, 0.90, 0.62, "gold", n=16, rings=5, ragged=0.07, seed=0.5)
    _hay_tier(objs, "hay_mid", 0.55, 1.28, 0.74, 0.42, "turmeric", n=14, rings=5, ragged=0.06, seed=2.1)
    _hay_tier(objs, "hay_top", 1.05, 1.80, 0.52, 0.03, "gold", n=14, rings=5, ragged=0.05, seed=4.3)
    # top tuft: small straw knot with a fan of straw tips
    objs.append(C.uvsphere("hay_tuft", 0.065, (0, 0, 1.80), "turmeric", segs=8, rings=5, scale=(1.0, 1.0, 1.2)))
    for k in range(7):
        a = k * TAU / 7.0 + 0.3
        base = Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, 1.82))
        tip = base + Vector((math.cos(a) * 0.13, math.sin(a) * 0.13, 0.12 + 0.04 * math.sin(k * 1.7)))
        N.leaf_card(objs, "tuft_straw", base, tip, 0.055, "gold" if k % 2 == 0 else "turmeric",
                    normal_hint=(0, 0, 1), fold=0.012)
    # --- Loose straw strands sticking out of the tiers ---
    for k in range(44):
        h1, h2, h3 = N.hnoise(k, 1.0), N.hnoise(k, 2.0), N.hnoise(k, 3.0)
        tier = k % 3
        if tier == 0:
            z, r = 0.10 + 0.55 * h1, 0.88 - 0.24 * h1
        elif tier == 1:
            z, r = 0.62 + 0.55 * h1, 0.72 - 0.28 * h1
        else:
            z, r = 1.12 + 0.55 * h1, 0.50 - 0.36 * h1
        a = k * 2.399
        ca, sa = math.cos(a), math.sin(a)
        base = Vector((ca * r * 0.96, sa * r * 0.96, z))
        tip = base + Vector((ca * (0.18 + 0.12 * h2), sa * (0.18 + 0.12 * h2), -0.12 - 0.12 * h3))
        N.leaf_card(objs, "straw", base, tip, 0.06, ("gold", "turmeric", "sack")[k % 3],
                    normal_hint=(0, 0, 1), fold=0.014)
    # --- Rope bands around the stack with knots ---
    objs.append(C.torus("hay_rope", 0.735, 0.028, (0, 0, 0.58), "sack", major_segs=16, minor_segs=4))
    objs.append(C.torus("hay_rope2", 0.535, 0.026, (0, 0, 1.06), "sack_dark", major_segs=14, minor_segs=4))
    objs.append(C.uvsphere("hay_knot", 0.05, (0.0, -0.75, 0.58), "sack_dark", segs=6, rings=4, scale=(1.2, 0.8, 1.0)))
    # --- Wooden pitchfork leaning against the side of the stack ---
    p0 = Vector((0.88, -0.80, 0.03))
    p1 = Vector((0.58, -0.52, 1.36))
    objs.append(C.capsule("fork_handle", p0, p1, 0.030, 0.026, "wood", sides=8, cap_rings=2, body_rings=2))
    axis = (p1 - p0).normalized()
    side = Vector((-axis.y, axis.x, 0.0)).normalized()
    head = p1 + axis * 0.02
    objs.append(C.beam_box("fork_head", tuple(head - side * 0.13), tuple(head + side * 0.13), 0.05, 0.05, "wood_light",
                           bevel=0.01))
    for k in (-1, 0, 1):
        t0 = head + side * (k * 0.12)
        t1 = t0 + axis * 0.24
        objs.append(C.beam_cyl("fork_tine", tuple(t0), tuple(t1), 0.022, 0.008, "wood_light", sides=5))
    # --- Loose straw on the ground around the base ---
    for k in range(10):
        a = k * 0.63 + 0.2
        rr = 0.92 + 0.10 * N.hnoise(k, 4.0)
        base = Vector((math.cos(a) * rr, math.sin(a) * rr, 0.02))
        tip = base + Vector((math.cos(a + 0.5) * 0.28, math.sin(a + 0.5) * 0.28, 0.03))
        N.leaf_card(objs, "ground_straw", base, tip, 0.05, "gold" if k % 2 == 0 else "turmeric",
                    normal_hint=(0, 0, 1), fold=0.01)
    return [C.join_objs(objs, "haystack")]


# ===========================================================================
# 7. market_stall: four posts, striped awning, table with goods
# ===========================================================================

def _awning_strip(objs, xc, width, y0, y1, z_back, z_front, mat, sag=0.05, cols=3, rows=4):
    """Sloping cloth awning strip with a soft sag and scalloped front edge."""
    verts = []
    for j in range(rows):
        t = j / (rows - 1.0)
        y = y0 + (y1 - y0) * t
        z = z_back + (z_front - z_back) * t - sag * math.sin(t * math.pi)
        for i in range(cols):
            u = i / (cols - 1.0) * 2.0 - 1.0
            x = xc + u * width / 2.0
            zz = z + 0.025 * math.sin(u * math.pi * 2.0) * t
            verts.append((x, y, zz))
    faces = []
    for j in range(rows - 1):
        for i in range(cols - 1):
            a = j * cols + i
            faces.append((a, a + 1, a + cols + 1, a + cols))
    objs.append(C.make_obj("awning", verts, faces, mat, recalc=False, flat=True))
    # scalloped valance hanging from the front edge
    for i in range(cols - 1):
        u0 = i / (cols - 1.0) * 2.0 - 1.0
        u1 = (i + 1) / (cols - 1.0) * 2.0 - 1.0
        x0, x1 = xc + u0 * width / 2.0, xc + u1 * width / 2.0
        xm = (x0 + x1) / 2.0
        zf = z_front - 0.02
        v = [(x0, y1, zf), (x1, y1, zf), (xm, y1, zf - 0.15)]
        objs.append(C.make_obj("valance", v, [(0, 1, 2)], mat, recalc=False, flat=True))


def build_market_stall():
    objs = []
    # --- 4 posts with stone bases and rope lashings ---
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * 1.0, sy * 0.72
            objs.append(C.box("stall_base", (0.20, 0.20, 0.10), (px, py, 0.05), "stone_dark", bevel=0.0))
            objs.append(C.box("stall_post", (0.10, 0.10, 2.02), (px, py, 1.01), "wood", bevel=0.018))
            objs.append(C.box("stall_collar", (0.14, 0.14, 0.05), (px, py, 0.16), "wood_light", bevel=0.0))
            objs.append(C.torus("stall_lash", 0.075, 0.022, (px, py, 1.92), "sack", major_segs=6, minor_segs=3))
    # --- Bamboo frame under the awning (follows the slope) ---
    objs.append(C.beam_cyl("stall_beam_x", (-1.06, -0.72, 1.96), (1.06, -0.72, 1.96), 0.035, 0.035, "wood_light", sides=6))
    objs.append(C.beam_cyl("stall_beam_x", (-1.06, 0.72, 2.20), (1.06, 0.72, 2.20), 0.035, 0.035, "wood_light", sides=6))
    for sx in (-1, 1):
        objs.append(C.beam_cyl("stall_beam_y", (sx * 1.0, -0.80, 1.96), (sx * 1.0, 0.80, 2.20), 0.032, 0.032, "wood_light",
                               sides=6))
    # --- Striped awning: 5 strips alternating terracotta / turmeric, sloping to the front (-Y) ---
    n_strips = 5
    sw = 2.30 / n_strips
    for k in range(n_strips):
        xc = -1.15 + (k + 0.5) * sw
        mat = "terracotta" if k % 2 == 0 else "turmeric"
        _awning_strip(objs, xc, sw + 0.015, 0.86, -0.86, 2.30, 2.02, mat, sag=0.05)
    # --- Table with cloth drape ---
    objs.append(C.box("stall_table", (1.90, 1.20, 0.08), (0, 0, 0.80), "wood_light", bevel=0.02))
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs.append(C.box("stall_leg", (0.08, 0.08, 0.76), (sx * 0.86, sy * 0.50, 0.38), "wood", bevel=0.0))
    # front cloth drape with folds
    cols, rows = 7, 3
    verts = []
    for j in range(rows):
        t = j / (rows - 1.0)
        z = 0.80 - 0.46 * t
        for i in range(cols):
            u = i / (cols - 1.0) * 2.0 - 1.0
            x = u * 0.95
            y = -0.63 - 0.035 * math.sin(u * math.pi * 3.0) * (0.4 + 0.6 * t)
            verts.append((x, y, z + (0.02 * math.sin(u * 5.0) if j == rows - 1 else 0.0)))
    faces = []
    for j in range(rows - 1):
        for i in range(cols - 1):
            a = j * cols + i
            faces.append((a, a + 1, a + cols + 1, a + cols))
    objs.append(C.make_obj("table_cloth", verts, faces, "indigo", recalc=False, flat=True))
    # turmeric border along the cloth hem
    for i in range(cols - 1):
        a = (rows - 1) * cols + i
        b = a + 1
        pa, pb = verts[a], verts[b]
        objs.append(C.make_obj("cloth_border", [(pa[0], pa[1] - 0.01, pa[2]), (pb[0], pb[1] - 0.01, pb[2]),
                                                (pb[0], pb[1] - 0.01, pb[2] + 0.07), (pa[0], pa[1] - 0.01, pa[2] + 0.07)],
                               [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    # --- Goods on the table ---
    # 2 woven baskets with grain mounds
    for (bx, by, br, gm) in ((-0.52, 0.12, 0.24, "turmeric"), (0.02, 0.20, 0.20, "gold")):
        specs = [(0.0, br * 0.72), (0.06, br * 0.92), (0.14, br), (0.20, br * 0.94), (0.22, br * 1.04)]
        rings = [C.ellipse_ring(bx, by, 0.84 + z, r, r, n=10) for (z, r) in specs]
        objs.append(C.loft("basket", rings, "sack_dark", cap_start=True, cap_end=False))
        objs.append(C.torus("basket_rim", br * 1.02, 0.022, (bx, by, 1.06), "wood_light", major_segs=8, minor_segs=3))
        objs.append(C.uvsphere("basket_grain", br * 0.88, (bx, by, 1.04), gm, segs=8, rings=4, scale=(1.0, 1.0, 0.42)))
        objs.append(C.uvsphere("basket_grain_top", br * 0.45, (bx + 0.02, by - 0.02, 1.10), "gold" if gm != "gold" else "turmeric",
                               segs=6, rings=3, scale=(1.0, 1.0, 0.5)))
    # fruit pile (mangoes) on a leaf plate
    for k, (fx, fy, fz, mat) in enumerate(((0.42, 0.14, 0.90, "turmeric"), (0.54, 0.20, 0.90, "gold"),
                                           (0.48, 0.02, 0.90, "turmeric"), (0.62, 0.08, 0.90, "leaf_light"),
                                           (0.50, 0.12, 0.99, "gold"), (0.38, 0.24, 0.90, "gold"))):
        objs.append(C.uvsphere("mango", 0.075, (fx, fy, fz), mat, segs=6, rings=4, scale=(1.15, 0.9, 0.85),
                               rot=(0.2 * k, 0.1 * k, k * 0.7)))
    objs.append(C.cyl("fruit_plate", 0.26, 0.24, 0.025, (0.50, 0.14, 0.845), "leaf", sides=10, bevel=0.0))
    # 3 small spice pots with mounds
    for (px, py, pr, pm, mm) in ((0.78, -0.22, 0.10, "terracotta", "turmeric"), (0.52, -0.30, 0.085, "terracotta_dark", "red"),
                                 (0.28, -0.28, 0.075, "terracotta", "gold")):
        objs.append(C.cyl("spice_pot", pr * 0.72, pr, 0.13, (px, py, 0.84), pm, sides=8, bevel=0.0))
        objs.append(C.torus("spice_rim", pr * 0.98, 0.014, (px, py, 0.97), "terracotta_dark", major_segs=6, minor_segs=3))
        objs.append(C.uvsphere("spice_mound", pr * 0.85, (px, py, 0.97), mm, segs=6, rings=4, scale=(1.0, 1.0, 0.5)))
    # --- Hanging brass weighing scale from the front frame ---
    scx, scy = 0.72, -0.74
    objs.append(C.beam_cyl("scale_chain", (scx, scy, 1.97), (scx, scy, 1.62), 0.018, 0.018, "gold", sides=5))
    objs.append(C.beam_box("scale_beam", (scx - 0.26, scy, 1.63), (scx + 0.26, scy, 1.59), 0.04, 0.04, "gold", bevel=0.008))
    for (px, bz, pz) in ((scx - 0.26, 1.63, 1.36), (scx + 0.26, 1.59, 1.33)):
        objs.append(C.cyl("scale_pan", 0.06, 0.12, 0.05, (px, scy, pz), "gold", sides=8, bevel=0.0))
        for k in range(3):
            a = k * TAU / 3.0 + 0.4
            objs.append(C.beam_cyl("scale_cord", (px, scy, bz), (px + math.cos(a) * 0.10, scy + math.sin(a) * 0.10, pz + 0.05),
                                   0.010, 0.010, "sack_dark", sides=4))
    # --- Marigold garland swag across the front valance ---
    C.add_garland(objs, (-0.95, -0.88, 2.00), (0.95, -0.88, 2.00), sag=0.18, leaves=10, flowers=3,
                  leaf_size=0.08, flower_r=0.05)
    # --- Sacks under the table ---
    for (sx, sy, ss, mat) in ((-0.55, 0.05, 0.62, "sack"), (0.05, 0.10, 0.58, "sack_dark"), (0.55, 0.02, 0.60, "sack")):
        specs = [(0.0, 0.27, 0.23), (0.14, 0.34, 0.29), (0.34, 0.35, 0.30), (0.52, 0.24, 0.20),
                 (0.64, 0.125, 0.11)]
        rings = [C.ellipse_ring(sx, sy, 0.0 + zz * ss, rx * ss, ry * ss, n=8) for (zz, rx, ry) in specs]
        objs.append(C.loft("under_sack", rings, mat, cap_start=True, cap_end=True))
        objs.append(C.torus("under_sack_tie", 0.135 * ss, 0.024 * ss, (sx, sy, 0.64 * ss), "sack_dark",
                            major_segs=6, minor_segs=3))
    return [C.join_objs(objs, "market_stall")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("bridge_fixed", build_bridge_fixed, "water"),
    ("bridge_broken", build_bridge_broken, "water"),
    ("stepwell", build_stepwell, "earth"),
    ("fence", build_fence, "earth"),
    ("pots", build_pots, "earth"),
    ("haystack", build_haystack, "earth"),
    ("market_stall", build_market_stall, "earth"),
]

LIMITS = {"bridge_fixed": 15000, "bridge_broken": 15000, "stepwell": 15000,
          "fence": 2500, "pots": 2500, "haystack": 2500, "market_stall": 2500}


def build_all(only=None, render=True):
    stats = {}
    for name, builder, ground in MODELS:
        if only and name not in only:
            continue
        C.reset_scene()
        roots = builder()
        meshes = [r for r in roots if r.type == "MESH"]
        tris = sum(C.tri_count(m) for m in meshes)
        lo, hi = C.bounds(meshes)
        glo, ghi = C.godot_bounds(meshes)
        stats[name] = {
            "tris": tris, "limit": LIMITS.get(name),
            "blender_min": [round(v, 3) for v in lo], "blender_max": [round(v, 3) for v in hi],
            "godot_min": [round(v, 3) for v in glo], "godot_max": [round(v, 3) for v in ghi],
            "objects": [m.name for m in meshes],
        }
        path = C.export_glb(name, roots, vc_variation=0.11, vc_tint=0.03)
        print("MODEL %-14s tris=%5d limit=%s  size=%.2f x %.2f x %.2f  -> %s" % (
            name, tris, LIMITS.get(name), hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], path))
        if render:
            C.render_previews(name, roots, ground=ground)
    return stats


def build_library_blend():
    C.reset_scene()
    cols = 4
    dx, dy = 5.0, 5.0
    for idx, (name, builder, ground) in enumerate(MODELS):
        roots = builder()
        col = idx % cols
        row = idx // cols
        for r in roots:
            r.location = (col * dx, -row * dy, 0.0)
    C._plane_obj("LibraryGround", 80, 80, (7, -4, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 26.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 50.0
    cam.location = (7.0 + 0.579 * D, -4.0 - 0.579 * D, 1.0 + 0.574 * D)
    cam.rotation_euler = (math.radians(55), 0, math.radians(45))
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    world = bpy.data.worlds.get("PreviewWorld") or bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = C.hex_to_linear_rgba(C.PREVIEW_SKY)
    bg.inputs[1].default_value = 0.55
    bpy.context.scene.world = world
    bpy.context.scene.render.engine = "BLENDER_EEVEE"
    C.save_blend(os.path.join(C.BLENDER_DIR, "village_props.blend"))


def main():
    argv = sys.argv
    only = None
    if "--" in argv:
        args = argv[argv.index("--") + 1:]
        for i, a in enumerate(args):
            if a == "--only" and i + 1 < len(args):
                only = set(args[i + 1].split(","))
    C.purge_all()
    stats = build_all(only=only, render=True)
    import json
    stats_path = os.path.join(C.BLENDER_DIR, "stats_village_props.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE village_props:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
