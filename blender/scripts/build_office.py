"""Build the high-detail Level 1 records-office models: office, map_table, scroll_shelf, old_map.

Run:  blender --background --factory-startup --python blender/scripts/build_office.py
      (optional) -- --only office,map_table

Same names, footprints, origins, facing and colours as before.
Curved roof tiles in rows, carved pillars, brass studs/rings, window bars, cracked plaster
showing brick, mango-leaf garland, palm-leaf scrolls with ties, wax seal, hanging cloth map.
Smooth shading, bevels and vertex colours. office limit 15,000; the three props 2,500 each.
"""

import bpy
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
import build_houses as H
from mathutils import Vector

TAU = math.pi * 2.0


# ===========================================================================
# Helpers
# ===========================================================================

def add_scroll_hd(objs, center, length=0.65, radius=0.08, mat="sack", tie="wood",
                  axis="X", tie_pos=0.0, sides=6, end_mat="sack_dark", ties=1):
    """Palm-leaf scroll: cylinder body, lighter end discs, tie bands."""
    cx, cy, cz = center
    if axis == "X":
        rot = (0, math.pi / 2.0, 0)
        objs.append(C.cyl("scroll", radius, radius, length, (cx - length / 2.0, cy, cz), mat,
                          sides=sides, rot=rot, bevel=0.0))
        objs.append(C.cyl("scroll_end", radius * 0.80, radius * 0.80, 0.025,
                          (cx - length / 2.0 - 0.02, cy, cz), end_mat, sides=sides, rot=rot, bevel=0.0))
        objs.append(C.cyl("scroll_end", radius * 0.80, radius * 0.80, 0.025,
                          (cx + length / 2.0 - 0.005, cy, cz), end_mat, sides=sides, rot=rot, bevel=0.0))
        if tie:
            for k in range(ties):
                tp = tie_pos if ties == 1 else (-length * 0.26 + k * length * 0.52)
                objs.append(C.cyl("scroll_tie", radius * 1.13, radius * 1.13, 0.055,
                                  (cx + tp - 0.0275, cy, cz), tie, sides=sides, rot=rot,
                                  cap_bottom=False, cap_top=False))
    else:
        rot = (math.pi / 2.0, 0, 0)
        objs.append(C.cyl("scroll", radius, radius, length, (cx, cy + length / 2.0, cz), mat,
                          sides=sides, rot=rot, bevel=0.0))
        objs.append(C.cyl("scroll_end", radius * 0.80, radius * 0.80, 0.025,
                          (cx, cy + length / 2.0 - 0.005, cz), end_mat, sides=sides, rot=rot, bevel=0.0))
        objs.append(C.cyl("scroll_end", radius * 0.80, radius * 0.80, 0.025,
                          (cx, cy - length / 2.0 + 0.02, cz), end_mat, sides=sides, rot=rot, bevel=0.0))
        if tie:
            for k in range(ties):
                tp = tie_pos if ties == 1 else (-length * 0.26 + k * length * 0.52)
                objs.append(C.cyl("scroll_tie", radius * 1.13, radius * 1.13, 0.055,
                                  (cx, cy + tp + 0.0275, cz), tie, sides=sides, rot=rot,
                                  cap_bottom=False, cap_top=False))


def flat_xz(name, pts_xz, y, mat):
    """Flat polygon in the XZ plane facing -Y (double-sided material)."""
    v = [(x, y, z) for x, z in pts_xz]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def flat_xy(name, pts_xy, z, mat):
    """Flat polygon in the XY plane facing +Z (double-sided material)."""
    v = [(x, y, z) for x, y in pts_xy]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def strip_xy(name, pts, width, z, mat):
    """Flat ribbon along a 2D polyline in the XY plane at height z."""
    objs = []
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        dx, dy = x1 - x0, y1 - y0
        L = math.hypot(dx, dy)
        if L < 1e-6:
            continue
        nx, ny = -dy / L * width / 2.0, dx / L * width / 2.0
        quad = [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]
        objs.append(flat_xy(name, quad, z, mat))
    return objs


def crack_yz(objs, pts, x, width, mat="wood"):
    """Thin crack polygon in the YZ plane at x (facing +X)."""
    for i in range(len(pts) - 1):
        (y0, z0), (y1, z1) = pts[i], pts[i + 1]
        dy, dz = y1 - y0, z1 - z0
        L = math.hypot(dy, dz)
        if L < 1e-6:
            continue
        ny, nz = -dz / L * width / 2.0, dy / L * width / 2.0
        v = [(x, y0 + ny, z0 + nz), (x, y1 + ny, z1 + nz), (x, y1 - ny, z1 - nz), (x, y0 - ny, z0 - nz)]
        objs.append(C.make_obj("crack", v, [(0, 1, 2, 3)], mat, recalc=False, flat=True))


def add_turned_leg(objs, x, y, z0, z1, mat="wood", light_mat="wood_light", r=0.075, sides=10):
    """Lathe-turned table leg with base, rings and capital."""
    h = z1 - z0
    specs = [(0.0, r * 1.10), (0.07, r * 1.18), (0.16, r * 0.88), (0.34, r * 0.95),
             (0.46, r * 0.78), (0.74, r * 0.86), (1.0, r * 1.10)]
    rings = [C.ellipse_ring(x, y, z0 + t * h, rr, rr, n=sides) for (t, rr) in specs]
    objs.append(C.loft("leg", rings, mat, cap_start=True, cap_end=True))
    objs.append(C.torus("leg_ring", r * 0.86, 0.022, (x, y, z0 + 0.34 * h), light_mat, major_segs=8, minor_segs=3))


