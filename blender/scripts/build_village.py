"""Build the Level 2 village models (buildings, bridge, cart, tree, stepwell, plants).

Run:  blender --background --factory-startup --python blender/scripts/build_village.py
      (optional) -- --only house_tile_a,grain_store

Every model is exported to game/models/<name>.glb, rendered to blender/previews,
and all models are saved together in blender/village.blend.
"""

import bpy
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
from mathutils import Vector

TAU = math.pi * 2.0


# ===========================================================================
# Shared sub-builders
# ===========================================================================

def add_sack(objs, loc, s=1.0, rot_z=0.0, mat="sack", tie="sack_dark"):
    """Chunky tied grain sack: barrel body, shoulder, neck and knot. Base at loc,
    about 0.68*s wide and 0.80*s tall."""
    x, y, z = loc
    sy = 0.84
    objs.append(C.cyl("sack_low", 0.29 * s, 0.34 * s, 0.22 * s, (x, y, z), mat, sides=7,
                      rot=(0, 0, rot_z), scale_xy=(1.0, sy), cap_bottom=True, cap_top=False))
    objs.append(C.cyl("sack_mid", 0.34 * s, 0.22 * s, 0.26 * s, (x, y, z + 0.22 * s), mat, sides=7,
                      rot=(0, 0, rot_z), scale_xy=(1.0, sy), cap_bottom=False, cap_top=False))
    objs.append(C.cyl("sack_shoulder", 0.22 * s, 0.13 * s, 0.10 * s, (x, y, z + 0.48 * s), mat, sides=7,
                      rot=(0, 0, rot_z), scale_xy=(1.0, sy), cap_bottom=False, cap_top=False))
    objs.append(C.cyl("sack_neck", 0.13 * s, 0.10 * s, 0.12 * s, (x, y, z + 0.58 * s), tie, sides=7,
                      rot=(0, 0, rot_z), scale_xy=(1.0, sy), cap_bottom=False, cap_top=True))
    objs.append(C.cyl("sack_knot", 0.085 * s, 0.0, 0.10 * s, (x, y, z + 0.70 * s), tie, sides=5,
                      rot=(0, 0, rot_z), cap_bottom=False))


def add_pot(objs, loc, s=1.0, mat="terracotta", rim="terracotta_dark", plant=False):
    """Chunky terracotta pot, base at loc, about 0.46*s tall (0.82*s with plant)."""
    x, y, z = loc
    objs.append(C.cyl("pot_base", 0.14 * s, 0.23 * s, 0.20 * s, (x, y, z), mat,
                      sides=6, cap_bottom=True, cap_top=False))
    objs.append(C.cyl("pot_top", 0.23 * s, 0.15 * s, 0.20 * s, (x, y, z + 0.20 * s), mat,
                      sides=6, cap_bottom=False, cap_top=False))
    objs.append(C.cyl("pot_rim", 0.17 * s, 0.17 * s, 0.06 * s, (x, y, z + 0.40 * s), rim,
                      sides=6, cap_bottom=False, cap_top=True))
    if plant:
        objs.append(C.ico("plant_a", 0.22 * s, (x, y, z + 0.60 * s), "leaf", subdiv=0,
                          scale=(1.0, 1.0, 0.85)))
        objs.append(C.ico("plant_b", 0.15 * s, (x + 0.13 * s, y - 0.04 * s, z + 0.53 * s),
                          "leaf_light", subdiv=0, scale=(1.0, 1.0, 0.85)))
        objs.append(C.ico("plant_c", 0.14 * s, (x - 0.12 * s, y + 0.03 * s, z + 0.55 * s),
                          "leaf", subdiv=0, scale=(1.0, 1.0, 0.85)))


def add_grain_pot(objs, loc, s=1.0):
    """Big terracotta grain pot (matka) with a mound of turmeric/gold grain on top."""
    x, y, z = loc
    objs.append(C.cyl("gpot_base", 0.15 * s, 0.25 * s, 0.24 * s, (x, y, z), "terracotta",
                      sides=8, cap_bottom=True, cap_top=False))
    objs.append(C.cyl("gpot_top", 0.25 * s, 0.18 * s, 0.24 * s, (x, y, z + 0.24 * s), "terracotta",
                      sides=8, cap_bottom=False, cap_top=False))
    objs.append(C.cyl("gpot_rim", 0.21 * s, 0.21 * s, 0.07 * s, (x, y, z + 0.48 * s), "terracotta_dark",
                      sides=8, cap_bottom=False, cap_top=False))
    objs.append(C.ico("grain_mound", 0.19 * s, (x, y, z + 0.53 * s), "turmeric", subdiv=0,
                      scale=(1.0, 1.0, 0.55)))
    objs.append(C.ico("grain_top", 0.09 * s, (x, y, z + 0.63 * s), "gold", subdiv=0,
                      scale=(1.0, 1.0, 0.6)))


def add_rangoli(objs, cx, cy, z, R, style="flower"):
    """White flat rangoli on the floor at height z."""
    zz = z + 0.008

    def octagon(px, py, r, phase=math.pi / 8.0):
        return [(px + x, py + y) for x, y in C.regular_poly(8, r, phase=phase)]

    if style == "flower":
        objs.append(C.flat_poly("rangoli_center", octagon(cx, cy, 0.28 * R), zz, "white"))
        for i in range(8):
            a = i * TAU / 8.0
            ca, sa = math.cos(a), math.sin(a)
            p0 = (cx + ca * 0.24 * R, cy + sa * 0.24 * R)
            p1 = (cx + ca * 0.58 * R - sa * 0.20 * R, cy + sa * 0.58 * R + ca * 0.20 * R)
            p2 = (cx + ca * 0.96 * R, cy + sa * 0.96 * R)
            p3 = (cx + ca * 0.58 * R + sa * 0.20 * R, cy + sa * 0.58 * R - ca * 0.20 * R)
            objs.append(C.flat_poly("rangoli_petal", [p0, p1, p2, p3], zz, "white"))
        for i in range(8):
            a = (i + 0.5) * TAU / 8.0
            ca, sa = math.cos(a), math.sin(a)
            px, py = cx + ca * 1.06 * R, cy + sa * 1.06 * R
            d = 0.09 * R
            pts = [(px + ca * d - sa * d, py + sa * d + ca * d),
                   (px + ca * d + sa * d, py + sa * d - ca * d),
                   (px - ca * d + sa * d, py - sa * d - ca * d),
                   (px - ca * d - sa * d, py - sa * d + ca * d)]
            objs.append(C.flat_poly("rangoli_dot", pts, zz, "white"))
    else:
        # outer ring of 8 quads + inner octagon + 4 petals + centre + 8 dots
        outer = octagon(cx, cy, R)
        inner = octagon(cx, cy, 0.82 * R)
        for i in range(8):
            j = (i + 1) % 8
            objs.append(C.flat_poly("rangoli_ring", [outer[i], outer[j], inner[j], inner[i]], zz, "white"))
        objs.append(C.flat_poly("rangoli_mid", octagon(cx, cy, 0.44 * R), zz, "white"))
        for i in range(4):
            a = i * TAU / 4.0 + TAU / 8.0
            ca, sa = math.cos(a), math.sin(a)
            p0 = (cx + ca * 0.44 * R, cy + sa * 0.44 * R)
            p1 = (cx + ca * 0.64 * R - sa * 0.17 * R, cy + sa * 0.64 * R + ca * 0.17 * R)
            p2 = (cx + ca * 0.84 * R, cy + sa * 0.84 * R)
            p3 = (cx + ca * 0.64 * R + sa * 0.17 * R, cy + sa * 0.64 * R - ca * 0.17 * R)
            objs.append(C.flat_poly("rangoli_petal", [p0, p1, p2, p3], zz, "white"))
        objs.append(C.flat_poly("rangoli_center", octagon(cx, cy, 0.18 * R), zz, "white"))
        for i in range(8):
            a = i * TAU / 8.0
            ca, sa = math.cos(a), math.sin(a)
            px, py = cx + ca * 1.08 * R, cy + sa * 1.08 * R
            d = 0.085 * R
            pts = [(px + ca * d - sa * d, py + sa * d + ca * d),
                   (px + ca * d + sa * d, py + sa * d - ca * d),
                   (px - ca * d + sa * d, py - sa * d - ca * d),
                   (px - ca * d - sa * d, py - sa * d + ca * d)]
            objs.append(C.flat_poly("rangoli_dot", pts, zz, "white"))


def ridge_tri(name, length, width, height, loc, mat, rot=(0, 0, 0)):
    """Triangular ridge cap running along X (rotate 90 deg around Z to run along Y)."""
    L, w, h = length / 2.0, width / 2.0, height
    v = [(-L, -w, 0), (-L, w, 0), (-L, 0, h), (L, -w, 0), (L, w, 0), (L, 0, h)]
    f = [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (0, 3, 5, 2), (1, 2, 5, 4)]
    return C.make_obj(name, v, f, mat, loc=loc, rot=rot)