# ===========================================================================
# 1. office: open-fronted records office with scroll shelves, low desk and lamp
# ===========================================================================

def build_office():
    objs = []
    # --- Plinth 7.0 x 2.8 with base course, top lip, stone joints and step ---
    objs.append(C.box("plinth", (7.0, 2.8, 0.25), (0, 0, 0.125), "stone", bevel=0.03, bevel_segments=1))
    objs.append(C.box("plinth_base", (7.08, 2.88, 0.10), (0, 0, 0.05), "stone_dark", bevel=0.02))
    objs.append(C.box("plinth_lip", (7.04, 2.84, 0.06), (0, 0, 0.225), "stone_light", bevel=0.015))
    for jx in (-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0):
        objs.append(C.box("plinth_joint", (0.045, 0.025, 0.17), (jx, -1.405, 0.125), "stone_dark", bevel=0.0))
    objs.append(C.box("step", (2.6, 0.25, 0.12), (0, -1.525, 0.06), "stone_dark", bevel=0.025))
    objs.append(C.box("step_nose", (2.6, 0.05, 0.035), (0, -1.645, 0.105), "stone_light", bevel=0.01))
    for sx in (-1, 1):
        objs.append(C.box("step_cheek", (0.22, 0.30, 0.16), (sx * 1.42, -1.51, 0.08), "stone", bevel=0.02))
    # --- Floor: terracotta tile grid (flat quads over a beveled base) ---
    objs.append(C.box("floor_base", (6.9, 2.7, 0.03), (0, 0, 0.265), "terracotta_dark", bevel=0.01))
    nx, ny = 8, 4
    x0, x1, y0, y1 = -3.30, 3.30, -1.25, 1.15
    tw, td = (x1 - x0) / nx, (y1 - y0) / ny
    for i in range(nx):
        for j in range(ny):
            cx = x0 + (i + 0.5) * tw
            cy = y0 + (j + 0.5) * td
            mat = "terracotta_light" if (i + j) % 2 == 0 else "terracotta"
            objs.append(flat_xy("floor_tile", [(cx - tw / 2 + 0.015, cy - td / 2 + 0.015),
                                               (cx + tw / 2 - 0.015, cy - td / 2 + 0.015),
                                               (cx + tw / 2 - 0.015, cy + td / 2 - 0.015),
                                               (cx - tw / 2 + 0.015, cy + td / 2 - 0.015)], 0.283, mat))
    # --- Walls: back + two sides, open front ---
    objs.append(C.box("back_wall", (7.0, 0.20, 4.05), (0, 1.30, 2.275), "limewash", bevel=0.02))
    for sx in (-1, 1):
        objs.append(C.box("side_wall", (0.20, 2.8, 4.05), (sx * 3.40, 0, 2.275), "limewash", bevel=0.02))
        # turmeric dado band + top cornice on the outer side faces
        objs.append(C.box("side_dado", (0.04, 2.8, 0.24), (sx * 3.505, 0, 0.62), "turmeric", bevel=0.012))
        objs.append(C.box("side_cornice", (0.07, 2.86, 0.16), (sx * 3.51, 0, 4.20), "wood", bevel=0.015))
        # dark wood corner posts front and back
        for sy in (-1, 1):
            objs.append(C.box("corner_post", (0.24, 0.10, 4.05), (sx * 3.42, sy * 1.42, 2.275), "wood",
                              bevel=0.02, bevel_segments=1))
    # interior dado band on the back wall
    objs.append(C.box("back_dado", (6.9, 0.03, 0.24), (0, 1.19, 0.62), "turmeric", bevel=0.01))
    # --- Gables ---
    H.add_gable_wall(objs, 3.5, -1.7, 1.7, 4.3, 5.7, 0.20, "limewash")
    H.add_gable_wall(objs, -3.5, -1.7, 1.7, 4.3, 5.7, 0.20, "limewash")
    # --- Four carved front pillars ---
    for px in (-3.3, -1.1, 1.1, 3.3):
        C.add_carved_pillar(objs, px, -1.25, 0.25, 4.34, mat="wood", light_mat="wood_light",
                            base_mat="stone_dark", sides=8)
    # --- Front beam with turmeric band, brass studs and carved brackets ---
    objs.append(C.box("front_beam", (7.0, 0.24, 0.24), (0, -1.25, 4.46), "wood", bevel=0.025, bevel_segments=1))
    objs.append(C.box("beam_band", (7.0, 0.025, 0.075), (0, -1.375, 4.46), "turmeric", bevel=0.008))
    for bx in (-2.75, -2.2, -1.65, -0.55, 0.0, 0.55, 1.65, 2.2, 2.75):
        objs.append(C.uvsphere("beam_stud", 0.032, (bx, -1.385, 4.46), "gold", segs=6, rings=3, scale=(1.0, 0.55, 1.0)))
    # --- Roof: curved-tile gable roof 7.6 x 3.4, eave 4.3, ridge 5.7 ---
    C.add_tiled_gable_roof(objs, 3.8, -1.7, 1.7, 4.3, 5.7, rows=5, cols=7, rafters=3,
                           finials=True, finial_scale=0.9)
    # --- Right side window + gable vent (camera side) ---
    H.add_window_hd(objs, 3.50, 0.15, 1.95, w=0.90, h=1.10, frame_mat="limewash", shutter_mat="indigo", side=True)
    H.add_gable_vent_hd(objs, 3.5, 0.0, 4.85, r=0.22)
    # --- Cracked plaster showing brick (right side wall + interior back wall) ---
    C.add_brick_patch(objs, (3.505, -0.95, 0.82), 0.62, 0.92, facing="+X", plaster_mat="limewash",
                      seed=4, cols=2, courses=3)
    C.add_brick_patch(objs, (2.05, 1.195, 2.30), 0.72, 0.70, facing="-Y", plaster_mat="limewash",
                      seed=6, cols=2, courses=2)
    crack_yz(objs, [(-0.55, 3.75), (-0.42, 3.45), (-0.55, 3.15), (-0.38, 2.85), (-0.46, 2.55)], 3.508, 0.045, "wood")
    H.add_crack(objs, [(-2.55, 3.30), (-2.38, 3.05), (-2.50, 2.80), (-2.32, 2.55)], 1.192, 0.04, "wood")
    # --- Mango-leaf garland swag across the front of the shelf unit ---
    C.add_garland(objs, (-2.90, 0.94, 1.96), (2.90, 0.94, 1.96), sag=0.24, leaves=24, flowers=5,
                  leaf_size=0.095, flower_r=0.055)
    # --- Back shelf unit full of palm-leaf scrolls (x -3.0..3.0, y 0.95..1.25, z 0.25..1.95) ---
    objs.append(C.box("shelf_back", (6.0, 0.05, 1.70), (0, 1.26, 1.10), "wood_mid", bevel=0.015))
    for xx in (-2.95, -1.0, 1.0, 2.95):
        objs.append(C.box("shelf_side", (0.10, 0.30, 1.70), (xx, 1.10, 1.10), "wood", bevel=0.02))
        objs.append(C.box("shelf_side_base", (0.15, 0.34, 0.08), (xx, 1.10, 0.29), "wood_light", bevel=0.0))
        objs.append(C.box("shelf_side_cap", (0.15, 0.34, 0.07), (xx, 1.10, 1.90), "wood_light", bevel=0.0))
    for zz in (0.65, 1.08, 1.50, 1.92):
        objs.append(C.box("shelf_board", (6.0, 0.32, 0.07), (0, 1.10, zz), "wood_light", bevel=0.015))
        objs.append(C.box("shelf_lip", (6.0, 0.035, 0.055), (0, 0.945, zz + 0.02), "wood", bevel=0.0))
    objs.append(C.box("shelf_cornice", (6.2, 0.36, 0.06), (0, 1.10, 1.985), "wood", bevel=0.015))
    # Scroll bundles in the 3 bays x 3 levels
    bays = (-1.97, 0.0, 1.97)
    levels = (0.685, 1.115, 1.535)
    mats = ("sack", "sack_dark", "turmeric", "sack", "limewash", "sack_dark")
    k = 0
    for b, bx in enumerate(bays):
        for l, lz in enumerate(levels):
            m1 = mats[(k + b) % len(mats)]
            m2 = mats[(k + b + 2) % len(mats)]
            if l == 0:
                # flat palm-leaf stack tied with cord + one scroll on top
                for s in range(2):
                    objs.append(C.box("leaf_stack", (0.66 - s * 0.04, 0.30, 0.026),
                                      (bx - 0.06 + s * 0.012, 1.08, lz + 0.014 + s * 0.028),
                                      "sack" if s % 2 == 0 else "sack_dark", rot=(0, 0, 0.03 * (s - 1)), bevel=0.006))
                objs.append(C.box("leaf_cord", (0.04, 0.32, 0.075), (bx - 0.06, 1.08, lz + 0.04), "wood", bevel=0.008))
                add_scroll_hd(objs, (bx + 0.10, 1.08, lz + 0.175), length=0.70, radius=0.07, mat=m2,
                              tie="wood", tie_pos=-0.14, sides=6, ties=2)
            else:
                add_scroll_hd(objs, (bx - 0.08, 1.08, lz + 0.085), length=0.86, radius=0.08, mat=m1,
                              tie="wood", tie_pos=0.18, sides=6, ties=2)
                add_scroll_hd(objs, (bx + 0.10, 1.08, lz + 0.245), length=0.70, radius=0.07, mat=m2,
                              tie="sack_dark", tie_pos=-0.14, sides=6, ties=1)
            k += 1
    # A few scrolls stacked on top of the shelf
    add_scroll_hd(objs, (-2.2, 1.08, 2.06), length=0.75, radius=0.075, mat="sack", tie="wood", tie_pos=0.1, ties=2)
    add_scroll_hd(objs, (1.9, 1.08, 2.06), length=0.80, radius=0.075, mat="sack_dark", tie="wood", tie_pos=0.15, ties=2)
    # --- Low desk with open manuscript, ink pot and brass lamp ---
    for k in range(3):
        objs.append(C.box("desk_top", (0.615, 0.85, 0.08), (-0.63 + k * 0.63, -0.15, 0.79), "wood_light",
                          bevel=0.018, bevel_segments=1))
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_turned_leg(objs, sx * 0.85, -0.15 + sy * 0.33, 0.28, 0.75, mat="wood", light_mat="wood_light",
                           r=0.065, sides=6)
        objs.append(C.box("desk_apron_side", (0.06, 0.60, 0.14), (sx * 0.85, -0.15, 0.70), "wood", bevel=0.015))
    objs.append(C.box("desk_apron_front", (1.64, 0.05, 0.14), (0, -0.56, 0.70), "wood", bevel=0.015))
    objs.append(C.box("desk_apron_back", (1.64, 0.05, 0.14), (0, 0.26, 0.70), "wood", bevel=0.015))
    objs.append(C.box("desk_drawer", (0.52, 0.04, 0.105), (0, -0.585, 0.70), "wood_mid", bevel=0.012))
    objs.append(C.uvsphere("desk_knob", 0.032, (0, -0.615, 0.70), "gold", segs=8, rings=5))
    for sx in (-1, 1):
        objs.append(C.box("desk_stretcher", (0.06, 0.66, 0.05), (sx * 0.85, -0.15, 0.36), "wood", bevel=0.012))
    # open palm-leaf manuscript: wooden covers, leaf stacks, text lines, spine cord
    for sx in (-1, 1):
        objs.append(C.box("manuscript_cover", (0.44, 0.32, 0.018), (sx * 0.22, -0.18, 0.842), "wood", bevel=0.008))
        for s in range(3):
            objs.append(C.box("manuscript_leaf", (0.41, 0.29, 0.011), (sx * 0.22, -0.18, 0.857 + s * 0.012),
                              "sack" if s % 2 == 0 else "sack_dark", bevel=0.0))
        for k in range(3):
            objs.append(C.box("manuscript_line", (0.27, 0.018, 0.008), (sx * 0.22, -0.25 + k * 0.07, 0.895),
                              "wood", bevel=0.0))
    objs.append(C.box("manuscript_spine", (0.035, 0.32, 0.05), (0, -0.18, 0.865), "wood", bevel=0.008))
    for sy in (-0.30, -0.06):
        objs.append(C.torus("manuscript_cord", 0.024, 0.008, (0, sy, 0.892), "sack_dark", major_segs=6, minor_segs=3,
                            rot=(0, math.pi / 2.0, 0)))
    # rolled scroll + ink pot + reed pen
    add_scroll_hd(objs, (0.62, 0.02, 0.875), length=0.55, radius=0.06, mat="sack", tie="wood", axis="Y",
                  tie_pos=0.05, sides=6, ties=2)
    objs.append(C.cyl("ink_pot", 0.065, 0.052, 0.09, (-0.58, -0.30, 0.83), "indigo_dark", sides=10, bevel=0.0))
    objs.append(C.torus("ink_pot_rim", 0.056, 0.012, (-0.58, -0.30, 0.922), "gold", major_segs=8, minor_segs=3))
    objs.append(C.cyl("ink_surface", 0.045, 0.045, 0.008, (-0.58, -0.30, 0.918), "indigo_dark", sides=10, bevel=0.0))
    objs.append(C.capsule("reed_pen", (-0.56, -0.29, 0.93), (-0.42, -0.43, 1.07), 0.018, 0.011, "turmeric",
                          sides=6, cap_rings=2, body_rings=1))
    # brass standing oil lamp (gold) with turmeric flame
    lx, ly, lz = 0.72, -0.36, 0.83
    objs.append(C.cyl("lamp_base", 0.11, 0.09, 0.045, (lx, ly, lz), "gold", sides=10, bevel=0.012))
    objs.append(C.capsule("lamp_stem", (lx, ly, lz + 0.045), (lx, ly, lz + 0.265), 0.032, 0.026, "gold",
                          sides=8, cap_rings=2, body_rings=1))
    objs.append(C.uvsphere("lamp_knop", 0.055, (lx, ly, lz + 0.15), "gold", segs=8, rings=5, scale=(1.0, 1.0, 0.7)))
    bowl = [C.ellipse_ring(lx, ly, lz + 0.255, 0.04, 0.04, n=10),
            C.ellipse_ring(lx, ly, lz + 0.285, 0.09, 0.09, n=10),
            C.ellipse_ring(lx, ly, lz + 0.325, 0.125, 0.125, n=10),
            C.ellipse_ring(lx, ly, lz + 0.345, 0.115, 0.115, n=10)]
    objs.append(C.loft("lamp_bowl", bowl, "gold", cap_start=True, cap_end=False))
    objs.append(C.uvsphere("lamp_flame", 0.05, (lx, ly, lz + 0.40), "turmeric", segs=8, rings=5, scale=(0.8, 0.8, 1.5)))
    objs.append(C.uvsphere("lamp_flame_core", 0.025, (lx, ly, lz + 0.39), "gold", segs=6, rings=4, scale=(0.8, 0.8, 1.4)))
    # --- Hanging sign board above the open front (scroll emblem) ---
    objs.append(C.box("sign_board", (2.2, 0.08, 0.42), (0, -1.27, 3.76), "wood", bevel=0.02))
    objs.append(C.box("sign_panel", (2.0, 0.04, 0.28), (0, -1.32, 3.76), "turmeric", bevel=0.012))
    for zz in (3.57, 3.95):
        objs.append(C.box("sign_frame_h", (2.24, 0.06, 0.05), (0, -1.31, zz), "wood_light", bevel=0.01))
    for sx in (-0.8, 0.8):
        objs.append(C.beam_box("sign_hanger", (sx, -1.27, 3.97), (sx, -1.27, 4.36), 0.05, 0.05, "wood", bevel=0.01))
        objs.append(C.torus("sign_ring", 0.045, 0.014, (sx, -1.27, 4.33), "gold", major_segs=6, minor_segs=3,
                            rot=(0, math.pi / 2.0, 0)))
        for zz in (3.62, 3.90):
            objs.append(C.uvsphere("sign_stud", 0.026, (sx * 1.28, -1.315, zz), "gold", segs=6, rings=3))
    add_scroll_hd(objs, (0, -1.36, 3.72), length=0.62, radius=0.055, mat="sack", tie="wood", tie_pos=0.0,
                  sides=6, ties=2)
    add_scroll_hd(objs, (0.04, -1.36, 3.82), length=0.52, radius=0.05, mat="sack_dark", tie="wood", tie_pos=0.0,
                  sides=6, ties=2)
    return [C.join_objs(objs, "office")]


# ===========================================================================
# 2. map_table: table with the canal plan and a red wax seal
# ===========================================================================

def build_map_table():
    objs = []
    # --- Chunky wooden table 2.2 x 1.2, top at z=0.85 ---
    for k in range(3):
        objs.append(C.box("table_top", (0.725, 1.2, 0.10), (-0.73 + k * 0.73, 0, 0.80), "wood_light",
                          bevel=0.02, bevel_segments=1))
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_turned_leg(objs, sx * 0.95, sy * 0.48, 0.0, 0.75, mat="wood", light_mat="wood_light",
                           r=0.075, sides=10)
        objs.append(C.box("table_apron_side", (0.07, 1.0, 0.14), (sx * 0.95, 0, 0.68), "wood", bevel=0.015))
        objs.append(C.box("table_stretcher", (0.07, 0.96, 0.06), (sx * 0.95, 0, 0.30), "wood", bevel=0.012))
    objs.append(C.box("table_apron_front", (1.84, 0.06, 0.14), (0, -0.48, 0.68), "wood", bevel=0.015))
    objs.append(C.box("table_apron_back", (1.84, 0.06, 0.14), (0, 0.48, 0.68), "wood", bevel=0.015))
    objs.append(C.box("table_stretcher_mid", (1.84, 0.07, 0.06), (0, 0, 0.30), "wood", bevel=0.012))
    for sx in (-0.55, 0.0, 0.55):
        objs.append(C.uvsphere("apron_stud", 0.028, (sx, -0.515, 0.68), "gold", segs=6, rings=3, scale=(1.0, 0.6, 1.0)))
    # --- Canal plan: unrolled white cloth with rolled ends ---
    objs.append(C.box("plan_sheet", (1.62, 0.92, 0.022), (0, 0, 0.861), "white", bevel=0.008))
    # cloth hem border (turmeric) around the sheet
    for sy in (-1, 1):
        objs.append(C.box("plan_hem", (1.62, 0.035, 0.012), (0, sy * 0.445, 0.874), "turmeric", bevel=0.0))
    for sx in (-1, 1):
        objs.append(C.box("plan_hem", (0.035, 0.86, 0.012), (sx * 0.795, 0, 0.874), "turmeric", bevel=0.0))
        # rolled ends with knobs
        objs.append(C.cyl("plan_roll", 0.058, 0.058, 0.94, (sx * 0.83, 0.47, 0.885), "limewash",
                          sides=10, rot=(math.pi / 2.0, 0, 0), bevel=0.0))
        for sy in (-1, 1):
            objs.append(C.cyl("plan_roll_cap", 0.040, 0.040, 0.03, (sx * 0.83, sy * 0.47 + (0.015 if sy > 0 else -0.015), 0.885),
                              "sack_dark", sides=8, rot=(math.pi / 2.0, 0, 0), bevel=0.0))
            objs.append(C.uvsphere("plan_roll_knob", 0.035, (sx * 0.83, sy * 0.50, 0.885), "wood", segs=6, rings=4))
    # Canal line (indigo) running across the plan, with a lighter water highlight and a branch
    canal = [(-0.72, 0.26), (-0.30, 0.10), (0.08, 0.02), (0.44, -0.14), (0.74, -0.30)]
    objs += strip_xy("canal_line", canal, 0.085, 0.876, "indigo")
    objs += strip_xy("canal_glint", [(x, y - 0.012) for x, y in canal], 0.022, 0.878, "water_light")
    objs += strip_xy("canal_branch", [(-0.30, 0.10), (-0.12, 0.30), (0.10, 0.38)], 0.055, 0.876, "water")
    # Field plots with crop rows
    for (px, py, pw, ph, mat) in ((-0.50, -0.22, 0.26, 0.18, "leaf"), (-0.18, -0.30, 0.22, 0.14, "turmeric"),
                                  (0.30, 0.24, 0.24, 0.16, "leaf_light"), (0.52, 0.12, 0.18, 0.14, "terracotta_light")):
        objs.append(flat_xy("plot", [(px - pw / 2, py - ph / 2), (px + pw / 2, py - ph / 2),
                                     (px + pw / 2, py + ph / 2), (px - pw / 2, py + ph / 2)], 0.875, mat))
        for r in range(2):
            yy = py - ph * 0.22 + r * ph * 0.44
            objs.append(flat_xy("plot_row", [(px - pw * 0.40, yy - 0.012), (px + pw * 0.40, yy - 0.012),
                                             (px + pw * 0.40, yy + 0.012), (px - pw * 0.40, yy + 0.012)], 0.878, "wood"))
    # Compass rose (terracotta star with gold hub) at the top-left corner
    cx, cy = -0.62, 0.34
    star = []
    for i in range(8):
        a = i * TAU / 8.0
        r = 0.10 if i % 2 == 0 else 0.045
        star.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    objs.append(flat_xy("compass", star, 0.876, "terracotta"))
    objs.append(C.cyl("compass_hub", 0.032, 0.028, 0.02, (cx, cy, 0.876), "gold", sides=8, bevel=0.0))
    # Red wax seal with raised centre, emblem and two ribbon tails
    sx0, sy0 = 0.56, -0.28
    objs.append(C.cyl("wax_seal", 0.16, 0.15, 0.045, (sx0, sy0, 0.872), "red", sides=12, bevel=0.012))
    objs.append(C.cyl("wax_seal_top", 0.09, 0.075, 0.035, (sx0, sy0, 0.917), "red_dark", sides=10, bevel=0.01))
    objs.append(C.uvsphere("wax_seal_gem", 0.035, (sx0, sy0, 0.955), "red", segs=6, rings=4, scale=(1.0, 1.0, 0.6)))
    objs.append(C.box("seal_ribbon_a", (0.07, 0.30, 0.018), (sx0 + 0.10, sy0 - 0.20, 0.876), "red_dark",
                      rot=(0, 0, 0.35), bevel=0.006))
    objs.append(C.box("seal_ribbon_b", (0.07, 0.26, 0.018), (sx0 - 0.04, sy0 - 0.22, 0.876), "red_dark",
                      rot=(0, 0, -0.25), bevel=0.006))
    # Small ink pot + rolled scroll at the corner + brass divider
    objs.append(C.cyl("ink_pot", 0.065, 0.052, 0.09, (-0.62, -0.34, 0.872), "indigo_dark", sides=10, bevel=0.0))
    objs.append(C.torus("ink_pot_rim", 0.056, 0.012, (-0.62, -0.34, 0.964), "gold", major_segs=8, minor_segs=3))
    add_scroll_hd(objs, (0.86, 0.30, 0.925), length=0.50, radius=0.055, mat="sack", tie="wood", axis="Y",
                  tie_pos=0.05, sides=6, ties=2)
    # brass dividers lying on the plan
    objs.append(C.beam_cyl("divider_a", (0.10, -0.36, 0.895), (0.34, -0.22, 0.895), 0.014, 0.008, "gold", sides=6))
    objs.append(C.beam_cyl("divider_b", (0.10, -0.36, 0.895), (0.32, -0.44, 0.895), 0.014, 0.008, "gold", sides=6))
    objs.append(C.uvsphere("divider_hinge", 0.026, (0.10, -0.36, 0.895), "gold", segs=8, rings=5))
    return [C.join_objs(objs, "map_table")]