def gable_wall(objs, x, y_front, y_back, z_eave, z_ridge, thickness, mat):
    """Triangular gable wall in the YZ plane at x, extruded inward."""
    s = 1.0 if x > 0 else -1.0
    x0, x1 = x, x - s * thickness
    y_r = (y_front + y_back) / 2.0
    pts = [(y_front, z_eave), (y_back, z_eave), (y_r, z_ridge)]
    v = [(x0, y, z) for y, z in pts] + [(x1, y, z) for y, z in pts]
    f = [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    objs.append(C.make_obj("gable", v, f, mat))


def add_gable_roof(objs, x_half, y_front, y_back, z_eave, z_ridge, rows=5,
                   thickness=0.12, step=0.03, lip=0.07,
                   mats=("terracotta", "terracotta_light"), ridge_mat="terracotta_dark",
                   ribs=0, rib_mat="terracotta_dark", finials=True, finial_scale=1.0):
    """Mangalore-tile gable roof with stepped tile rows, ridge cap and finials."""
    y_ridge = (y_front + y_back) / 2.0
    nz_front = None
    for side, y_eave in (("front", y_front), ("back", y_back)):
        dy = y_ridge - y_eave
        dz = z_ridge - z_eave
        L = math.hypot(dy, dz)
        uy, uz = dy / L, dz / L
        sgn = 1.0 if dy > 0 else -1.0
        n = Vector((0.0, -uz * sgn, abs(uy)))
        if nz_front is None:
            nz_front = n.z

        def P(t, x):
            return Vector((x, y_eave + dy * t, z_eave + dz * t))

        for i in range(rows):
            t0 = i / rows
            t1 = (i + 1) / rows
            t_lo = t0 - lip / L
            off = i * step
            a = P(t_lo, -x_half) + n * off
            b = P(t_lo, x_half) + n * off
            c = P(t1, x_half) + n * off
            d = P(t1, -x_half) + n * off
            objs.append(C.slab_quad("roof_row", a, b, c, d, n, thickness, mats[i % len(mats)]))
        if ribs:
            off = (rows - 1) * step + 0.01
            for k in range(ribs):
                x = -x_half + 0.28 + (2.0 * x_half - 0.56) * k / max(1, ribs - 1)
                p0 = P(0.0, x) + n * off
                p1 = P(1.0, x) + n * off
                objs.append(C.beam_box("roof_rib", p0, p1, 0.07, 0.20, rib_mat, up=tuple(n)))
    top_z = z_ridge + nz_front * (rows - 1) * step - 0.02
    objs.append(ridge_tri("ridge_cap", x_half * 2.0 + 0.18, 0.34, 0.18, (0, y_ridge, top_z), ridge_mat))
    if finials:
        for sx in (-1, 1):
            fx = sx * (x_half + 0.02)
            objs.append(C.cyl("finial_base", 0.11 * finial_scale, 0.09 * finial_scale,
                              0.10 * finial_scale, (fx, y_ridge, top_z + 0.10), ridge_mat, sides=6))
            objs.append(C.cyl("finial_cone", 0.13 * finial_scale, 0.0, 0.30 * finial_scale,
                              (fx, y_ridge, top_z + 0.20 + 0.10 * finial_scale), ridge_mat, sides=6))


def add_hipped_roof(objs, x_eave, y_front, y_back, x_ridge, z_eave, z_ridge,
                    rows_front=5, rows_side=4, thickness=0.12, step=0.03, lip=0.07,
                    mats=("terracotta", "terracotta_light"), ridge_mat="terracotta_dark",
                    ribs_front=0, finials=True, finial_scale=1.0):
    """Mangalore-tile hipped roof with stepped rows, hip ridges, ridge cap and finials."""
    y_ridge = (y_front + y_back) / 2.0
    nz_front = None
    for side, y_eave in (("front", y_front), ("back", y_back)):
        dy = y_ridge - y_eave
        dz = z_ridge - z_eave
        L = math.hypot(dy, dz)
        uy, uz = dy / L, dz / L
        sgn = 1.0 if dy > 0 else -1.0
        n = Vector((0.0, -uz * sgn, abs(uy)))
        if nz_front is None:
            nz_front = n.z

        def P(t, x):
            xh = x_eave + (x_ridge - x_eave) * t
            return Vector((x * xh, y_eave + dy * t, z_eave + dz * t))

        for i in range(rows_front):
            t0 = i / rows_front
            t1 = (i + 1) / rows_front
            t_lo = t0 - lip / L
            off = i * step
            a = P(t_lo, -1) + n * off
            b = P(t_lo, 1) + n * off
            c = P(t1, 1) + n * off
            d = P(t1, -1) + n * off
            objs.append(C.slab_quad("roof_row", a, b, c, d, n, thickness, mats[i % len(mats)]))
        if side == "front" and ribs_front:
            off = (rows_front - 1) * step + 0.01
            for k in range(ribs_front):
                xr = -x_ridge + 0.16 + (2.0 * x_ridge - 0.32) * k / max(1, ribs_front - 1)
                xe = xr * (x_eave / x_ridge)
                p0 = Vector((xe, y_eave, z_eave)) + n * off
                p1 = Vector((xr, y_ridge, z_ridge)) + n * off
                objs.append(C.beam_box("roof_rib", p0, p1, 0.07, 0.20, ridge_mat, up=tuple(n)))
    for sx in (-1, 1):
        dx = x_ridge - x_eave
        dz = z_ridge - z_eave
        L = math.hypot(dx, dz)
        n = Vector((sx * dz / L, 0.0, -dx / L))

        def P(t, yf):
            y0 = y_front + (y_ridge - y_front) * t
            y1 = y_back + (y_ridge - y_back) * t
            return Vector((sx * (x_eave + dx * t), y0 + (y1 - y0) * yf, z_eave + dz * t))

        for i in range(rows_side):
            t0 = (i / rows_side) * 0.97
            t1 = ((i + 1) / rows_side) * 0.97
            t_lo = t0 - lip / L
            off = i * step
            a = P(t_lo, 0.0) + n * off
            b = P(t_lo, 1.0) + n * off
            c = P(t1, 1.0) + n * off
            d = P(t1, 0.0) + n * off
            objs.append(C.slab_quad("roof_row", a, b, c, d, n, thickness, mats[i % len(mats)]))
    # Hip ridges from eave corners to ridge ends.
    for sx in (-1, 1):
        for sy, y_eave in ((-1, y_front), (1, y_back)):
            p0 = Vector((sx * (x_eave + 0.05), y_eave + sy * 0.05, z_eave + 0.10))
            p1 = Vector((sx * (x_ridge + 0.02), y_ridge, z_ridge + 0.10))
            objs.append(C.beam_box("hip_ridge", p0, p1, 0.18, 0.13, ridge_mat))
    top_z = z_ridge + nz_front * (rows_front - 1) * step - 0.02
    objs.append(ridge_tri("ridge_cap", x_ridge * 2.0 + 0.34, 0.36, 0.18, (0, y_ridge, top_z), ridge_mat))
    if finials:
        for sx in (-1, 1):
            fx = sx * (x_ridge + 0.14)
            objs.append(C.cyl("finial_base", 0.11 * finial_scale, 0.09 * finial_scale,
                              0.10 * finial_scale, (fx, y_ridge, top_z + 0.10), ridge_mat, sides=6))
            objs.append(C.cyl("finial_cone", 0.13 * finial_scale, 0.0, 0.30 * finial_scale,
                              (fx, y_ridge, top_z + 0.20 + 0.10 * finial_scale), ridge_mat, sides=6))


def add_window(objs, x, y, z, w=0.82, h=0.94, frame_mat="wood", shutter_mat="turmeric",
               open_mat="indigo_dark", sill=True):
    """Chunky shuttered window on a wall facing -Y. (x, z) is the window centre."""
    objs.append(C.box("win_frame", (w, 0.10, h), (x, y, z), frame_mat))
    objs.append(C.box("win_open", (w - 0.18, 0.06, h - 0.18), (x, y - 0.035, z), open_mat))
    sw = (w - 0.22) / 2.0
    for sx in (-1, 1):
        objs.append(C.box("win_shutter", (sw, 0.05, h - 0.22),
                          (x + sx * (sw / 2.0 + 0.015), y - 0.07, z), shutter_mat))
    if sill:
        objs.append(C.box("win_sill", (w + 0.12, 0.16, 0.08), (x, y - 0.03, z - h / 2.0 - 0.04), frame_mat))


def add_side_window(objs, x, y, z, w=0.82, h=0.94, frame_mat="wood", shutter_mat="turmeric",
                    open_mat="indigo_dark"):
    """Chunky shuttered window on a wall facing +X (the side the 3/4 camera sees)."""
    objs.append(C.box("swin_frame", (0.10, w, h), (x, y, z), frame_mat))
    objs.append(C.box("swin_open", (0.06, w - 0.18, h - 0.18), (x + 0.035, y, z), open_mat))
    sw = (w - 0.22) / 2.0
    for sy in (-1, 1):
        objs.append(C.box("swin_shutter", (0.05, sw, h - 0.22), (x + 0.07, y + sy * (sw / 2.0 + 0.015), z), shutter_mat))
    objs.append(C.box("swin_sill", (0.16, w + 0.12, 0.08), (x + 0.03, y, z - h / 2.0 - 0.04), frame_mat))


def flat_oct_x(name, x, y, z, r, mat):
    """Flat octagon in the YZ plane facing +X."""
    pts = [(x, y + math.cos(TAU * i / 8.0 + math.pi / 8.0) * r, z + math.sin(TAU * i / 8.0 + math.pi / 8.0) * r)
           for i in range(8)]
    return C.make_obj(name, pts, [tuple(range(8))], mat, recalc=False, flat=True)


def add_gable_vent(objs, x, y, z, r=0.22, ring_mat="turmeric", dark_mat="indigo_dark"):
    """Round vent on a gable wall facing +X."""
    objs.append(C.ring("gable_vent_ring", r, r + 0.08, 0.06, (x + 0.02, y, z), ring_mat, segs=8,
                       rot=(0, math.pi / 2.0, 0)))
    objs.append(flat_oct_x("gable_vent_dark", x + 0.03, y, z, r * 0.98, dark_mat))


def add_door_a(objs, x, y, base_z, w=1.2, h=1.95):
    """Painted indigo door with turmeric border, panels, diamonds and gold knob."""
    top = base_z + h
    # dark wood frame
    for sx in (-1, 1):
        objs.append(C.box("door_jamb", (0.14, 0.12, h), (x + sx * (w / 2.0 + 0.07), y, base_z + h / 2.0), "wood"))
    objs.append(C.box("door_lintel", (w + 0.30, 0.14, 0.16), (x, y, top + 0.08), "wood"))
    # leaf
    objs.append(C.box("door_leaf", (w, 0.08, h), (x, y, base_z + h / 2.0), "indigo"))
    fy = y - 0.045
    # turmeric border
    for sx in (-1, 1):
        objs.append(C.box("door_border_v", (0.06, 0.02, h - 0.12), (x + sx * (w / 2.0 - 0.06), fy, base_z + h / 2.0), "turmeric"))
    for sz, zz in ((1, base_z + 0.06), (-1, top - 0.06)):
        objs.append(C.box("door_border_h", (w - 0.12, 0.02, 0.06), (x, fy, zz), "turmeric"))
    # panels + diamonds
    for sx in (-1, 1):
        for zc in (base_z + 0.55, base_z + 1.35):
            objs.append(C.box("door_panel", (0.38, 0.03, 0.68), (x + sx * 0.27, fy - 0.01, zc), "indigo_dark"))
            d = 0.10
            px = x + sx * 0.27
            py = fy - 0.03
            pts = [(px, py, zc - d), (px + d, py, zc), (px, py, zc + d), (px - d, py, zc)]
            objs.append(C.make_obj("door_diamond", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    # knob
    objs.append(C.ico("door_knob", 0.055, (x + w / 2.0 - 0.17, fy - 0.04, base_z + 0.95), "gold", subdiv=0))


# ===========================================================================
# 1. house_tile_a
# ===========================================================================

def build_house_tile_a():
    objs = []
    # Plinth, step, porch floor (footprint 5.0 x 4.0)
    objs.append(C.box("plinth", (5.0, 4.0, 0.20), (0, 0, 0.10), "stone"))
    objs.append(C.box("step", (1.8, 0.20, 0.10), (0, -2.10, 0.05), "stone_dark"))
    objs.append(C.box("porch_floor", (4.9, 0.85, 0.03), (0, -1.575, 0.215), "terracotta_light"))
    # Enclosed room, front wall at y=-1.15, top at z=3.15
    objs.append(C.box("room", (5.0, 3.15, 2.95), (0, 0.425, 1.675), "limewash"))
    # Gables
    gable_wall(objs, 2.5, -2.3, 2.3, 3.15, 4.85, 0.12, "limewash")
    gable_wall(objs, -2.5, -2.3, 2.3, 3.15, 4.85, 0.12, "limewash")
    # Porch pillars: stone base, tapered wood shaft, capital
    for sx in (-1, 1):
        px = sx * 2.05
        objs.append(C.box("pillar_base", (0.36, 0.36, 0.20), (px, -1.82, 0.33), "stone_dark"))
        objs.append(C.tapered_box("pillar_shaft", 0.24, 0.24, 0.20, 0.20, 2.60, (px, -1.82, 0.43), "wood"))
        objs.append(C.box("pillar_cap", (0.34, 0.34, 0.14), (px, -1.82, 3.10), "wood"))
    # Front beam under roof
    objs.append(C.box("porch_beam", (5.0, 0.24, 0.24), (0, -1.82, 3.29), "wood"))
    # Door + windows
    add_door_a(objs, 0.0, -1.19, 0.23, 1.2, 1.95)
    add_window(objs, -1.65, -1.19, 1.65)
    add_window(objs, 1.65, -1.19, 1.65)
    # Right side window + round gable vent (seen from the 3/4 game angle)
    add_side_window(objs, 2.5, 0.40, 1.65, w=0.82, h=0.94, frame_mat="wood", shutter_mat="turmeric")
    add_gable_vent(objs, 2.5, 0.0, 3.95, r=0.20)
    # Roof
    add_gable_roof(objs, 2.8, -2.3, 2.3, 3.15, 4.85, rows=5, thickness=0.12, step=0.03,
                   lip=0.07, ribs=7, finials=True, finial_scale=0.9)
    # Rangoli + potted tulsi on the porch
    add_rangoli(objs, 0.0, -1.58, 0.23, 0.40, style="flower")
    add_pot(objs, (-1.72, -1.42, 0.23), s=0.72, plant=True)
    return [C.join_objs(objs, "house_tile_a")]


# ===========================================================================
# 2. house_tile_b
# ===========================================================================

def build_house_tile_b():
    objs = []
    # Plinth, step, porch floor (footprint 5.0 x 4.0)
    objs.append(C.box("plinth", (5.0, 4.0, 0.20), (0, 0, 0.10), "stone_dark"))
    objs.append(C.box("step", (1.8, 0.20, 0.10), (0, -2.10, 0.05), "stone"))
    objs.append(C.box("porch_floor", (4.9, 0.88, 0.03), (0, -1.56, 0.215), "terracotta_light"))
    # Enclosed room, front wall at y=-1.10, top at z=3.20, turmeric walls
    objs.append(C.box("room", (5.0, 3.10, 3.0), (0, 0.45, 1.70), "turmeric"))
    # Limewash corner pilasters + top band on the front
    for sx in (-1, 1):
        objs.append(C.box("pilaster", (0.30, 0.08, 3.0), (sx * 2.35, -1.14, 1.70), "limewash"))
    objs.append(C.box("front_band", (4.4, 0.07, 0.22), (0, -1.135, 3.05), "limewash"))
    # (Hipped roof: no gable walls needed.)
    # Round wooden pillars on stone bases
    for sx in (-1, 1):
        px = sx * 2.05
        objs.append(C.box("pillar_base", (0.36, 0.36, 0.20), (px, -1.82, 0.33), "stone"))
        objs.append(C.cyl("pillar_shaft", 0.125, 0.10, 2.62, (px, -1.82, 0.43), "wood", sides=8))
        objs.append(C.box("pillar_cap", (0.34, 0.34, 0.14), (px, -1.82, 3.15), "wood"))
    objs.append(C.box("porch_beam", (5.0, 0.24, 0.24), (0, -1.82, 3.34), "wood"))
    # Arched doorway: limewash arch frame, indigo door leaf, turmeric panels
    dx, dy, base_z = 0.0, -1.16, 0.23
    arch_cz = 1.55          # spring line of the arch
    r_in, r_out = 0.60, 0.74
    # jambs
    for sx in (-1, 1):
        objs.append(C.box("arch_jamb", (r_out - r_in, 0.14, arch_cz - base_z),
                          (dx + sx * (r_in + r_out) / 2.0, dy, (base_z + arch_cz) / 2.0), "limewash"))
    # arch frame (half ring in XZ plane, facing -Y)
    objs.append(C.ring("arch_frame", r_in, r_out, 0.14, (dx, dy, arch_cz), "limewash", segs=8,
                       rot=(math.pi / 2.0, 0, 0), arc_start=0.0, arc_end=math.pi))
    # door leaf: rectangle + half disc
    objs.append(C.box("door_leaf", (2 * r_in, 0.08, arch_cz - base_z),
                      (dx, dy, (base_z + arch_cz) / 2.0), "indigo"))
    half = [(math.cos(math.pi * i / 8.0) * r_in, math.sin(math.pi * i / 8.0) * r_in) for i in range(9)]
    objs.append(C.prism("door_arch", half, 0.08, (dx, dy + 0.04, arch_cz), "indigo",
                        rot=(math.pi / 2.0, 0, 0), centered=True))
    # turmeric border + panels on the door front
    fy = dy - 0.045
    for sx in (-1, 1):
        objs.append(C.box("door_border_v", (0.06, 0.02, arch_cz - base_z - 0.10),
                          (dx + sx * (r_in - 0.06), fy, (base_z + arch_cz) / 2.0), "turmeric"))
        objs.append(C.box("door_panel", (0.34, 0.03, 0.62),
                          (dx + sx * 0.25, fy - 0.01, base_z + 0.52), "indigo_dark"))
        d = 0.09
        px, py, zc = dx + sx * 0.25, fy - 0.03, base_z + 0.52
        pts = [(px, py, zc - d), (px + d, py, zc), (px, py, zc + d), (px - d, py, zc)]
        objs.append(C.make_obj("door_diamond", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    # arch fan: turmeric half-ring + hub on the door top
    objs.append(C.ring("door_fan", 0.22, 0.46, 0.03, (dx, fy - 0.01, arch_cz), "turmeric", segs=8,
                       rot=(math.pi / 2.0, 0, 0), arc_start=0.0, arc_end=math.pi))
    objs.append(C.ico("door_fan_hub", 0.07, (dx, fy - 0.02, arch_cz + 0.02), "turmeric", subdiv=0))
    objs.append(C.ico("door_knob", 0.055, (dx + 0.38, fy - 0.04, base_z + 0.95), "gold", subdiv=0))
    # Windows: limewash frame, indigo shutters
    add_window(objs, -1.65, -1.14, 1.62, w=0.78, h=0.86, frame_mat="limewash", shutter_mat="indigo")
    add_window(objs, 1.65, -1.14, 1.62, w=0.78, h=0.86, frame_mat="limewash", shutter_mat="indigo")
    # Right side window (seen from the 3/4 game angle)
    add_side_window(objs, 2.5, 0.45, 1.62, w=0.78, h=0.86, frame_mat="limewash", shutter_mat="indigo")
    # Hipped Mangalore-tile roof
    add_hipped_roof(objs, 2.8, -2.3, 2.3, 1.35, 3.20, 4.90, rows_front=5, rows_side=4,
                    thickness=0.12, step=0.03, lip=0.07, ribs_front=5, finials=True, finial_scale=0.9)
    # Rangoli + two potted plants
    add_rangoli(objs, 0.0, -1.56, 0.23, 0.40, style="ring")
    add_pot(objs, (-1.72, -1.42, 0.23), s=0.70, plant=True)
    add_pot(objs, (1.72, -1.42, 0.23), s=0.70, plant=True)
    return [C.join_objs(objs, "house_tile_b")]


# ===========================================================================
# 3. grain_store (hero building, separate child object "door")
# ===========================================================================

def build_grain_store():
    """Hero granary / merchant's store: 8.0 x 4.5 footprint, 5.2 m walls, 8.0 m ridge,
    thick stone base, big double door in the middle (separate child object 'door'),
    shuttered windows, hanging weighing scales, hanging grain sheaf, sacks and grain pots."""
    body = []
    W, D = 8.0, 4.5
    # --- Thick stone base (z 0 - 0.5) ---
    body.append(C.box("stone_base", (W, D, 0.50), (0, 0, 0.25), "stone"))
    body.append(C.box("base_course", (W + 0.08, D + 0.08, 0.18), (0, 0, 0.09), "stone_dark"))
    body.append(C.box("base_ledge", (W + 0.06, D + 0.06, 0.10), (0, 0, 0.45), "stone_light"))
    for jx in (-3.2, -2.4, -1.6, -0.8, 0.0, 0.8, 1.6, 2.4, 3.2):
        body.append(C.box("base_joint", (0.05, 0.02, 0.22), (jx, -2.26, 0.29), "stone_dark"))
    # Two chunky stone steps in front of the door (within the 0.25 m gap before the plaza)
    body.append(C.box("step_low", (3.2, 0.125, 0.17), (0, -2.4375, 0.085), "stone"))
    body.append(C.box("step_high", (3.2, 0.125, 0.34), (0, -2.3125, 0.17), "stone"))
    body.append(C.box("step_nose_low", (3.2, 0.05, 0.04), (0, -2.475, 0.15), "stone_dark"))
    body.append(C.box("step_nose_high", (3.2, 0.05, 0.04), (0, -2.35, 0.32), "stone_dark"))
    # --- Hollow limewash shell (z 0.5 - 5.2) so the open door reveals a dark interior ---
    body.append(C.box("back_wall", (W, 0.20, 4.7), (0, 2.15, 2.85), "limewash"))
    body.append(C.box("left_wall", (0.20, D, 4.7), (-3.9, 0, 2.85), "limewash"))
    body.append(C.box("right_wall", (0.20, D, 4.7), (3.9, 0, 2.85), "limewash"))
    body.append(C.box("front_left", (2.5, 0.20, 4.7), (-2.75, -2.15, 2.85), "limewash"))
    body.append(C.box("front_right", (2.5, 0.20, 4.7), (2.75, -2.15, 2.85), "limewash"))
    body.append(C.box("front_above_door", (3.0, 0.20, 1.3), (0, -2.15, 4.55), "limewash"))
    # Dark interior backdrop + interior sacks visible when the door slides up
    body.append(C.box("interior_dark", (7.4, 0.10, 4.2), (0, 1.30, 2.60), "indigo_dark"))
    for (sx, sy, ss) in ((-0.9, -1.2, 0.90), (0.0, -1.4, 0.85), (0.9, -1.1, 0.90),
                         (-0.4, -0.55, 0.85), (0.5, -0.45, 0.80)):
        add_sack(body, (sx, sy, 0.50), s=ss)
    # Turmeric dado bands on both front wall sections
    for sx in (-1, 1):
        body.append(C.box("dado", (2.5, 0.04, 0.16), (sx * 2.75, -2.26, 0.62), "turmeric"))
    # Dark wood corner posts + top beam
    for sx in (-1, 1):
        body.append(C.box("corner_post", (0.26, 0.10, 4.7), (sx * 3.87, -2.28, 2.85), "wood"))
    body.append(C.box("top_beam", (W, 0.12, 0.24), (0, -2.28, 5.08), "wood"))
    # Gable walls closing both ends of the roof (limewash triangles)
    gable_wall(body, 4.0, -2.55, 2.55, 5.2, 8.0, 0.20, "limewash")
    gable_wall(body, -4.0, -2.55, 2.55, 5.2, 8.0, 0.20, "limewash")
    # Side dado bands + right side window + round gable vent (camera side)
    for sx in (-1, 1):
        body.append(C.box("side_dado", (0.04, D, 0.16), (sx * 4.02, 0, 0.62), "turmeric"))
    add_side_window(body, 4.0, 0.30, 2.60, w=1.0, h=1.3, frame_mat="wood", shutter_mat="turmeric")
    add_gable_vent(body, 4.0, 0.0, 6.35, r=0.28)
    # --- Central big double door frame (opening 2.6 x 3.1 m, z 0.5-3.6) ---
    for sx in (-1, 1):
        body.append(C.box("door_jamb", (0.20, 0.26, 3.1), (sx * 1.40, -2.19, 2.05), "wood"))
    body.append(C.box("door_lintel", (3.4, 0.26, 0.30), (0, -2.19, 3.75), "wood"))
    body.append(C.box("door_track", (3.8, 0.10, 0.07), (0, -2.31, 3.935), "wood"))
    # Sign board above the door (turmeric, dark wood frame, bold wheat-sheaf emblem)
    body.append(C.box("sign_board", (4.0, 0.08, 0.46), (0, -2.30, 4.26), "turmeric"))
    for zz in (3.99, 4.53):
        body.append(C.box("sign_frame_h", (4.12, 0.10, 0.06), (0, -2.31, zz), "wood"))
    for xx in (-2.03, 2.03):
        body.append(C.box("sign_frame_v", (0.06, 0.10, 0.42), (xx, -2.31, 4.26), "wood"))
    body.append(C.box("emblem_stem", (0.06, 0.04, 0.34), (0, -2.35, 4.26), "wood"))
    for zz in (4.17, 4.25, 4.33):
        for k in (-1, 1):
            body.append(C.beam_box("emblem_grain", (0, -2.35, zz - 0.02),
                                   (k * 0.17, -2.35, zz + 0.08), 0.06, 0.04, "wood"))
    body.append(C.beam_box("emblem_tip", (0, -2.35, 4.35), (0, -2.35, 4.45), 0.06, 0.04, "wood"))
    # --- Shuttered windows on both sides ---
    add_window(body, -3.10, -2.25, 2.55, w=1.15, h=1.50, frame_mat="wood", shutter_mat="turmeric")
    add_window(body, 3.10, -2.25, 2.55, w=1.15, h=1.50, frame_mat="wood", shutter_mat="turmeric")
    # --- Hanging pair of weighing scales (right of the door, x=+2.0) ---
    scx, scy = 2.0, -2.58
    body.append(C.beam_box("scale_bracket", (scx, -2.25, 3.85), (scx, -2.68, 3.85), 0.10, 0.10, "wood"))
    body.append(C.beam_box("scale_brace", (scx, -2.25, 3.55), (scx, -2.58, 3.85), 0.07, 0.07, "wood"))
    body.append(C.beam_cyl("scale_chain", (scx, scy, 3.85), (scx, scy, 3.18), 0.025, 0.025, "gold", sides=5))
    beam_l = (scx - 0.40, scy, 3.20)
    beam_r = (scx + 0.40, scy, 3.14)
    body.append(C.beam_box("scale_beam", beam_l, beam_r, 0.055, 0.055, "gold"))
    for (px, bz, pan_top) in ((beam_l[0], beam_l[2], 2.56), (beam_r[0], beam_r[2], 2.50)):
        # shallow gold pan
        body.append(C.cyl("scale_pan", 0.10, 0.19, 0.09, (px, scy, pan_top - 0.09), "gold",
                          sides=8, cap_bottom=True, cap_top=False))
        body.append(C.cyl("scale_pan_in", 0.15, 0.15, 0.02, (px, scy, pan_top - 0.04), "gold",
                          sides=8, cap_bottom=False, cap_top=True))
        for k in range(3):
            a = k * TAU / 3.0 + 0.5
            rim = (px + math.cos(a) * 0.17, scy + math.sin(a) * 0.17, pan_top)
            body.append(C.beam_cyl("scale_rope", (px, scy, bz), rim, 0.016, 0.016, "sack_dark", sides=4))
    # --- Hanging bundle of grain stalks (left of the door, x=-2.0) ---
    gx, gy = -2.0, -2.46
    body.append(C.beam_cyl("sheaf_peg", (gx, -2.25, 3.55), (gx, -2.52, 3.55), 0.045, 0.04, "wood", sides=6))
    body.append(C.beam_cyl("sheaf_tie", (gx, gy, 3.55), (gx, gy, 3.30), 0.03, 0.03, "sack_dark", sides=5))
    for dx in (-0.18, -0.09, 0.0, 0.09, 0.18):
        body.append(C.beam_box("sheaf_stalk", (gx + dx * 0.25, gy, 3.34), (gx + dx, gy, 2.62),
                               0.06, 0.05, "turmeric" if dx != 0.0 else "gold"))
    body.append(C.box("sheaf_band", (0.26, 0.08, 0.07), (gx, gy, 3.27), "sack_dark"))
    # --- Big Mangalore-tile gable roof: 8.8 x 5.1, eave 5.2, ridge 8.0 ---
    add_gable_roof(body, 4.4, -2.55, 2.55, 5.2, 8.0, rows=7, thickness=0.16, step=0.04,
                   lip=0.08, ribs=11, finials=True, finial_scale=1.4)
    # --- Central dormer with round window ---
    dx = 0.0
    dy_front = -1.45
    z_base, z_eave_d, z_ridge_d = 6.10, 7.00, 7.50
    body.append(C.box("dormer_front", (1.60, 0.14, z_eave_d - z_base), (dx, dy_front, (z_base + z_eave_d) / 2.0), "limewash"))
    gpts = [(dx - 0.80, dy_front - 0.07, z_eave_d), (dx + 0.80, dy_front - 0.07, z_eave_d), (dx, dy_front - 0.07, z_ridge_d)]
    gv = gpts + [(x, y + 0.14, z) for x, y, z in gpts]
    body.append(C.make_obj("dormer_gable", gv, [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "limewash"))
    body.append(C.ring("dormer_ring", 0.24, 0.34, 0.08, (dx, dy_front - 0.10, 6.55), "turmeric", segs=8,
                       rot=(math.pi / 2.0, 0, 0)))
    body.append(C.cyl("dormer_glass", 0.25, 0.25, 0.04, (dx, dy_front - 0.06, 6.55), "indigo_dark", sides=8,
                      rot=(math.pi / 2.0, 0, 0)))
    y_back_d = -0.42
    for sx in (-1, 1):
        p_ridge0 = Vector((dx, dy_front - 0.16, z_ridge_d))
        p_ridge1 = Vector((dx, y_back_d, z_ridge_d))
        p_eave0 = Vector((dx + sx * 0.95, dy_front - 0.16, z_eave_d))
        p_eave1 = Vector((dx + sx * 0.95, y_back_d, z_eave_d))
        n = Vector((sx * (z_ridge_d - z_eave_d), 0.0, 0.95)).normalized()
        for k in range(2):
            t0, t1 = k / 2.0, (k + 1) / 2.0
            a = p_eave0.lerp(p_ridge0, t0) + n * (k * 0.035)
            b = p_eave1.lerp(p_ridge1, t0) + n * (k * 0.035)
            c = p_eave1.lerp(p_ridge1, t1) + n * (k * 0.035)
            d = p_eave0.lerp(p_ridge0, t1) + n * (k * 0.035)
            body.append(C.slab_quad("dormer_roof", a, b, c, d, n, 0.12, ("terracotta", "terracotta_light")[k]))
    body.append(ridge_tri("dormer_ridge", 1.34, 0.28, 0.16, (dx, -1.03, 7.47), "terracotta_dark",
                          rot=(0, 0, math.pi / 2.0)))
    # --- Sacks: big stack on the right (camera side), stack on the left ---
    add_sack(body, (4.55, -2.00, 0.0), s=1.00, rot_z=0.15)
    add_sack(body, (4.60, -1.30, 0.0), s=0.96, rot_z=-0.10)
    add_sack(body, (4.50, -0.60, 0.0), s=0.98, rot_z=0.20)
    add_sack(body, (4.55, -1.65, 0.50), s=0.85, rot_z=0.35)
    add_sack(body, (4.55, -0.95, 0.50), s=0.85, rot_z=-0.25)
    add_sack(body, (4.55, -1.30, 0.98), s=0.75, rot_z=0.10)
    add_sack(body, (-4.55, -1.90, 0.0), s=0.98, rot_z=-0.15)
    add_sack(body, (-4.60, -1.20, 0.0), s=0.95, rot_z=0.10)
    add_sack(body, (-4.50, -0.55, 0.0), s=0.96, rot_z=0.20)
    add_sack(body, (-4.55, -1.55, 0.50), s=0.84, rot_z=0.30)
    add_sack(body, (-4.55, -0.85, 0.48), s=0.80, rot_z=-0.20)
    # --- Grain pots: two flanking the door, two at the front corners ---
    add_grain_pot(body, (-1.95, -2.32, 0.0), s=0.85)
    add_grain_pot(body, (1.95, -2.32, 0.0), s=0.85)
    add_grain_pot(body, (-4.55, -2.15, 0.0), s=1.15)
    add_grain_pot(body, (4.55, -2.15, 0.0), s=1.15)

    # Root empty + body + separate sliding double door child.
    root = bpy.data.objects.new("grain_store", None)
    bpy.context.scene.collection.objects.link(root)
    body_obj = C.join_objs(body, "body")
    body_obj.parent = root

    # Double door leaf built in local coords: x[-1.3,1.3], y[-0.07,0.07], z[0,3.1].
    # Sliding it up 3.1 m (the game's open_store tween) clears the opening exactly.
    d = []
    d.append(C.box("leaf", (2.6, 0.14, 3.1), (0, 0, 1.55), "indigo"))
    # dark wood border + central seam
    for sx in (-1, 1):
        d.append(C.box("border_v", (0.14, 0.04, 3.1), (sx * 1.23, -0.075, 1.55), "wood"))
    for zz in (0.07, 3.03):
        d.append(C.box("border_h", (2.32, 0.04, 0.14), (0, -0.075, zz), "wood"))
    d.append(C.box("seam", (0.08, 0.04, 2.82), (0, -0.075, 1.55), "wood"))
    # turmeric bands
    for zz in (1.03, 2.07):
        d.append(C.box("band", (2.32, 0.035, 0.10), (0, -0.08, zz), "turmeric"))
    # two leaves x three panels with gold studs
    for sx in (-1, 1):
        for zc in (0.52, 1.55, 2.58):
            d.append(C.box("panel", (0.86, 0.03, 0.72), (sx * 0.64, -0.08, zc), "indigo_dark"))
            pts = [(sx * 0.64 + math.cos(math.pi * i / 4.0) * 0.12, -0.10, zc + math.sin(math.pi * i / 4.0) * 0.12) for i in range(8)]
            d.append(C.make_obj("stud", pts, [tuple(range(8))], "gold", recalc=False, flat=True))
    # gold ring handles, one per leaf
    for sx in (-1, 1):
        d.append(C.torus("ring_handle", 0.16, 0.04, (sx * 0.22, -0.13, 1.55), "gold", major_segs=8, minor_segs=4,
                         rot=(math.pi / 2.0, 0, 0)))
        d.append(C.ico("ring_boss", 0.06, (sx * 0.22, -0.11, 1.75), "gold", subdiv=0))
    door_obj = C.join_objs(d, "door")
    door_obj.location = (0.0, -2.38, 0.50)
    door_obj.parent = root
    return [root]


# ===========================================================================
# 4 & 5. bridge_fixed / bridge_broken
# ===========================================================================

def _bridge_posts(objs, broken=False):
    """Posts at x=+-1.05, y=-1.35, 0, +1.35. Origin is deck top centre (z=0)."""
    for sx in (-1, 1):
        for y in (-1.35, 1.35):
            objs.append(C.box("post", (0.20, 0.20, 1.50), (sx * 1.05, y, 0.20), "wood"))
            objs.append(C.cyl("post_cap", 0.17, 0.0, 0.16, (sx * 1.05, y, 0.95), "wood_light", sides=4,
                              rot=(0, 0, math.pi / 4.0)))
            objs.append(C.box("lashing", (0.26, 0.26, 0.08), (sx * 1.05, y, 0.86), "sack"))
    if not broken:
        for sx in (-1, 1):
            objs.append(C.box("post", (0.20, 0.20, 1.50), (sx * 1.05, 0.0, 0.20), "wood"))
            objs.append(C.cyl("post_cap", 0.17, 0.0, 0.16, (sx * 1.05, 0.0, 0.95), "wood_light", sides=4,
                              rot=(0, 0, math.pi / 4.0)))
            objs.append(C.box("lashing", (0.26, 0.26, 0.08), (sx * 1.05, 0.0, 0.86), "sack"))
    else:
        # left middle post snapped short, right middle post leaning and snapped
        objs.append(C.box("post_stump", (0.20, 0.20, 0.80), (-1.05, 0.0, -0.15), "wood"))
        objs.append(C.cyl("stump_splinter", 0.12, 0.0, 0.22, (-1.05, 0.0, 0.25), "wood_light", sides=4,
                          rot=(0.15, 0.1, 0.4)))
        objs.append(C.beam_box("post_leaning", (1.05, 0.0, -0.55), (1.14, 0.08, 0.38), 0.20, 0.20, "wood"))
        objs.append(C.cyl("leaning_splinter", 0.11, 0.0, 0.20, (1.14, 0.08, 0.38), "wood_light", sides=4,
                          rot=(0.2, 0.3, 0.2)))


def build_bridge_fixed():
    objs = []
    # Stringers under the deck
    for sx in (-1, 1):
        objs.append(C.beam_box("stringer", (sx * 0.85, -1.5, -0.19), (sx * 0.85, 1.5, -0.19), 0.18, 0.18, "wood"))
    # Cross beams under the deck
    for y in (-1.35, 0.0, 1.35):
        objs.append(C.beam_box("cross_beam", (-1.12, y, -0.27), (1.12, y, -0.27), 0.16, 0.16, "wood"))
    # 8 planks across the span, top at z=0
    gap = 0.045
    plank = (3.0 - 7 * gap) / 8.0
    for i in range(8):
        yc = -1.5 + plank / 2.0 + i * (plank + gap)
        objs.append(C.box("plank", (2.4, plank, 0.12), (0, yc, -0.06),
                          "wood_light" if i % 2 == 0 else "wood_mid"))
    _bridge_posts(objs, broken=False)
    # Top and mid rails, set slightly outboard of the posts so they read from the front
    for sx in (-1, 1):
        rx = sx * 1.13
        objs.append(C.beam_box("top_rail", (rx, -1.45, 0.88), (rx, 1.45, 0.88), 0.14, 0.14, "wood"))
        objs.append(C.beam_box("mid_rail", (rx, -1.45, 0.46), (rx, 1.45, 0.46), 0.11, 0.10, "wood_light"))
        # diagonal braces at the corner posts
        for sy in (-1, 1):
            objs.append(C.beam_box("brace", (sx * 1.05, sy * 1.35, 0.70), (sx * 1.05, sy * 1.05, 0.02), 0.08, 0.08, "wood_light"))
    return [C.join_objs(objs, "bridge_fixed")]


def build_bridge_broken():
    objs = []
    # Near (north, +Y) stub: y from +0.3 to +1.5; far (south, -Y) stub: y from -1.5 to -0.7
    for sx in (-1, 1):
        objs.append(C.beam_box("stringer_n", (sx * 0.85, 0.30, -0.19), (sx * 0.85, 1.5, -0.19), 0.18, 0.18, "wood"))
        objs.append(C.beam_box("stringer_s", (sx * 0.85, -1.5, -0.19), (sx * 0.85, -0.70, -0.19), 0.18, 0.18, "wood"))
    for y in (-1.35, 1.35):
        objs.append(C.beam_box("cross_beam", (-1.12, y, -0.27), (1.12, y, -0.27), 0.16, 0.16, "wood"))
    # Near stub planks: 4 planks over 1.2 m
    gap = 0.045
    plank = (1.2 - 3 * gap) / 4.0
    for i in range(4):
        yc = 0.30 + plank / 2.0 + i * (plank + gap)
        objs.append(C.box("plank_n", (2.4, plank, 0.12), (0, yc, -0.06),
                          "wood_light" if i % 2 == 0 else "wood_mid"))
    # Far stub planks: 3 planks over 0.8 m
    plank2 = (0.8 - 2 * gap) / 3.0
    for i in range(3):
        yc = -1.5 + plank2 / 2.0 + i * (plank2 + gap)
        objs.append(C.box("plank_s", (2.4, plank2, 0.12), (0, yc, -0.06),
                          "wood_light" if i % 2 == 0 else "wood_mid"))
    # Broken planks hanging into the gap
    objs.append(C.beam_box("broken_plank_a", (-0.95, 0.32, -0.04), (-0.95, -0.12, -0.42), 0.30, 0.10, "wood_light"))
    objs.append(C.beam_box("broken_plank_b", (0.55, 0.32, -0.04), (0.60, -0.05, -0.30), 0.28, 0.10, "wood_mid"))
    objs.append(C.beam_box("broken_plank_c", (0.20, -0.72, -0.04), (0.25, -0.35, -0.34), 0.30, 0.10, "wood_light"))
    objs.append(C.beam_box("broken_stringer", (0.85, 0.30, -0.19), (0.80, -0.25, -0.72), 0.18, 0.18, "wood"))
    _bridge_posts(objs, broken=True)
    # Rails on the stubs, outboard of the posts
    for sx in (-1, 1):
        rx = sx * 1.13
        objs.append(C.beam_box("top_rail_n", (rx, 0.38, 0.88), (rx, 1.45, 0.88), 0.14, 0.14, "wood"))
        objs.append(C.beam_box("mid_rail_n", (rx, 0.38, 0.46), (rx, 1.45, 0.46), 0.11, 0.10, "wood_light"))
        objs.append(C.beam_box("top_rail_s", (rx, -1.45, 0.88), (rx, -0.78, 0.88), 0.14, 0.14, "wood"))
        objs.append(C.beam_box("mid_rail_s", (rx, -1.45, 0.46), (rx, -0.78, 0.46), 0.11, 0.10, "wood_light"))
    # Broken rail hanging down on the right, dangling rope on the left
    objs.append(C.beam_box("broken_rail", (1.13, 0.36, 0.88), (1.08, -0.22, 0.30), 0.12, 0.12, "wood"))
    objs.append(C.beam_cyl("dangling_rope", (-1.13, 0.36, 0.86), (-1.06, 0.02, 0.12), 0.035, 0.03, "sack", sides=5))
    return [C.join_objs(objs, "bridge_broken")]


# ===========================================================================
# 6. cart_bullock
# ===========================================================================

def build_cart_bullock():
    objs = []
    # Big spoked wheels: centre z=0.64, radius 0.64, at x=+-0.84, axle along X.
    # The wheel tops rise above the side rails so they read from the front too.
    for sx in (-1, 1):
        wx = sx * 0.84
        objs.append(C.ring("wheel_rim", 0.52, 0.64, 0.16, (wx, 0, 0.64), "wood_mid", segs=10,
                           rot=(0, math.pi / 2.0, 0)))
        for k in range(8):
            a = k * TAU / 8.0
            p0 = (wx, 0.10 * math.cos(a), 0.64 + 0.10 * math.sin(a))
            p1 = (wx, 0.53 * math.cos(a), 0.64 + 0.53 * math.sin(a))
            objs.append(C.beam_box("spoke", p0, p1, 0.08, 0.08, "wood_light", up=(1, 0, 0)))
        objs.append(C.cyl("hub", 0.14, 0.14, 0.26, (wx - sx * 0.13, 0, 0.64), "wood", sides=8,
                          rot=(0, math.pi / 2.0, 0)))
        objs.append(C.cyl("hub_cap", 0.08, 0.08, 0.04, (wx + sx * 0.13, 0, 0.64), "turmeric", sides=8,
                          rot=(0, math.pi / 2.0, 0)))
    # Axle
    objs.append(C.beam_cyl("axle", (-0.95, 0, 0.64), (0.95, 0, 0.64), 0.07, 0.07, "wood", sides=6))
    # Bed + rails
    objs.append(C.box("bed", (1.5, 1.1, 0.14), (0, 0, 0.86), "wood_light"))
    for sx in (-1, 1):
        objs.append(C.box("side_rail", (0.08, 1.1, 0.24), (sx * 0.71, 0, 1.05), "wood"))
    for sy in (-1, 1):
        objs.append(C.box("end_board", (1.42, 0.08, 0.16), (0, sy * 0.51, 1.01), "wood"))
    # Shafts + yoke (front = -Y)
    for sx in (-1, 1):
        objs.append(C.beam_box("shaft", (sx * 0.42, -0.52, 0.86), (sx * 0.42, -1.95, 0.74), 0.08, 0.08, "wood"))
    objs.append(C.beam_box("yoke", (-0.60, -1.90, 0.74), (0.60, -1.90, 0.74), 0.09, 0.09, "wood"))
    objs.append(C.torus("yoke_rope", 0.11, 0.028, (0.0, -1.90, 0.59), "sack", major_segs=8, minor_segs=4,
                        rot=(math.pi / 2.0, 0, 0)))
    # Sacks on the bed
    add_sack(objs, (-0.33, 0.02, 0.93), s=0.72, rot_z=0.12)
    add_sack(objs, (0.33, 0.02, 0.93), s=0.72, rot_z=-0.10)
    add_sack(objs, (0.0, 0.0, 1.30), s=0.66, rot_z=0.30)
    return [C.join_objs(objs, "cart_bullock")]


# ===========================================================================
# 7. banyan
# ===========================================================================

def build_banyan():
    objs = []
    # Stone platform: two octagonal tiers + front step
    objs.append(C.cyl("platform_low", 1.95, 1.95, 0.26, (0, 0, 0), "stone_dark", sides=8, phase=math.pi / 8.0))
    objs.append(C.cyl("platform_high", 1.62, 1.62, 0.16, (0, 0, 0.26), "stone", sides=8, phase=math.pi / 8.0))
    objs.append(C.box("platform_step", (0.9, 0.36, 0.14), (0, -1.98, 0.07), "stone_dark"))
    # Trunk + buttress roots
    objs.append(C.cyl("trunk", 0.90, 0.55, 2.95, (0, 0, 0.42), "wood_light", sides=8, phase=math.pi / 8.0))
    for k in range(6):
        a = k * TAU / 6.0 + 0.3
        ca, sa = math.cos(a), math.sin(a)
        objs.append(C.beam_box("buttress", (ca * 0.45, sa * 0.45, 1.05), (ca * 1.28, sa * 1.28, 0.42),
                               0.30, 0.42, "wood_light", w1=0.46, h1=0.26))
    # Branches
    for (ex, ey, ez) in ((2.1, 1.5, 4.0), (-2.1, 1.5, 4.0), (2.1, -1.5, 4.0), (-2.1, -1.5, 4.0), (0.2, 0.1, 4.4)):
        objs.append(C.beam_cyl("branch", (0.0, 0.0, 3.05), (ex, ey, ez), 0.34, 0.16, "wood_light", sides=6))
    # Wide lumpy crown, 7 x 7 footprint, top at 5.5
    crown = [
        ((0.0, 0.0, 4.30), (2.30, 2.20, 1.00), 1, "leaf", (0.0, 0.0, 0.3)),
        ((-1.90, -1.50, 4.05), (1.45, 1.40, 0.85), 1, "leaf", (0.2, 0.1, 0.7)),
        ((1.90, -1.50, 4.10), (1.45, 1.40, 0.90), 1, "leaf_light", (-0.1, 0.2, 1.1)),
        ((-1.80, 1.60, 4.20), (1.50, 1.40, 0.90), 1, "leaf_dark", (0.1, -0.2, 0.4)),
        ((1.80, 1.60, 4.15), (1.50, 1.40, 0.90), 1, "leaf_dark", (-0.2, 0.1, 0.9)),
        ((-2.20, 0.0, 4.25), (1.30, 1.50, 0.85), 1, "leaf_dark", (0.15, 0.15, 0.2)),
        ((2.20, 0.0, 4.30), (1.30, 1.50, 0.85), 1, "leaf", (-0.15, 0.1, 0.6)),
        ((0.30, -0.20, 5.00), (1.70, 1.60, 0.55), 1, "leaf_light", (0.1, 0.15, 0.5)),
        ((-0.90, 0.60, 4.95), (1.30, 1.30, 0.50), 0, "leaf", (0.2, -0.1, 0.8)),
    ]
    for loc, sc, sub, mat, rot in crown:
        objs.append(C.ico("crown", 1.0, loc, mat, subdiv=sub, scale=sc, rot=rot))
    # Hanging roots (pale tan), some reaching the platform, some dangling
    roots = [
        (-1.60, -1.20, 3.70, 0.45), (-2.20, -0.40, 3.80, 1.60), (-1.20, -2.00, 3.60, 0.45),
        (1.50, -1.50, 3.70, 0.45), (2.30, -0.50, 3.80, 1.80), (1.00, -2.20, 3.60, 1.10),
        (-0.40, -2.30, 3.60, 2.00), (0.50, 2.20, 3.70, 0.45), (-2.00, 1.20, 3.70, 1.30),
        (2.00, 1.30, 3.70, 0.45), (0.20, -1.50, 3.50, 2.30), (-0.90, 1.90, 3.60, 1.00),
        (-2.45, -0.95, 3.70, 0.45), (2.55, -0.90, 3.70, 1.25),
    ]
    for (x, y, z0, z1) in roots:
        objs.append(C.beam_cyl("hang_root", (x, y, z0), (x * 0.97, y * 0.97, z1), 0.075, 0.035, "sack", sides=5))
    # Small offering pot on the platform
    add_pot(objs, (0.62, -1.30, 0.42), s=0.72, plant=True)
    return [C.join_objs(objs, "banyan")]


# ===========================================================================
# 8. stepwell
# ===========================================================================

def build_stepwell():
    """Square stepped tank (kalyani): outer 4.4 x 4.0, low rim walls 0.72 high with
    corner posts to 0.90. Two step rings descend on all four sides to a central
    water pool (2.02 x 1.62). Footprint matches the grey box; nothing protrudes."""
    objs = []
    # --- Low rim walls (thickness 0.25, height 0.72) ---
    # Base course z 0-0.14
    for sy in (-1, 1):
        objs.append(C.box("rim_base_ns", (4.4, 0.25, 0.14), (0, sy * 1.875, 0.07), "stone_dark"))
    for sx in (-1, 1):
        objs.append(C.box("rim_base_ew", (0.25, 3.5, 0.14), (sx * 2.075, 0, 0.07), "stone_dark"))
    # Main walls z 0.14-0.62
    for sy in (-1, 1):
        objs.append(C.box("rim_wall_ns", (4.36, 0.25, 0.48), (0, sy * 1.875, 0.38), "stone"))
    for sx in (-1, 1):
        objs.append(C.box("rim_wall_ew", (0.25, 3.46, 0.48), (sx * 2.075, 0, 0.38), "stone"))
    # Cap course z 0.62-0.72, overhanging inward by 0.04
    for sy in (-1, 1):
        objs.append(C.box("rim_cap_ns", (4.4, 0.29, 0.10), (0, sy * 1.855, 0.67), "stone_dark"))
    for sx in (-1, 1):
        objs.append(C.box("rim_cap_ew", (0.29, 3.5, 0.10), (sx * 2.055, 0, 0.67), "stone_dark"))
    # Corner posts to z=0.90 (caps stay inside the 4.4 x 4.0 footprint)
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs.append(C.box("corner_post", (0.42, 0.42, 0.82), (sx * 1.95, sy * 1.75, 0.41), "stone_dark"))
            objs.append(C.box("corner_cap", (0.50, 0.50, 0.08), (sx * 1.95, sy * 1.75, 0.86), "stone"))
    # --- Two step rings on all four sides, descending to the central pool ---
    # (outer half-extents, inner half-extents, top height, material)
    rings = [
        ((1.91, 1.71), (1.46, 1.26), 0.50, "stone"),
        ((1.46, 1.26), (1.01, 0.81), 0.28, "stone_light"),
    ]
    for (ox, oy), (ix, iy), top, mat in rings:
        # S, N, W, E boxes forming a rectangular step ring
        objs.append(C.box("step_s", (2 * ox, oy - iy, top), (0, -(oy + iy) / 2.0, top / 2.0), mat))
        objs.append(C.box("step_n", (2 * ox, oy - iy, top), (0, (oy + iy) / 2.0, top / 2.0), mat))
        objs.append(C.box("step_w", (ox - ix, 2 * iy, top), (-(ox + ix) / 2.0, 0, top / 2.0), mat))
        objs.append(C.box("step_e", (ox - ix, 2 * iy, top), ((ox + ix) / 2.0, 0, top / 2.0), mat))
        # Dark nosing strips along the inner edges (the edges the camera sees)
        objs.append(C.box("nose_s", (2 * ix, 0.07, 0.08), (0, -iy + 0.035, top - 0.04), "stone_dark"))
        objs.append(C.box("nose_n", (2 * ix, 0.07, 0.08), (0, iy - 0.035, top - 0.04), "stone_dark"))
        objs.append(C.box("nose_w", (0.07, 2 * iy, 0.08), (-ix + 0.035, 0, top - 0.04), "stone_dark"))
        objs.append(C.box("nose_e", (0.07, 2 * iy, 0.08), (ix - 0.035, 0, top - 0.04), "stone_dark"))
    # --- Central water pool + ripples ---
    objs.append(C.box("water", (2.02, 1.62, 0.04), (0, 0, 0.18), "water"))
    for (rx, ry, rw, rd) in ((-0.35, 0.15, 0.55, 0.08), (0.30, -0.25, 0.45, 0.07), (0.05, 0.40, 0.35, 0.06)):
        objs.append(C.box("ripple", (rw, rd, 0.012), (rx, ry, 0.203), "water_light"))
    # Carved turmeric diamond on the front rim wall
    pts = [(0, -2.005, 0.24), (0.18, -2.005, 0.38), (0, -2.005, 0.52), (-0.18, -2.005, 0.38)]
    objs.append(C.make_obj("rim_diamond", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    return [C.join_objs(objs, "stepwell")]


# ===========================================================================
# 9. porch_avva
# ===========================================================================

def build_porch_avva():
    objs = []
    # Footprint 5.0 x 3.5, front = -Y
    objs.append(C.box("plinth", (5.0, 3.5, 0.20), (0, 0, 0.10), "stone"))
    objs.append(C.box("step", (1.6, 0.20, 0.10), (0, -1.85, 0.05), "stone_dark"))
    objs.append(C.box("porch_floor", (4.9, 0.85, 0.03), (0, -1.325, 0.215), "terracotta_light"))
    # House body: front wall at y=-0.9, back at y=+1.75, top z=2.85
    objs.append(C.box("room", (5.0, 2.65, 2.65), (0, 0.425, 1.525), "limewash"))
    gable_wall(objs, 2.5, -1.85, 1.85, 2.85, 4.05, 0.12, "limewash")
    gable_wall(objs, -2.5, -1.85, 1.85, 2.85, 4.05, 0.12, "limewash")
    # Pillars + beam (beam top at z=2.95, tucked under the roof underside)
    for sx in (-1, 1):
        px = sx * 2.10
        objs.append(C.box("pillar_base", (0.34, 0.34, 0.18), (px, -1.55, 0.32), "stone_dark"))
        objs.append(C.tapered_box("pillar_shaft", 0.22, 0.22, 0.19, 0.19, 2.20, (px, -1.55, 0.41), "wood"))
        objs.append(C.box("pillar_cap", (0.32, 0.32, 0.12), (px, -1.55, 2.67), "wood"))
    objs.append(C.box("porch_beam", (5.0, 0.22, 0.22), (0, -1.55, 2.84), "wood"))
    # Old wooden bench on the left of the porch
    objs.append(C.box("bench_seat", (1.55, 0.36, 0.08), (-1.45, -1.50, 0.64), "wood_light"))
    for bx in (-2.10, -0.80):
        objs.append(C.box("bench_leg", (0.10, 0.30, 0.37), (bx, -1.50, 0.425), "wood"))
    # Door (slightly left of centre)
    dx = -0.25
    add_door_a(objs, dx, -0.94, 0.23, 1.10, 1.85)
    # Window on the left + right side window + gable vent
    add_window(objs, -1.55, -0.94, 1.62, w=0.78, h=0.80, frame_mat="wood", shutter_mat="indigo")
    add_side_window(objs, 2.5, 0.45, 1.62, w=0.78, h=0.80, frame_mat="wood", shutter_mat="indigo")
    add_gable_vent(objs, 2.5, 0.0, 3.36, r=0.16)
    # Roof
    add_gable_roof(objs, 2.6, -1.85, 1.85, 2.85, 4.05, rows=4, thickness=0.11, step=0.03,
                   lip=0.07, ribs=5, finials=True, finial_scale=0.75)
    # Rope on a peg, right side of the front wall (x=+1.15, clear of the right pillar)
    rx = 1.15
    wall_y = -0.90
    # peg
    objs.append(C.beam_cyl("peg", (rx, wall_y, 1.72), (rx, wall_y - 0.20, 1.72), 0.045, 0.04, "wood", sides=6))
    # coiled rope: three chunky loops hanging on the peg
    objs.append(C.torus("rope_coil_a", 0.27, 0.065, (rx, wall_y - 0.10, 1.38), "sack", major_segs=10, minor_segs=5,
                        rot=(math.pi / 2.0, 0, 0)))
    objs.append(C.torus("rope_coil_b", 0.24, 0.06, (rx + 0.02, wall_y - 0.15, 1.40), "sack", major_segs=10, minor_segs=5,
                        rot=(math.pi / 2.0, 0, 0.12)))
    objs.append(C.torus("rope_coil_c", 0.21, 0.055, (rx - 0.02, wall_y - 0.19, 1.41), "sack", major_segs=10, minor_segs=5,
                        rot=(math.pi / 2.0, 0, -0.12)))
    # rope tail hanging from the peg
    objs.append(C.beam_cyl("rope_tail", (rx + 0.02, wall_y - 0.12, 1.70), (rx + 0.12, wall_y - 0.17, 1.16), 0.04, 0.03, "sack_dark", sides=5))
    # Small wooden table under the rope
    tx, ty = 1.15, -1.28
    objs.append(C.box("table_top", (0.82, 0.48, 0.07), (tx, ty, 0.92), "wood_light"))
    for lx in (-0.34, 0.34):
        for ly in (-0.18, 0.18):
            objs.append(C.box("table_leg", (0.08, 0.08, 0.66), (tx + lx, ty + ly, 0.56), "wood"))
    # little diya on the table
    objs.append(C.cyl("diya", 0.09, 0.07, 0.06, (tx + 0.22, ty, 0.955), "terracotta", sides=6))
    objs.append(C.cyl("diya_flame", 0.035, 0.0, 0.09, (tx + 0.22, ty, 1.015), "turmeric", sides=5))
    # small potted plant on the left end of the bench
    add_pot(objs, (-2.02, -1.50, 0.68), s=0.50, plant=True)
    return [C.join_objs(objs, "porch_avva")]


# ===========================================================================
# 10. palm
# ===========================================================================

def _frond(objs, base, angle, nodes, widths, folds, mat, name="frond"):
    """Arching V-folded frond. nodes = [(r, z), ...] from base to tip."""
    ca, sa = math.cos(angle), math.sin(angle)
    tx, ty = -sa, ca  # tangent (width direction)
    bx, by, bz = base
    L, R, S = [], [], []
    for (r, z), w, fold in zip(nodes, widths, folds):
        sx, sy, sz = bx + ca * r, by + sa * r, bz + z
        S.append((sx, sy, sz))
        L.append((sx + tx * w / 2.0, sy + ty * w / 2.0, sz - fold))
        R.append((sx - tx * w / 2.0, sy - ty * w / 2.0, sz - fold))
    for i in range(len(nodes) - 1):
        objs.append(C.make_obj(name, [L[i], S[i], S[i + 1], L[i + 1]], [(0, 1, 2, 3)], mat, recalc=False, flat=True))
        objs.append(C.make_obj(name, [S[i], R[i], R[i + 1], S[i + 1]], [(0, 1, 2, 3)], mat, recalc=False, flat=True))


def build_palm():
    objs = []
    # Chunky base bulge + curved 5-sided trunk, 3 segments
    objs.append(C.cyl("trunk_base", 0.31, 0.24, 0.36, (0, 0, 0), "wood_light", sides=5, cap_bottom=True, cap_top=False))
    segs = [((0.0, 0.0, 0.34), (0.06, 0.02, 1.50), 0.24, 0.19),
            ((0.06, 0.02, 1.50), (0.16, 0.05, 3.00), 0.19, 0.15),
            ((0.16, 0.05, 3.00), (0.26, 0.07, 4.50), 0.15, 0.115)]
    for i, (p0, p1, r0, r1) in enumerate(segs):
        objs.append(C.beam_cyl("trunk", p0, p1, r0, r1, "wood_light", sides=5, cap=True))
    top = (0.26, 0.07, 4.50)
    objs.append(C.cyl("crown_knob", 0.20, 0.10, 0.26, top, "leaf_dark", sides=6))
    # 9 fronds
    nodes = [(0.10, 0.05), (0.85, 0.72), (1.75, 0.86), (2.60, 0.25)]
    widths = [0.14, 0.44, 0.52, 0.0]
    folds = [0.03, 0.10, 0.15, 0.0]
    for i in range(9):
        a = i * TAU / 9.0 + 0.25
        mat = "leaf" if i % 2 == 0 else "leaf_light"
        _frond(objs, top, a, nodes, widths, folds, mat)
    # 3 coconuts under the crown
    for k, (cx, cy, cz) in enumerate(((0.24, -0.18, 4.30), (0.0, 0.18, 4.28), (0.42, 0.14, 4.30))):
        objs.append(C.ico("coconut", 0.16, (cx, cy, cz), "sack_dark", subdiv=0))
    return [C.join_objs(objs, "palm")]


# ===========================================================================
# 11. banana
# ===========================================================================

def build_banana():
    objs = []
    # Main stem + pup stem
    objs.append(C.cyl("stem_main", 0.17, 0.12, 1.20, (0, 0, 0), "leaf_dark", sides=6))
    objs.append(C.cyl("stem_pup", 0.11, 0.08, 0.85, (0.38, 0.16, 0), "leaf_dark", sides=6))
    # Main leaves (6)
    nodes = [(0.08, 0.02), (0.55, 0.62), (1.05, 0.92), (1.55, 0.86), (1.95, 0.50)]
    widths = [0.12, 0.44, 0.54, 0.42, 0.0]
    folds = [0.02, 0.08, 0.12, 0.10, 0.0]
    for i in range(6):
        a = i * TAU / 6.0 + 0.35
        mat = "leaf_light" if i % 2 == 0 else "leaf"
        _frond(objs, (0, 0, 1.12), a, nodes, widths, folds, mat)
    # Pup leaves (3, smaller)
    nodes2 = [(0.06, 0.02), (0.40, 0.48), (0.78, 0.68), (1.15, 0.60), (1.42, 0.32)]
    widths2 = [0.10, 0.34, 0.42, 0.32, 0.0]
    folds2 = [0.02, 0.06, 0.09, 0.08, 0.0]
    for i in range(3):
        a = i * TAU / 3.0 + 1.1
        _frond(objs, (0.38, 0.16, 0.80), a, nodes2, widths2, folds2, "leaf_light" if i % 2 == 0 else "leaf")
    # Banana bunch hanging under the main crown (5 plump bananas fanning out)
    for k in range(5):
        a = k * TAU / 5.0 + 0.4
        bx, by = 0.14 + 0.08 * math.cos(a), -0.12 + 0.08 * math.sin(a)
        objs.append(C.beam_box("banana", (bx, by, 1.04), (bx + 0.13 * math.cos(a), by + 0.13 * math.sin(a), 0.74),
                               0.09, 0.09, "turmeric", w1=0.055, h1=0.055))
    return [C.join_objs(objs, "banana")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("house_tile_a", build_house_tile_a, "earth"),
    ("house_tile_b", build_house_tile_b, "earth"),
    ("grain_store", build_grain_store, "earth"),
    ("bridge_broken", build_bridge_broken, "bridge"),
    ("bridge_fixed", build_bridge_fixed, "bridge"),
    ("cart_bullock", build_cart_bullock, "earth"),
    ("banyan", build_banyan, "earth"),
    ("stepwell", build_stepwell, "earth"),
    ("porch_avva", build_porch_avva, "earth"),
    ("palm", build_palm, "earth"),
    ("banana", build_banana, "earth"),
]

# Triangle limits from Person 1.md section 8
LIMITS = {
    "house_tile_a": 2000, "house_tile_b": 2000, "grain_store": 4000,
    "bridge_broken": 2000, "bridge_fixed": 2000, "cart_bullock": 1000,
    "banyan": 2000, "stepwell": 2000, "porch_avva": 2000,
    "palm": 300, "banana": 300,
}


def _all_meshes(roots):
    out = []
    for r in roots:
        if r.type == "MESH":
            out.append(r)
        for ch in r.children:
            if ch.type == "MESH":
                out.append(ch)
    return out


def build_all(only=None, render=True, save=True):
    stats = {}
    for name, builder, ground in MODELS:
        if only and name not in only:
            continue
        C.reset_scene()
        roots = builder()
        meshes = _all_meshes(roots)
        tris = sum(C.tri_count(m) for m in meshes)
        lo, hi = C.bounds(meshes)
        glo, ghi = C.godot_bounds(meshes)
        stats[name] = {
            "tris": tris, "limit": LIMITS.get(name),
            "blender_min": [round(v, 3) for v in lo], "blender_max": [round(v, 3) for v in hi],
            "godot_min": [round(v, 3) for v in glo], "godot_max": [round(v, 3) for v in ghi],
            "objects": [o.name for o in [r for r in roots] + [c for r in roots for c in r.children]],
        }
        path = C.export_glb(name, roots)
        print("MODEL %-14s tris=%4d limit=%s  size=%.2f x %.2f x %.2f  -> %s" % (
            name, tris, LIMITS.get(name), hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], path))
        if render:
            C.render_previews(name, roots, ground=ground)
    return stats


def build_library_blend():
    """Rebuild all models into one scene laid out in a grid and save village.blend."""
    C.reset_scene()
    cols = 4
    dx, dy = 11.0, 10.0
    for idx, (name, builder, ground) in enumerate(MODELS):
        roots = builder()
        col = idx % cols
        row = idx // cols
        for r in roots:
            r.location = (col * dx, -row * dy, 0.0)
    # Ground, camera and lights so the .blend opens nicely.
    C._plane_obj("LibraryGround", 120, 120, (16, -12, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 52.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 55.0
    cam.location = (16.0 + 0.579 * D, -12.0 - 0.579 * D, 0.574 * D)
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
    C.save_blend(os.path.join(C.BLENDER_DIR, "village.blend"))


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
    stats_path = os.path.join(C.BLENDER_DIR, "stats_village.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE village:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