# ===========================================================================
# 3. scroll_shelf: standalone wooden shelf full of palm-leaf scrolls
# ===========================================================================

def build_scroll_shelf():
    objs = []
    # 2.0 wide x 0.55 deep x 1.9 tall
    for sx in (-1, 1):
        objs.append(C.box("shelf_side", (0.10, 0.55, 1.90), (sx * 0.95, 0, 0.95), "wood", bevel=0.02, bevel_segments=1))
        objs.append(C.box("shelf_side_foot", (0.14, 0.58, 0.10), (sx * 0.95, 0, 0.05), "wood_mid", bevel=0.02))
        objs.append(C.box("shelf_side_cap", (0.14, 0.58, 0.07), (sx * 0.95, 0, 1.865), "wood_mid", bevel=0.02))
        # carved side panel inset
        objs.append(C.box("shelf_side_panel", (0.03, 0.36, 1.30), (sx * 1.005, 0, 0.98), "wood_mid", bevel=0.012))
    objs.append(C.box("shelf_back", (1.90, 0.05, 1.90), (0, 0.25, 0.95), "wood_mid", bevel=0.015))
    # back plank grooves
    for zz in (0.55, 0.95, 1.35, 1.70):
        objs.append(C.box("shelf_back_groove", (1.80, 0.02, 0.025), (0, 0.222, zz), "wood", bevel=0.0))
    for zz in (0.30, 0.82, 1.34, 1.86):
        objs.append(C.box("shelf_board", (1.90, 0.55, 0.07), (0, 0, zz), "wood_light", bevel=0.015))
        objs.append(C.box("shelf_lip", (1.90, 0.035, 0.06), (0, -0.265, zz + 0.02), "wood", bevel=0.0))
    objs.append(C.box("shelf_divider", (0.07, 0.50, 1.56), (0, 0, 1.08), "wood", bevel=0.015))
    objs.append(C.box("shelf_crown", (2.04, 0.60, 0.06), (0, 0, 1.90), "wood", bevel=0.018))
    # brass label plates on the shelf lips
    for (lx, lz) in ((-0.48, 0.32), (0.48, 0.32), (-0.48, 0.84), (0.48, 0.84)):
        objs.append(C.box("label_plate", (0.20, 0.02, 0.05), (lx, -0.288, lz), "gold", bevel=0.0))
    # Scroll bundles in the 2 bays x 3 levels
    mats = ("sack", "sack_dark", "turmeric", "sack", "limewash", "sack_dark")
    idx = 0
    for bx in (-0.48, 0.48):
        for lz in (0.335, 0.855, 1.375):
            m = mats[idx % len(mats)]
            add_scroll_hd(objs, (bx, 0.0, lz + 0.10), length=0.72, radius=0.085, mat=m,
                          tie="wood", tie_pos=0.12 if idx % 2 == 0 else -0.12, sides=6, ties=2)
            idx += 1
    # Flat palm-leaf stacks on the bottom shelf (in front of the scrolls)
    for (sx, mat) in ((-0.48, "sack_dark"), (0.50, "turmeric")):
        for s in range(3):
            objs.append(C.box("leaf_stack", (0.60 - s * 0.04, 0.20, 0.022), (sx, -0.17, 0.345 + s * 0.024),
                              mat if s % 2 == 0 else "sack", rot=(0, 0, 0.04 * (s - 1)), bevel=0.006))
        objs.append(C.box("leaf_cord", (0.04, 0.22, 0.08), (sx, -0.17, 0.375), "wood", bevel=0.008))
    # A small brass lamp and a leaning scroll on the top shelf
    objs.append(C.cyl("shelf_lamp_base", 0.07, 0.06, 0.03, (-0.48, -0.10, 1.895), "gold", sides=8, bevel=0.0))
    objs.append(C.capsule("shelf_lamp_stem", (-0.48, -0.10, 1.925), (-0.48, -0.10, 2.00), 0.022, 0.018, "gold",
                          sides=6, cap_rings=2, body_rings=1))
    objs.append(C.uvsphere("shelf_lamp_bowl", 0.06, (-0.48, -0.10, 2.02), "gold", segs=8, rings=5, scale=(1.0, 1.0, 0.55)))
    objs.append(C.uvsphere("shelf_lamp_flame", 0.028, (-0.48, -0.10, 2.07), "turmeric", segs=6, rings=4, scale=(0.8, 0.8, 1.4)))
    # scrolls stacked on the very top
    add_scroll_hd(objs, (-0.30, 0.02, 1.965), length=0.62, radius=0.065, mat="sack", tie="wood", tie_pos=0.08,
                  sides=6, ties=2)
    add_scroll_hd(objs, (0.42, -0.02, 1.965), length=0.56, radius=0.06, mat="turmeric", tie="sack_dark", tie_pos=-0.06,
                  sides=6, ties=1)
    return [C.join_objs(objs, "scroll_shelf")]


# ===========================================================================
# 4. old_map: hanging cloth map
# ===========================================================================

def _map_fold(x, z):
    return 0.040 * math.sin(x * 3.1 + z * 0.9) + 0.014 * math.sin(z * 2.4 + 0.4)


def build_old_map():
    objs = []
    # Cloth 2.2 wide x 1.68 tall, hanging from a top rod (z=1.80) to a bottom rod (z=0.05)
    cols, rows = 11, 9
    xs = [-1.10 + 2.20 * i / (cols - 1) for i in range(cols)]
    zs = [0.10 + 1.68 * j / (rows - 1) for j in range(rows)]
    grid = []
    for j, z in enumerate(zs):
        row = []
        for i, x in enumerate(xs):
            fold = _map_fold(x, z)
            wave = 0.03 * math.sin(i * 1.1) if j == 0 else 0.0
            row.append((x, fold, z + wave))
        grid.append(row)
    verts = [p for row in grid for p in row]
    faces = []
    for j in range(rows - 1):
        for i in range(cols - 1):
            a = j * cols + i
            b = a + 1
            c = a + cols + 1
            d = a + cols
            faces.append((a, b, c, d))
    objs.append(C.make_obj("cloth", verts, faces, "sack", recalc=False, flat=True))
    # Darker hems along top and bottom edges (follow the folds)
    for j, mat in ((0, "sack_dark"), (rows - 1, "sack_dark")):
        for i in range(cols - 1):
            a = grid[j][i]
            b = grid[j][i + 1]
            z0 = a[2] - (0.075 if j == 0 else 0.0)
            z1 = b[2] - (0.075 if j == 0 else 0.0)
            hem = [(a[0], a[1] - 0.012, a[2]), (b[0], b[1] - 0.012, b[2]),
                   (b[0], b[1] - 0.012, z1), (a[0], a[1] - 0.012, z0)]
            objs.append(C.make_obj("hem", hem, [(0, 1, 2, 3)], mat, recalc=False, flat=True))
    # side hems
    for i, mat in ((0, "sack_dark"), (cols - 1, "sack_dark")):
        for j in range(rows - 1):
            a = grid[j][i]
            b = grid[j + 1][i]
            dx = 0.045 if i == 0 else -0.045
            hem = [(a[0], a[1] - 0.012, a[2]), (b[0], b[1] - 0.012, b[2]),
                   (b[0] + dx, b[1] - 0.012, b[2]), (a[0] + dx, a[1] - 0.012, a[2])]
            objs.append(C.make_obj("hem_side", hem, [(0, 1, 2, 3)], mat, recalc=False, flat=True))
    # stitched patch (lighter square) on the lower left
    px0, px1, pz0, pz1 = -0.86, -0.52, 0.62, 0.92
    pv = [(px0, _map_fold(px0, pz0) - 0.010, pz0), (px1, _map_fold(px1, pz0) - 0.010, pz0),
          (px1, _map_fold(px1, pz1) - 0.010, pz1), (px0, _map_fold(px0, pz1) - 0.010, pz1)]
    objs.append(C.make_obj("patch", pv, [(0, 1, 2, 3)], "sack_dark", recalc=False, flat=True))
    # Top and bottom wooden rods with turned end knobs
    for (rz, r, L) in ((1.80, 0.05, 2.42), (0.05, 0.045, 2.34)):
        objs.append(C.cyl("rod", r, r, L, (-L / 2.0, 0, rz), "wood", sides=10, rot=(0, math.pi / 2.0, 0), bevel=0.0))
        for sx in (-1, 1):
            objs.append(C.cyl("rod_collar", r * 1.25, r * 1.25, 0.05, (sx * (L / 2.0 - 0.02) - 0.025, 0, rz),
                              "wood_light", sides=10, rot=(0, math.pi / 2.0, 0), bevel=0.0))
            objs.append(C.uvsphere("rod_knob", 0.075, (sx * (L / 2.0 + 0.045), 0, rz), "wood_light", segs=10, rings=6,
                                   scale=(0.9, 1.0, 1.0)))
    # Hanging cords up to a hook at z=2.35 (twisted double strands)
    for sx in (-1, 1):
        for off in (-0.012, 0.012):
            objs.append(C.beam_cyl("cord", (sx * 0.95 + off, 0, 1.85), (off, 0, 2.34), 0.016, 0.016, "sack_dark", sides=5))
    objs.append(C.cyl("hook_peg", 0.05, 0.05, 0.18, (0, -0.10, 2.34), "wood", sides=8, rot=(math.pi / 2.0, 0, 0), bevel=0.012))
    objs.append(C.uvsphere("hook_knob", 0.06, (0, -0.10, 2.34), "wood_light", segs=8, rings=5))
    objs.append(C.uvsphere("hook_nail", 0.03, (0, -0.19, 2.34), "iron", segs=6, rings=4))
    # Map markings (flat, hugging the cloth folds)
    def my(x, z, lift=0.014):
        return _map_fold(x, z) - lift

    def strip_xz(name, pts, width, mat, lift=0.014):
        for i in range(len(pts) - 1):
            (x0, z0), (x1, z1) = pts[i], pts[i + 1]
            dx, dz = x1 - x0, z1 - z0
            L = math.hypot(dx, dz)
            if L < 1e-6:
                continue
            nx, nz = -dz / L * width / 2.0, dx / L * width / 2.0
            quad = [(x0 + nx, z0 + nz), (x1 + nx, z1 + nz), (x1 - nx, z1 - nz), (x0 - nx, z0 - nz)]
            v = [(x, my(x, z, lift), z) for x, z in quad]
            objs.append(C.make_obj(name, v, [(0, 1, 2, 3)], mat, recalc=False, flat=True))

    # indigo river / canal with a lighter water highlight
    river = [(-0.92, 0.42), (-0.50, 0.62), (-0.10, 0.72), (0.35, 1.02), (0.78, 1.18)]
    strip_xz("map_river", river, 0.075, "indigo")
    strip_xz("map_river_glint", [(x, z - 0.012) for x, z in river], 0.020, "water_light", lift=0.017)
    # green regions with darker borders
    for pts, mat, edge in (([(-0.78, 0.95), (-0.30, 1.05), (-0.22, 1.42), (-0.70, 1.38)], "leaf", "leaf_dark"),
                           ([(0.18, 0.36), (0.62, 0.42), (0.72, 0.72), (0.28, 0.66)], "leaf_dark", "leaf")):
        v = [(x, my(x, z), z) for x, z in pts]
        objs.append(C.make_obj("map_region", v, [tuple(range(len(v)))], mat, recalc=False, flat=True))
        for i in range(len(pts)):
            strip_xz("map_region_edge", [pts[i], pts[(i + 1) % len(pts)]], 0.022, edge, lift=0.017)
    # terracotta route (dashed)
    route = [(-0.62, 0.30), (-0.20, 0.42), (0.22, 0.36), (0.66, 0.52)]
    for i in range(len(route) - 1):
        (x0, z0), (x1, z1) = route[i], route[i + 1]
        for k in range(3):
            t0, t1 = k / 3.0 + 0.03, (k + 0.72) / 3.0
            strip_xz("map_route", [(x0 + (x1 - x0) * t0, z0 + (z1 - z0) * t0),
                                   (x0 + (x1 - x0) * t1, z0 + (z1 - z0) * t1)], 0.042, "terracotta")
    # compass rose (top-right) with gold hub
    cx, cz = 0.78, 1.42
    star = []
    for i in range(8):
        a = i * TAU / 8.0
        r = 0.13 if i % 2 == 0 else 0.055
        star.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    objs.append(C.make_obj("map_compass", [(x, my(x, z), z) for x, z in star], [tuple(range(8))],
                           "terracotta_dark", recalc=False, flat=True))
    objs.append(C.uvsphere("map_compass_hub", 0.035, (cx, my(cx, cz, 0.02), cz), "gold", segs=8, rings=5,
                           scale=(1.0, 0.5, 1.0)))
    # dark dots / marks
    for (dx, dz) in ((-0.30, 0.86), (0.10, 0.52), (0.52, 0.86), (-0.02, 1.22), (0.40, 0.18)):
        pts = [(dx + math.cos(TAU * i / 8.0) * 0.035, dz + math.sin(TAU * i / 8.0) * 0.035) for i in range(8)]
        objs.append(C.make_obj("map_dot", [(x, my(x, z), z) for x, z in pts], [tuple(range(8))],
                               "indigo_dark", recalc=False, flat=True))
    # small fort icon (terracotta) and a red seal mark
    fx, fz = 0.36, 0.86
    fort = [(fx - 0.07, fz - 0.06), (fx + 0.07, fz - 0.06), (fx + 0.07, fz + 0.03), (fx + 0.04, fz + 0.03),
            (fx + 0.04, fz + 0.07), (fx + 0.01, fz + 0.07), (fx + 0.01, fz + 0.03), (fx - 0.01, fz + 0.03),
            (fx - 0.01, fz + 0.07), (fx - 0.04, fz + 0.07), (fx - 0.04, fz + 0.03), (fx - 0.07, fz + 0.03)]
    objs.append(C.make_obj("map_fort", [(x, my(x, z), z) for x, z in fort], [tuple(range(len(fort)))],
                           "terracotta_dark", recalc=False, flat=True))
    objs.append(C.cyl("map_seal", 0.055, 0.05, 0.02, (-0.42, my(-0.42, 0.50, 0.02), 0.50), "red", sides=10,
                      rot=(math.pi / 2.0, 0, 0), bevel=0.006))
    return [C.join_objs(objs, "old_map")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("office", build_office, "earth"),
    ("map_table", build_map_table, "earth"),
    ("scroll_shelf", build_scroll_shelf, "earth"),
    ("old_map", build_old_map, "earth"),
]

LIMITS = {"office": 15000, "map_table": 2500, "scroll_shelf": 2500, "old_map": 2500}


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
    for idx, (name, builder, ground) in enumerate(MODELS):
        roots = builder()
        for r in roots:
            r.location = ((idx - 1.5) * 5.0, 0.0, 0.0)
    C._plane_obj("LibraryGround", 80, 80, (0, 0, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 18.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 40.0
    cam.location = (0.579 * D, -0.579 * D, 1.5 + 0.574 * D)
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
    C.save_blend(os.path.join(C.BLENDER_DIR, "office.blend"))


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
    stats_path = os.path.join(C.BLENDER_DIR, "stats_office.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE office:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
