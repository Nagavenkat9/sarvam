"""Build the high-detail Level 2 buildings: grain_store, house_tile_a, house_tile_b, porch_avva.

Run:  blender --background --factory-startup --python blender/scripts/build_houses.py
      (optional) -- --only house_tile_a,grain_store

Same names, footprints, origins, facing, door child node and colours as before.
Curved roof tiles in rows, carved pillars and door frames, brass studs/rings, window bars,
cracked lime-wash showing brick, tulsi pot, mango-leaf garlands, string cot, wall lamp,
stacked firewood. Smooth shading, bevels and vertex colours.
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
# Shared high-detail house parts
# ===========================================================================

def add_rangoli_hd(objs, cx, cy, z, R, style="flower"):
    zz = z + 0.008

    def poly(px, py, r, n=12, phase=0.0):
        return [(px + math.cos(phase + TAU * i / n) * r, py + math.sin(phase + TAU * i / n) * r) for i in range(n)]

    def dot(px, py, d, ca, sa):
        return [(px + ca * d - sa * d, py + sa * d + ca * d), (px + ca * d + sa * d, py + sa * d - ca * d),
                (px - ca * d + sa * d, py - sa * d - ca * d), (px - ca * d - sa * d, py - sa * d + ca * d)]

    if style == "flower":
        objs.append(C.flat_poly("rangoli_center", poly(cx, cy, 0.30 * R, 16), zz, "white"))
        for i in range(12):
            a = i * TAU / 12.0
            ca, sa = math.cos(a), math.sin(a)
            p0 = (cx + ca * 0.26 * R, cy + sa * 0.26 * R)
            p1 = (cx + ca * 0.60 * R - sa * 0.16 * R, cy + sa * 0.60 * R + ca * 0.16 * R)
            p2 = (cx + ca * 0.98 * R, cy + sa * 0.98 * R)
            p3 = (cx + ca * 0.60 * R + sa * 0.16 * R, cy + sa * 0.60 * R - ca * 0.16 * R)
            objs.append(C.flat_poly("rangoli_petal", [p0, p1, p2, p3], zz, "white"))
        for i in range(12):
            a = (i + 0.5) * TAU / 12.0
            ca, sa = math.cos(a), math.sin(a)
            objs.append(C.flat_poly("rangoli_dot", dot(cx + ca * 1.06 * R, cy + sa * 1.06 * R, 0.075 * R, ca, sa), zz, "white"))
        objs.append(C.flat_poly("rangoli_inner", poly(cx, cy, 0.17 * R, 12), zz + 0.002, "turmeric"))
        objs.append(C.flat_poly("rangoli_core", poly(cx, cy, 0.09 * R, 10), zz + 0.004, "red"))
    else:
        outer = poly(cx, cy, R, 16)
        inner = poly(cx, cy, 0.84 * R, 16)
        for i in range(16):
            j = (i + 1) % 16
            objs.append(C.flat_poly("rangoli_ring", [outer[i], outer[j], inner[j], inner[i]], zz, "white"))
        objs.append(C.flat_poly("rangoli_mid", poly(cx, cy, 0.46 * R, 16), zz, "white"))
        for i in range(8):
            a = i * TAU / 8.0 + TAU / 16.0
            ca, sa = math.cos(a), math.sin(a)
            p0 = (cx + ca * 0.44 * R, cy + sa * 0.44 * R)
            p1 = (cx + ca * 0.64 * R - sa * 0.15 * R, cy + sa * 0.64 * R + ca * 0.15 * R)
            p2 = (cx + ca * 0.86 * R, cy + sa * 0.86 * R)
            p3 = (cx + ca * 0.64 * R + sa * 0.15 * R, cy + sa * 0.64 * R - ca * 0.15 * R)
            objs.append(C.flat_poly("rangoli_petal", [p0, p1, p2, p3], zz, "white"))
        objs.append(C.flat_poly("rangoli_inner", poly(cx, cy, 0.20 * R, 12), zz + 0.002, "turmeric"))
        objs.append(C.flat_poly("rangoli_core", poly(cx, cy, 0.10 * R, 10), zz + 0.004, "red"))
        for i in range(16):
            a = i * TAU / 16.0
            ca, sa = math.cos(a), math.sin(a)
            objs.append(C.flat_poly("rangoli_dot", dot(cx + ca * 1.08 * R, cy + sa * 1.08 * R, 0.06 * R, ca, sa), zz, "white"))


def add_window_hd(objs, x, y, z, w=0.82, h=0.94, frame_mat="wood", shutter_mat="turmeric",
                  open_mat="indigo_dark", bars=True, side=False, slat_mat="wood"):
    """Layered window with frame, dark opening, wooden bars, panelled shutters, sill and brass studs."""
    if not side:
        objs.append(C.box("win_frame", (w, 0.12, h), (x, y, z), frame_mat, bevel=0.022, bevel_segments=2))
        objs.append(C.box("win_open", (w - 0.18, 0.06, h - 0.18), (x, y - 0.035, z), open_mat, bevel=0.01))
        if bars:
            for bx in (-0.17, 0.17):
                objs.append(C.box("win_bar_v", (0.035, 0.04, h - 0.20), (x + bx * (w / 0.82), y - 0.072, z), frame_mat, bevel=0.008))
            objs.append(C.box("win_bar_h", (w - 0.20, 0.04, 0.035), (x, y - 0.072, z), frame_mat, bevel=0.008))
        sw = (w - 0.22) / 2.0
        for sx in (-1, 1):
            cx = x + sx * (sw / 2.0 + 0.015)
            objs.append(C.box("win_shutter", (sw, 0.05, h - 0.22), (cx, y - 0.10, z), shutter_mat, bevel=0.016, bevel_segments=1))
            objs.append(C.box("win_slat", (sw - 0.08, 0.03, 0.06), (cx, y - 0.132, z), slat_mat, bevel=0.008))
        objs.append(C.uvsphere("win_hinge", 0.022, (x - (sw + 0.015) + 0.03, y - 0.13, z - (h - 0.22) * 0.34),
                               "gold", segs=6, rings=4))
        objs.append(C.box("win_sill", (w + 0.14, 0.18, 0.08), (x, y - 0.03, z - h / 2.0 - 0.04), frame_mat, bevel=0.016))
        for sx in (-1, 1):
            objs.append(C.uvsphere("win_stud", 0.018, (x + sx * (w / 2.0 - 0.02), y - 0.065, z + (h / 2.0 - 0.02)),
                                   "gold", segs=6, rings=4))
    else:
        objs.append(C.box("win_frame", (0.12, w, h), (x, y, z), frame_mat, bevel=0.022, bevel_segments=1))
        objs.append(C.box("win_open", (0.06, w - 0.18, h - 0.18), (x + 0.035, y, z), open_mat, bevel=0.01))
        if bars:
            for by in (-0.17, 0.17):
                objs.append(C.box("win_bar_v", (0.04, 0.035, h - 0.20), (x + 0.072, y + by * (w / 0.82), z), frame_mat, bevel=0.008))
            objs.append(C.box("win_bar_h", (0.04, w - 0.20, 0.035), (x + 0.072, y, z), frame_mat, bevel=0.008))
        sw = (w - 0.22) / 2.0
        for sy in (-1, 1):
            cy = y + sy * (sw / 2.0 + 0.015)
            objs.append(C.box("win_shutter", (0.05, sw, h - 0.22), (x + 0.10, cy, z), shutter_mat, bevel=0.016, bevel_segments=1))
            objs.append(C.box("win_slat", (0.03, sw - 0.08, 0.06), (x + 0.132, cy, z), slat_mat, bevel=0.008))
        objs.append(C.box("win_sill", (0.18, w + 0.14, 0.08), (x + 0.03, y, z - h / 2.0 - 0.04), frame_mat, bevel=0.016))


def add_door_a_hd(objs, x, y, base_z, w=1.2, h=1.95, leaf_mat="indigo", trim="turmeric", frame_mat="wood"):
    """Carved rectangular door: layered frame, panelled leaf, brass studs and ring."""
    top = base_z + h
    # outer pilasters with base/capital blocks
    for sx in (-1, 1):
        px = x + sx * (w / 2.0 + 0.12)
        objs.append(C.box("door_pilaster", (0.20, 0.18, h + 0.06), (px, y, base_z + h / 2.0 + 0.03), frame_mat, bevel=0.025, bevel_segments=1))
        objs.append(C.box("door_pil_base", (0.28, 0.22, 0.14), (px, y, base_z + 0.07), frame_mat, bevel=0.025, bevel_segments=1))
        objs.append(C.box("door_pil_cap", (0.28, 0.22, 0.12), (px, y, top + 0.02), frame_mat, bevel=0.025, bevel_segments=1))
        objs.append(C.box("door_inner_frame", (0.07, 0.14, h), (x + sx * (w / 2.0 + 0.035), y - 0.02, base_z + h / 2.0), trim, bevel=0.012))
        # brass studs on the pilasters
        for k in range(3):
            objs.append(C.uvsphere("door_stud", 0.026, (px, y - 0.10, base_z + 0.40 + k * (h - 0.6) / 2.0), "gold", segs=6, rings=4))
    # lintel + carved pediment with brass medallion
    objs.append(C.box("door_lintel", (w + 0.62, 0.20, 0.20), (x, y, top + 0.10), frame_mat, bevel=0.028, bevel_segments=2))
    objs.append(C.box("door_lintel_trim", (w + 0.40, 0.06, 0.06), (x, y - 0.11, top + 0.10), trim, bevel=0.012))
    # small carved gable pediment above the lintel
    for sx in (-1, 1):
        objs.append(C.beam_box("door_pediment", (x + sx * (w / 2.0 + 0.18), y - 0.02, top + 0.20),
                               (x, y - 0.02, top + 0.42), 0.14, 0.14, frame_mat, bevel=0.02))
    objs.append(C.cyl("door_medallion", 0.085, 0.075, 0.05, (x, y - 0.10, top + 0.27), "gold", sides=12,
                      rot=(math.pi / 2.0, 0, 0), bevel=0.012))
    objs.append(C.uvsphere("door_medallion_gem", 0.035, (x, y - 0.15, top + 0.27), "red", segs=8, rings=5))
    # threshold
    objs.append(C.box("door_threshold", (w + 0.34, 0.24, 0.06), (x, y - 0.02, base_z + 0.03), frame_mat, bevel=0.015))
    # leaf
    objs.append(C.box("door_leaf", (w, 0.08, h), (x, y, base_z + h / 2.0), leaf_mat, bevel=0.015))
    fy = y - 0.045
    for sx in (-1, 1):
        objs.append(C.box("door_border_v", (0.06, 0.025, h - 0.12), (x + sx * (w / 2.0 - 0.06), fy, base_z + h / 2.0), trim, bevel=0.008))
    for zz in (base_z + 0.06, top - 0.06):
        objs.append(C.box("door_border_h", (w - 0.12, 0.025, 0.06), (x, fy, zz), trim, bevel=0.008))
    for sx in (-1, 1):
        for zc in (base_z + 0.55, base_z + 1.35):
            px = x + sx * 0.27
            objs.append(C.box("door_panel", (0.38, 0.035, 0.68), (px, fy - 0.012, zc), "indigo_dark", bevel=0.018, bevel_segments=2))
            d = 0.10
            pts = [(px, fy - 0.036, zc - d), (px + d, fy - 0.036, zc), (px, fy - 0.036, zc + d), (px - d, fy - 0.036, zc)]
            objs.append(C.make_obj("door_diamond", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
            for k in (-1, 1):
                objs.append(C.uvsphere("door_panel_stud", 0.022, (px + k * 0.14, fy - 0.035, zc + k * 0.26), "gold", segs=5, rings=3))
    # brass ring handle + boss
    objs.append(C.torus("door_ring", 0.075, 0.020, (x + w / 2.0 - 0.18, fy - 0.055, base_z + 0.95), "gold",
                        major_segs=12, minor_segs=5, rot=(math.pi / 2.0, 0, 0)))
    objs.append(C.uvsphere("door_ring_boss", 0.045, (x + w / 2.0 - 0.18, fy - 0.04, base_z + 1.04), "gold", segs=8, rings=5))


def add_door_b_hd(objs, x, y, base_z, arch_cz=1.55, r_in=0.60, r_out=0.76):
    """Arched doorway: carved limewash arch with wood outer molding, brass studs, indigo leaf."""
    # jambs
    for sx in (-1, 1):
        objs.append(C.box("arch_jamb", (r_out - r_in, 0.16, arch_cz - base_z), (x + sx * (r_in + r_out) / 2.0, y, (base_z + arch_cz) / 2.0),
                          "limewash", bevel=0.025, bevel_segments=2))
        objs.append(C.box("arch_jamb_base", (r_out - r_in + 0.08, 0.20, 0.14), (x + sx * (r_in + r_out) / 2.0, y, base_z + 0.07),
                          "limewash", bevel=0.022, bevel_segments=2))
        objs.append(C.box("arch_jamb_cap", (r_out - r_in + 0.08, 0.20, 0.10), (x + sx * (r_in + r_out) / 2.0, y, arch_cz - 0.05),
                          "limewash", bevel=0.022, bevel_segments=2))
    # arch frame (half ring in XZ plane facing -Y)
    objs.append(C.ring("arch_frame", r_in, r_out, 0.16, (x, y, arch_cz), "limewash", segs=10,
                       rot=(math.pi / 2.0, 0, 0), arc_start=0.0, arc_end=math.pi))
    objs.append(C.ring("arch_molding", r_out, r_out + 0.08, 0.10, (x, y - 0.01, arch_cz), "wood", segs=10,
                       rot=(math.pi / 2.0, 0, 0), arc_start=0.0, arc_end=math.pi))
    # brass studs along the arch
    for k in range(3):
        a = math.pi * (0.22 + 0.56 * k / 2.0)
        px = x + math.cos(a) * (r_in + r_out) / 2.0
        pz = arch_cz + math.sin(a) * (r_in + r_out) / 2.0
        objs.append(C.uvsphere("arch_stud", 0.028, (px, y - 0.095, pz), "gold", segs=6, rings=4))
    # keystone + brass medallion
    objs.append(C.box("arch_keystone", (0.20, 0.20, 0.26), (x, y - 0.02, arch_cz + r_out - 0.02), "turmeric", bevel=0.025, bevel_segments=2))
    objs.append(C.cyl("arch_medallion", 0.075, 0.065, 0.05, (x, y - 0.13, arch_cz + r_out + 0.01), "gold", sides=12,
                      rot=(math.pi / 2.0, 0, 0), bevel=0.012))
    # threshold
    objs.append(C.box("arch_threshold", (2 * r_out + 0.10, 0.24, 0.06), (x, y - 0.02, base_z + 0.03), "wood", bevel=0.015))
    # door leaf: rectangle + half disc
    objs.append(C.box("door_leaf", (2 * r_in, 0.08, arch_cz - base_z), (x, y, (base_z + arch_cz) / 2.0), "indigo", bevel=0.015))
    half = [(math.cos(math.pi * i / 10.0) * r_in, math.sin(math.pi * i / 10.0) * r_in) for i in range(11)]
    objs.append(C.prism("door_arch", half, 0.08, (x, y + 0.04, arch_cz), "indigo", rot=(math.pi / 2.0, 0, 0), centered=True, bevel=0.015))
    fy = y - 0.045
    for sx in (-1, 1):
        objs.append(C.box("door_border_v", (0.06, 0.025, arch_cz - base_z - 0.10), (x + sx * (r_in - 0.06), fy, (base_z + arch_cz) / 2.0),
                          "turmeric", bevel=0.008))
        objs.append(C.box("door_panel", (0.34, 0.035, 0.62), (x + sx * 0.25, fy - 0.012, base_z + 0.52), "indigo_dark", bevel=0.018, bevel_segments=2))
        d = 0.09
        px, py, zc = x + sx * 0.25, fy - 0.036, base_z + 0.52
        objs.append(C.make_obj("door_diamond", [(px, py, zc - d), (px + d, py, zc), (px, py, zc + d), (px - d, py, zc)],
                               [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
        for k in (-1, 1):
            objs.append(C.uvsphere("door_panel_stud", 0.022, (px + k * 0.12, fy - 0.035, zc + k * 0.24), "gold", segs=5, rings=3))
    # fan half-ring + hub + spokes
    objs.append(C.ring("door_fan", 0.22, 0.46, 0.035, (x, fy - 0.01, arch_cz), "turmeric", segs=10,
                       rot=(math.pi / 2.0, 0, 0), arc_start=0.0, arc_end=math.pi))
    for k in range(3):
        a = math.pi * (0.25 + 0.25 * k)
        objs.append(C.beam_box("door_fan_spoke", (x, fy - 0.02, arch_cz), (x + math.cos(a) * 0.44, fy - 0.02, arch_cz + math.sin(a) * 0.44),
                               0.035, 0.03, "turmeric", bevel=0.008))
    objs.append(C.uvsphere("door_fan_hub", 0.075, (x, fy - 0.03, arch_cz + 0.02), "turmeric", segs=8, rings=5))
    # brass ring handle
    objs.append(C.torus("door_ring", 0.075, 0.020, (x + 0.38, fy - 0.055, base_z + 0.95), "gold",
                        major_segs=12, minor_segs=5, rot=(math.pi / 2.0, 0, 0)))
    objs.append(C.uvsphere("door_ring_boss", 0.045, (x + 0.38, fy - 0.04, base_z + 1.04), "gold", segs=8, rings=5))


def add_door_avva_hd(objs, x, y, base_z, w=1.10, h=1.85):
    """Old wooden door with dark carved frame, battens, iron/brass studs and ring."""
    top = base_z + h
    for sx in (-1, 1):
        px = x + sx * (w / 2.0 + 0.11)
        objs.append(C.box("door_pilaster", (0.18, 0.16, h + 0.04), (px, y, base_z + h / 2.0 + 0.02), "wood", bevel=0.025, bevel_segments=2))
        objs.append(C.box("door_pil_base", (0.26, 0.20, 0.14), (px, y, base_z + 0.07), "wood", bevel=0.025, bevel_segments=2))
        objs.append(C.box("door_pil_cap", (0.26, 0.20, 0.12), (px, y, top + 0.02), "wood", bevel=0.025, bevel_segments=2))
        for k in range(3):
            objs.append(C.uvsphere("door_stud", 0.024, (px, y - 0.09, base_z + 0.40 + k * 0.55), "iron_light", segs=6, rings=4))
    objs.append(C.box("door_lintel", (w + 0.56, 0.18, 0.18), (x, y, top + 0.09), "wood", bevel=0.028, bevel_segments=2))
    objs.append(C.box("door_lintel_trim", (w + 0.30, 0.05, 0.05), (x, y - 0.10, top + 0.09), "turmeric", bevel=0.012))
    objs.append(C.box("door_threshold", (w + 0.30, 0.22, 0.06), (x, y - 0.02, base_z + 0.03), "wood", bevel=0.015))
    objs.append(C.box("door_leaf", (w, 0.08, h), (x, y, base_z + h / 2.0), "wood_light", bevel=0.015))
    fy = y - 0.045
    for sx in (-1, 1):
        objs.append(C.box("door_batten_v", (0.10, 0.035, h - 0.10), (x + sx * (w / 2.0 - 0.10), fy - 0.01, base_z + h / 2.0), "wood", bevel=0.012))
        objs.append(C.box("door_panel", (0.30, 0.03, 0.62), (x + sx * 0.24, fy - 0.012, base_z + 0.55), "wood_mid", bevel=0.018, bevel_segments=2))
        objs.append(C.box("door_panel", (0.30, 0.03, 0.62), (x + sx * 0.24, fy - 0.012, base_z + 1.32), "wood_mid", bevel=0.018, bevel_segments=2))
        for k in range(2):
            objs.append(C.uvsphere("door_stud", 0.024, (x + sx * 0.24, fy - 0.035, base_z + 0.36 + k * 0.70), "iron_light", segs=6, rings=4))
    for zz in (base_z + 0.08, top - 0.08):
        objs.append(C.box("door_batten_h", (w - 0.08, 0.035, 0.10), (x, fy - 0.01, zz), "wood", bevel=0.012))
    objs.append(C.torus("door_ring", 0.070, 0.018, (x + w / 2.0 - 0.17, fy - 0.055, base_z + 0.95), "gold",
                        major_segs=12, minor_segs=5, rot=(math.pi / 2.0, 0, 0)))
    objs.append(C.uvsphere("door_ring_boss", 0.042, (x + w / 2.0 - 0.17, fy - 0.04, base_z + 1.03), "gold", segs=8, rings=5))


def add_crack(objs, pts, y, width=0.03, mat="wood"):
    for i in range(len(pts) - 1):
        (x0, z0), (x1, z1) = pts[i], pts[i + 1]
        dx, dz = x1 - x0, z1 - z0
        L = math.hypot(dx, dz)
        nx, nz = -dz / L * width / 2.0, dx / L * width / 2.0
        v = [(x0 + nx, y, z0 + nz), (x1 + nx, y, z1 + nz), (x1 - nx, y, z1 - nz), (x0 - nx, y, z0 - nz)]
        objs.append(C.make_obj("crack", v, [(0, 1, 2, 3)], mat, recalc=False, flat=True))


def add_gable_vent_hd(objs, x, y, z, r=0.22, ring_mat="turmeric", dark_mat="indigo_dark"):
    objs.append(C.ring("vent_ring", r, r + 0.08, 0.07, (x + 0.02, y, z), ring_mat, segs=14, rot=(0, math.pi / 2.0, 0)))
    objs.append(C.cyl("vent_dark", r * 0.98, r * 0.98, 0.05, (x + 0.03, y, z), dark_mat, sides=14, rot=(0, math.pi / 2.0, 0), bevel=0.0))
    for k in range(2):
        a = k * math.pi / 2.0
        objs.append(C.beam_box("vent_bar", (x + 0.075, y - math.cos(a) * r, z - math.sin(a) * r),
                               (x + 0.075, y + math.cos(a) * r, z + math.sin(a) * r), 0.03, 0.03, ring_mat, bevel=0.006))


def add_gable_wall(objs, x, y_front, y_back, z_eave, z_ridge, thickness, mat):
    s = 1.0 if x > 0 else -1.0
    x0, x1 = x, x - s * thickness
    y_r = (y_front + y_back) / 2.0
    pts = [(y_front, z_eave), (y_back, z_eave), (y_r, z_ridge)]
    v = [(x0, y, z) for y, z in pts] + [(x1, y, z) for y, z in pts]
    f = [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    objs.append(C.make_obj("gable", v, f, mat, smooth=False))


# ===========================================================================
# 1. house_tile_a (gable Mangalore-tile house)
# ===========================================================================

def build_house_tile_a():
    objs = []
    # plinth, step, porch floor (footprint 5.0 x 4.0)
    objs.append(C.box("plinth", (5.0, 4.0, 0.20), (0, 0, 0.10), "stone", bevel=0.03, bevel_segments=2))
    objs.append(C.box("step", (1.8, 0.20, 0.10), (0, -2.10, 0.05), "stone_dark", bevel=0.02))
    objs.append(C.box("porch_floor", (4.9, 0.85, 0.03), (0, -1.575, 0.215), "terracotta_light", bevel=0.01))
    # room + gables
    objs.append(C.box("room", (5.0, 3.15, 2.95), (0, 0.425, 1.675), "limewash", bevel=0.03, bevel_segments=2))
    add_gable_wall(objs, 2.5, -2.3, 2.3, 3.15, 4.85, 0.12, "limewash")
    add_gable_wall(objs, -2.5, -2.3, 2.3, 3.15, 4.85, 0.12, "limewash")
    # carved pillars + beam
    for sx in (-1, 1):
        C.add_carved_pillar(objs, sx * 2.05, -1.82, 0.23, 3.17, mat="wood", light_mat="wood_light")
    objs.append(C.box("porch_beam", (5.0, 0.24, 0.24), (0, -1.82, 3.29), "wood", bevel=0.03, bevel_segments=2))
    # door + windows
    add_door_a_hd(objs, 0.0, -1.19, 0.23, 1.2, 1.95)
    add_window_hd(objs, -1.65, -1.19, 1.65)
    add_window_hd(objs, 1.65, -1.19, 1.65)
    add_window_hd(objs, 2.5, 0.40, 1.65, side=True)
    add_gable_vent_hd(objs, 2.5, 0.0, 3.95, r=0.20)
    # curved-tile gable roof
    C.add_tiled_gable_roof(objs, 2.8, -2.3, 2.3, 3.15, 4.85, rows=4, cols=8, rafters=4, finials=True, finial_scale=0.9)
    # rangoli
    add_rangoli_hd(objs, 0.0, -1.58, 0.23, 0.40, style="flower")
    # string cot on the left porch
    C.add_string_cot(objs, (-1.45, -1.58, 0.23), rot_z=0.0, length=1.55, width=0.68, height=0.42, pillow=True)
    # tulsi pot + firewood on the right porch
    C.add_tulsi(objs, (1.72, -1.36, 0.23), scale=0.72, pedestal=True)
    C.add_firewood(objs, (1.52, -1.74, 0.23), rot_z=0.0, rows=(3, 2, 1), log_len=0.58, log_r=0.062)
    # wall lamp beside the door
    C.add_wall_lamp(objs, (0.95, -1.15, 2.02), facing="-Y", scale=0.9, arm=0.24)
    # mango-leaf garlands across the porch beam
    C.add_garland(objs, (-2.05, -1.96, 3.02), (0.0, -1.96, 3.02), sag=0.34, leaves=16, flowers=3)
    C.add_garland(objs, (0.0, -1.96, 3.02), (2.05, -1.96, 3.02), sag=0.34, leaves=16, flowers=3)
    # cracked lime-wash showing brick at the corners
    C.add_brick_patch(objs, (2.24, -1.152, 0.22), 0.46, 0.80, facing="-Y", plaster_mat="limewash", seed=1, cols=2, courses=3)
    C.add_brick_patch(objs, (2.502, -0.72, 0.22), 0.46, 0.80, facing="+X", plaster_mat="limewash", seed=2, cols=2, courses=3)
    add_crack(objs, [(2.30, 1.05), (2.22, 1.35), (2.34, 1.62), (2.26, 1.92)], -1.152, 0.028, "stone_dark")
    return [C.join_objs(objs, "house_tile_a")]


# ===========================================================================
# 2. house_tile_b (hipped Mangalore-tile house)
# ===========================================================================

def build_house_tile_b():
    objs = []
    objs.append(C.box("plinth", (5.0, 4.0, 0.20), (0, 0, 0.10), "stone_dark", bevel=0.03, bevel_segments=2))
    objs.append(C.box("step", (1.8, 0.20, 0.10), (0, -2.10, 0.05), "stone", bevel=0.02))
    objs.append(C.box("porch_floor", (4.9, 0.88, 0.03), (0, -1.56, 0.215), "terracotta_light", bevel=0.01))
    objs.append(C.box("room", (5.0, 3.10, 3.0), (0, 0.45, 1.70), "turmeric", bevel=0.03, bevel_segments=2))
    for sx in (-1, 1):
        objs.append(C.box("pilaster", (0.30, 0.08, 3.0), (sx * 2.35, -1.14, 1.70), "limewash", bevel=0.02))
    objs.append(C.box("front_band", (4.4, 0.07, 0.22), (0, -1.135, 3.05), "limewash", bevel=0.02))
    # carved pillars + beam
    for sx in (-1, 1):
        C.add_carved_pillar(objs, sx * 2.05, -1.82, 0.23, 3.22, mat="wood", light_mat="wood_light")
    objs.append(C.box("porch_beam", (5.0, 0.24, 0.24), (0, -1.82, 3.34), "wood", bevel=0.03, bevel_segments=2))
    # arched doorway + windows
    add_door_b_hd(objs, 0.0, -1.16, 0.23)
    add_window_hd(objs, -1.65, -1.14, 1.62, w=0.78, h=0.86, frame_mat="limewash", shutter_mat="indigo")
    add_window_hd(objs, 1.65, -1.14, 1.62, w=0.78, h=0.86, frame_mat="limewash", shutter_mat="indigo")
    add_window_hd(objs, 2.5, 0.45, 1.62, w=0.78, h=0.86, frame_mat="limewash", shutter_mat="indigo", side=True)
    # curved-tile hipped roof
    C.add_tiled_hipped_roof(objs, 2.8, -2.3, 2.3, 1.35, 3.20, 4.90, rows_front=4, cols_front=8, rows_side=3, cols_side=5,
                            finials=True, finial_scale=0.9)
    add_rangoli_hd(objs, 0.0, -1.56, 0.23, 0.40, style="ring")
    C.add_string_cot(objs, (-1.45, -1.58, 0.23), rot_z=0.0, length=1.55, width=0.68, height=0.42, pillow=True)
    C.add_tulsi(objs, (1.72, -1.36, 0.23), scale=0.72, pedestal=True)
    C.add_firewood(objs, (1.52, -1.74, 0.23), rot_z=0.0, rows=(3, 2, 1), log_len=0.58, log_r=0.062)
    C.add_wall_lamp(objs, (0.95, -1.10, 2.02), facing="-Y", scale=0.9, arm=0.24)
    C.add_garland(objs, (-2.05, -1.96, 3.07), (0.0, -1.96, 3.07), sag=0.34, leaves=16, flowers=3)
    C.add_garland(objs, (0.0, -1.96, 3.07), (2.05, -1.96, 3.07), sag=0.34, leaves=16, flowers=3)
    C.add_brick_patch(objs, (2.24, -1.102, 0.22), 0.46, 0.80, facing="-Y", plaster_mat="turmeric", seed=4, cols=2, courses=3)
    C.add_brick_patch(objs, (2.502, -0.72, 0.22), 0.46, 0.80, facing="+X", plaster_mat="turmeric", seed=5, cols=2, courses=3)
    add_crack(objs, [(2.30, 1.05), (2.22, 1.35), (2.34, 1.62), (2.26, 1.92)], -1.102, 0.028, "stone_dark")
    return [C.join_objs(objs, "house_tile_b")]


# ===========================================================================
# 3. porch_avva (old house front with rope on a peg)
# ===========================================================================

def build_porch_avva():
    objs = []
    objs.append(C.box("plinth", (5.0, 3.5, 0.20), (0, 0, 0.10), "stone", bevel=0.03, bevel_segments=2))
    objs.append(C.box("step", (1.6, 0.20, 0.10), (0, -1.85, 0.05), "stone_dark", bevel=0.02))
    objs.append(C.box("porch_floor", (4.9, 0.85, 0.03), (0, -1.325, 0.215), "terracotta_light", bevel=0.01))
    objs.append(C.box("room", (5.0, 2.65, 2.65), (0, 0.425, 1.525), "limewash", bevel=0.03, bevel_segments=2))
    add_gable_wall(objs, 2.5, -1.85, 1.85, 2.85, 4.05, 0.12, "limewash")
    add_gable_wall(objs, -2.5, -1.85, 1.85, 2.85, 4.05, 0.12, "limewash")
    for sx in (-1, 1):
        C.add_carved_pillar(objs, sx * 2.10, -1.55, 0.23, 2.74, mat="wood", light_mat="wood_light")
    objs.append(C.box("porch_beam", (5.0, 0.22, 0.22), (0, -1.55, 2.85), "wood", bevel=0.03, bevel_segments=2))
    add_door_avva_hd(objs, -0.25, -0.94, 0.23, 1.10, 1.85)
    add_window_hd(objs, -1.55, -0.94, 1.62, w=0.78, h=0.80, frame_mat="wood", shutter_mat="indigo")
    add_window_hd(objs, 2.5, 0.45, 1.62, w=0.78, h=0.80, frame_mat="wood", shutter_mat="indigo", side=True)
    add_gable_vent_hd(objs, 2.5, 0.0, 3.36, r=0.16)
    C.add_tiled_gable_roof(objs, 2.6, -1.85, 1.85, 2.85, 4.05, rows=4, cols=8, rafters=4, finials=True, finial_scale=0.75)
    # rope on a peg (x=+1.15), table + diya below
    rx, wall_y = 1.15, -0.90
    objs.append(C.capsule("peg", (rx, wall_y, 1.72), (rx, wall_y - 0.22, 1.72), 0.045, 0.038, "wood", sides=10, cap_rings=2, body_rings=1))
    objs.append(C.uvsphere("peg_cap", 0.055, (rx, wall_y - 0.23, 1.72), "wood_light", segs=10, rings=6))
    for k, (R, yoff, zc, rz) in enumerate(((0.27, -0.10, 1.38, 0.0), (0.24, -0.15, 1.40, 0.12), (0.21, -0.19, 1.41, -0.12))):
        objs.append(C.torus("rope_coil", R, 0.062, (rx, wall_y + yoff, zc), "sack", major_segs=16, minor_segs=7,
                            rot=(math.pi / 2.0, 0, rz)))
    objs.append(C.capsule("rope_tail", (rx + 0.02, wall_y - 0.12, 1.70), (rx + 0.12, wall_y - 0.17, 1.14), 0.040, 0.028, "sack_dark",
                          sides=8, cap_rings=2, body_rings=2))
    tx, ty = 1.15, -1.28
    objs.append(C.box("table_top", (0.82, 0.48, 0.07), (tx, ty, 0.92), "wood_light", bevel=0.02, bevel_segments=2))
    for lx in (-0.34, 0.34):
        for ly in (-0.18, 0.18):
            objs.append(C.box("table_leg", (0.08, 0.08, 0.66), (tx + lx, ty + ly, 0.56), "wood", bevel=0.015))
    # diya on the table
    objs.append(C.cyl("diya", 0.09, 0.07, 0.06, (tx + 0.22, ty, 0.955), "terracotta", sides=10, bevel=0.015))
    objs.append(C.uvsphere("diya_flame", 0.035, (tx + 0.22, ty, 1.05), "turmeric", segs=8, rings=5, scale=(0.8, 0.8, 1.4)))
    # string cot on the left porch
    C.add_string_cot(objs, (-1.45, -1.50, 0.23), rot_z=0.0, length=1.45, width=0.62, height=0.40, pillow=True)
    # tulsi pot + firewood at the front corners
    C.add_tulsi(objs, (2.12, -1.98, 0.0), scale=0.78, pedestal=True)
    C.add_firewood(objs, (-2.12, -1.98, 0.0), rot_z=0.0, rows=(3, 2, 1), log_len=0.58, log_r=0.062)
    C.add_wall_lamp(objs, (0.55, -0.90, 2.05), facing="-Y", scale=0.85, arm=0.22)
    C.add_garland(objs, (-2.10, -1.68, 2.72), (0.0, -1.68, 2.72), sag=0.28, leaves=14, flowers=3)
    C.add_garland(objs, (0.0, -1.68, 2.72), (2.10, -1.68, 2.72), sag=0.28, leaves=14, flowers=3)
    C.add_brick_patch(objs, (2.24, -0.902, 0.22), 0.46, 0.78, facing="-Y", plaster_mat="limewash", seed=6, cols=2, courses=3)
    C.add_brick_patch(objs, (2.502, -0.55, 0.22), 0.46, 0.78, facing="+X", plaster_mat="limewash", seed=7, cols=2, courses=3)
    add_crack(objs, [(2.30, 1.05), (2.22, 1.32), (2.34, 1.58), (2.26, 1.86)], -0.902, 0.028, "stone_dark")
    return [C.join_objs(objs, "porch_avva")]


# ===========================================================================
# 4. grain_store (hero building, separate child object "door")
# ===========================================================================

def add_sack_hd(objs, loc, s=1.0, rot_z=0.0, mat="sack", tie="sack_dark", open_top=False, spill=False):
    """High-detail tied grain sack: bulging barrel body with folds, tied neck, rope, knot."""
    x, y, z = loc
    n = 12
    specs = [(0.0, 0.27, 0.23), (0.10, 0.33, 0.28), (0.24, 0.355, 0.30), (0.38, 0.33, 0.28),
             (0.50, 0.24, 0.205), (0.58, 0.15, 0.13), (0.63, 0.125, 0.11)]
    rings = []
    for k, (zz, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + (0.025 * math.sin(a * 5.0 + k * 0.8) if 1 <= k <= 4 else 0.0)
            px, py = math.cos(a) * rx * s * m, math.sin(a) * ry * s * m
            px, py = px * math.cos(rot_z) - py * math.sin(rot_z), px * math.sin(rot_z) + py * math.cos(rot_z)
            pts.append((x + px, y + py, z + zz * s))
        rings.append(pts)
    objs.append(C.loft("sack_body", rings, mat, cap_start=True, cap_end=True))
    # tied neck + rope + knot
    objs.append(C.torus("sack_tie", 0.135 * s, 0.028 * s, (x, y, z + 0.63 * s), tie, major_segs=10, minor_segs=4))
    objs.append(C.uvsphere("sack_knot", 0.075 * s, (x, y, z + 0.72 * s), tie, segs=8, rings=5, scale=(1.2, 1.0, 0.85)))
    if open_top or spill:
        # open top with a mound of grain
        objs.append(C.uvsphere("grain_mound", 0.16 * s, (x, y, z + 0.64 * s), "turmeric", segs=10, rings=6, scale=(1.0, 1.0, 0.55)))
        objs.append(C.uvsphere("grain_mound_top", 0.09 * s, (x, y, z + 0.70 * s), "gold", segs=8, rings=5, scale=(1.0, 1.0, 0.6)))
    if spill:
        # grain spilling down the front (-Y) side and pooling on the ground
        for k in range(7):
            t = k / 6.0
            px = x + (0.05 * math.sin(t * 5.0)) * s
            py = y - (0.30 + 0.10 * t) * s
            pz = z + (0.62 - 0.62 * t) * s
            objs.append(C.uvsphere("grain_spill", 0.055 * s, (px, py, pz), "turmeric" if k % 2 == 0 else "gold",
                                   segs=6, rings=4, scale=(1.2, 0.8, 0.8)))
        objs.append(C.uvsphere("grain_pool", 0.24 * s, (x, y - 0.42 * s, z + 0.035 * s), "turmeric", segs=10, rings=6,
                               scale=(1.15, 0.85, 0.22)))
        objs.append(C.uvsphere("grain_pool_top", 0.13 * s, (x + 0.04 * s, y - 0.44 * s, z + 0.065 * s), "gold", segs=8, rings=5,
                               scale=(1.1, 0.8, 0.25)))


def add_grain_pot_hd(objs, loc, s=1.0):
    """Big terracotta grain pot (matka) with a mound of turmeric/gold grain."""
    x, y, z = loc
    specs = [(0.0, 0.14, 0.14), (0.10, 0.23, 0.23), (0.24, 0.27, 0.27), (0.40, 0.22, 0.22),
             (0.50, 0.18, 0.18), (0.56, 0.21, 0.21)]
    rings = [C.ellipse_ring(x, y, z + zz * s, rx * s, ry * s, n=12) for (zz, rx, ry) in specs]
    objs.append(C.loft("grain_pot", rings, "terracotta", cap_start=True, cap_end=False))
    objs.append(C.torus("grain_pot_band", 0.265 * s, 0.022 * s, (x, y, z + 0.27 * s), "turmeric", major_segs=12, minor_segs=4))
    objs.append(C.uvsphere("grain_mound", 0.20 * s, (x, y, z + 0.56 * s), "turmeric", segs=10, rings=6, scale=(1.0, 1.0, 0.55)))
    objs.append(C.uvsphere("grain_top", 0.10 * s, (x, y, z + 0.66 * s), "gold", segs=8, rings=5, scale=(1.0, 1.0, 0.6)))


def build_grain_store():
    body = []
    W, D = 8.0, 4.5
    # --- thick stone base (z 0 - 0.5) ---
    body.append(C.box("stone_base", (W, D, 0.50), (0, 0, 0.25), "stone", bevel=0.03, bevel_segments=2))
    body.append(C.box("base_course", (W + 0.08, D + 0.08, 0.18), (0, 0, 0.09), "stone_dark", bevel=0.025, bevel_segments=2))
    body.append(C.box("base_ledge", (W + 0.06, D + 0.06, 0.10), (0, 0, 0.45), "stone_light", bevel=0.02))
    for jx in (-3.0, -1.5, 0.0, 1.5, 3.0):
        body.append(C.box("base_joint", (0.05, 0.025, 0.22), (jx, -2.26, 0.29), "stone_dark", bevel=0.006))
    body.append(C.box("step_low", (3.2, 0.125, 0.17), (0, -2.4375, 0.085), "stone", bevel=0.02))
    body.append(C.box("step_high", (3.2, 0.125, 0.34), (0, -2.3125, 0.17), "stone", bevel=0.02))
    body.append(C.box("step_nose_low", (3.2, 0.05, 0.04), (0, -2.475, 0.15), "stone_dark", bevel=0.008))
    body.append(C.box("step_nose_high", (3.2, 0.05, 0.04), (0, -2.35, 0.32), "stone_dark", bevel=0.008))
    # --- hollow limewash shell (z 0.5 - 5.2) ---
    body.append(C.box("back_wall", (W, 0.20, 4.7), (0, 2.15, 2.85), "limewash", bevel=0.025, bevel_segments=2))
    body.append(C.box("left_wall", (0.20, D, 4.7), (-3.9, 0, 2.85), "limewash", bevel=0.025, bevel_segments=2))
    body.append(C.box("right_wall", (0.20, D, 4.7), (3.9, 0, 2.85), "limewash", bevel=0.025, bevel_segments=2))
    body.append(C.box("front_left", (2.5, 0.20, 4.7), (-2.75, -2.15, 2.85), "limewash", bevel=0.025, bevel_segments=2))
    body.append(C.box("front_right", (2.5, 0.20, 4.7), (2.75, -2.15, 2.85), "limewash", bevel=0.025, bevel_segments=2))
    body.append(C.box("front_above_door", (3.0, 0.20, 1.3), (0, -2.15, 4.55), "limewash", bevel=0.025, bevel_segments=2))
    body.append(C.box("interior_dark", (7.4, 0.10, 4.2), (0, 1.30, 2.60), "indigo_dark", bevel=0.0))
    for (sx, sy, ss) in ((-0.9, -1.2, 0.90), (0.0, -1.4, 0.85), (0.9, -1.1, 0.90)):
        add_sack_hd(body, (sx, sy, 0.50), s=ss)
    for sx in (-1, 1):
        body.append(C.box("dado", (2.5, 0.04, 0.16), (sx * 2.75, -2.26, 0.62), "turmeric", bevel=0.01))
    for sx in (-1, 1):
        body.append(C.box("corner_post", (0.26, 0.10, 4.7), (sx * 3.87, -2.28, 2.85), "wood", bevel=0.025, bevel_segments=1))
    body.append(C.box("top_beam", (W, 0.12, 0.24), (0, -2.28, 5.08), "wood", bevel=0.025, bevel_segments=2))
    add_gable_wall(body, 4.0, -2.55, 2.55, 5.2, 8.0, 0.20, "limewash")
    add_gable_wall(body, -4.0, -2.55, 2.55, 5.2, 8.0, 0.20, "limewash")
    for sx in (-1, 1):
        body.append(C.box("side_dado", (0.04, D, 0.16), (sx * 4.02, 0, 0.62), "turmeric", bevel=0.01))
    add_window_hd(body, 4.0, 0.30, 2.60, w=1.0, h=1.3, frame_mat="wood", shutter_mat="turmeric", side=True)
    add_gable_vent_hd(body, 4.0, 0.0, 6.35, r=0.28)
    # --- central big double door frame (opening 2.6 x 3.1, z 0.5-3.6) ---
    for sx in (-1, 1):
        body.append(C.box("door_jamb", (0.22, 0.28, 3.1), (sx * 1.41, -2.19, 2.05), "wood", bevel=0.03, bevel_segments=1))
        body.append(C.box("door_jamb_base", (0.30, 0.32, 0.18), (sx * 1.41, -2.19, 0.59), "wood", bevel=0.03, bevel_segments=1))
        body.append(C.box("door_jamb_cap", (0.30, 0.32, 0.16), (sx * 1.41, -2.19, 3.54), "wood", bevel=0.03, bevel_segments=1))
        for k in range(4):
            body.append(C.uvsphere("door_frame_stud", 0.030, (sx * 1.41, -2.34, 1.00 + k * 0.65), "gold", segs=6, rings=4))
    body.append(C.box("door_lintel", (3.5, 0.28, 0.30), (0, -2.19, 3.75), "wood", bevel=0.03, bevel_segments=2))
    body.append(C.box("door_lintel_trim", (3.1, 0.06, 0.08), (0, -2.34, 3.75), "turmeric", bevel=0.015))
    body.append(C.box("door_track", (3.8, 0.10, 0.07), (0, -2.31, 3.935), "wood", bevel=0.015))
    # carved pediment + brass medallion above the lintel
    for sx in (-1, 1):
        body.append(C.beam_box("door_pediment", (sx * 1.85, -2.20, 3.90), (0, -2.20, 4.16), 0.16, 0.14, "wood", bevel=0.02))
    body.append(C.cyl("door_medallion", 0.10, 0.09, 0.06, (0, -2.30, 4.02), "gold", sides=14, rot=(math.pi / 2.0, 0, 0), bevel=0.015))
    body.append(C.uvsphere("door_medallion_gem", 0.04, (0, -2.36, 4.02), "red", segs=10, rings=6))
    # sign board above the door
    body.append(C.box("sign_board", (4.0, 0.08, 0.46), (0, -2.30, 4.43), "turmeric", bevel=0.02, bevel_segments=2))
    for zz in (4.19, 4.67):
        body.append(C.box("sign_frame_h", (4.12, 0.10, 0.06), (0, -2.31, zz), "wood", bevel=0.015))
    for xx in (-2.03, 2.03):
        body.append(C.box("sign_frame_v", (0.06, 0.10, 0.42), (xx, -2.31, 4.43), "wood", bevel=0.015))
    for sx in (-1, 1):
        for zz in (4.25, 4.61):
            body.append(C.uvsphere("sign_stud", 0.030, (sx * 1.92, -2.36, zz), "gold", segs=6, rings=4))
    body.append(C.box("emblem_stem", (0.06, 0.04, 0.34), (0, -2.35, 4.43), "wood", bevel=0.012))
    for zz in (4.34, 4.42, 4.50):
        for k in (-1, 1):
            body.append(C.beam_box("emblem_grain", (0, -2.35, zz - 0.02), (k * 0.17, -2.35, zz + 0.08), 0.06, 0.04, "wood", bevel=0.01))
    body.append(C.beam_box("emblem_tip", (0, -2.35, 4.52), (0, -2.35, 4.62), 0.06, 0.04, "wood", bevel=0.01))
    # --- shuttered windows on both sides ---
    add_window_hd(body, -3.10, -2.25, 2.55, w=1.15, h=1.50, frame_mat="wood", shutter_mat="turmeric")
    add_window_hd(body, 3.10, -2.25, 2.55, w=1.15, h=1.50, frame_mat="wood", shutter_mat="turmeric")
    # --- hanging pair of weighing scales (right of the door) ---
    scx, scy = 2.0, -2.58
    body.append(C.beam_box("scale_bracket", (scx, -2.25, 3.85), (scx, -2.68, 3.85), 0.10, 0.10, "wood", bevel=0.02))
    body.append(C.beam_box("scale_brace", (scx, -2.25, 3.55), (scx, -2.58, 3.85), 0.07, 0.07, "wood", bevel=0.015))
    body.append(C.uvsphere("scale_bracket_knob", 0.06, (scx, -2.70, 3.85), "gold", segs=10, rings=6))
    body.append(C.capsule("scale_chain", (scx, scy, 3.85), (scx, scy, 3.18), 0.025, 0.025, "gold", sides=8, cap_rings=2, body_rings=2))
    beam_l = (scx - 0.40, scy, 3.20)
    beam_r = (scx + 0.40, scy, 3.14)
    body.append(C.beam_box("scale_beam", beam_l, beam_r, 0.055, 0.055, "gold", bevel=0.012))
    body.append(C.uvsphere("scale_pivot", 0.055, (scx, scy, 3.18), "gold", segs=10, rings=6))
    for (px, bz, pan_top) in ((beam_l[0], beam_l[2], 2.56), (beam_r[0], beam_r[2], 2.50)):
        specs = [(0.0, 0.09, 0.09), (0.04, 0.15, 0.15), (0.09, 0.19, 0.19)]
        rings = [C.ellipse_ring(px, scy, pan_top - 0.09 + zz, rx, rx, n=14) for (zz, rx, rx) in specs]
        body.append(C.loft("scale_pan", rings, "gold", cap_start=True, cap_end=False))
        body.append(C.cyl("scale_pan_in", 0.15, 0.15, 0.02, (px, scy, pan_top - 0.04), "gold", sides=12, bevel=0.0))
        for k in range(3):
            a = k * TAU / 3.0 + 0.5
            rim = (px + math.cos(a) * 0.17, scy + math.sin(a) * 0.17, pan_top)
            body.append(C.beam_cyl("scale_rope", (px, scy, bz), rim, 0.014, 0.014, "sack_dark", sides=4, cap=False))
    # --- hanging bundle of grain stalks (left of the door) ---
    gx, gy = -2.0, -2.46
    body.append(C.capsule("sheaf_peg", (gx, -2.25, 3.55), (gx, -2.52, 3.55), 0.045, 0.04, "wood", sides=8, cap_rings=2, body_rings=1))
    body.append(C.capsule("sheaf_tie", (gx, gy, 3.55), (gx, gy, 3.30), 0.03, 0.03, "sack_dark", sides=6, cap_rings=2, body_rings=1))
    for dx in (-0.20, -0.10, 0.0, 0.10, 0.20):
        body.append(C.beam_box("sheaf_stalk", (gx + dx * 0.25, gy, 3.34), (gx + dx, gy, 2.62), 0.06, 0.05,
                               "turmeric" if dx != 0.0 else "gold", bevel=0.012))
        body.append(C.uvsphere("sheaf_head", 0.055, (gx + dx, gy, 2.60), "gold" if dx != 0.0 else "turmeric",
                               segs=6, rings=4, scale=(0.8, 0.8, 1.5)))
    body.append(C.box("sheaf_band", (0.28, 0.08, 0.07), (gx, gy, 3.27), "sack_dark", bevel=0.015))
    # --- big curved-tile gable roof ---
    C.add_tiled_gable_roof(body, 4.4, -2.55, 2.55, 5.2, 8.0, rows=4, cols=11, rafters=4, finials=True, finial_scale=1.4)
    # --- central dormer with round window and curved tiles ---
    dx, dy_front = 0.0, -1.45
    z_base, z_eave_d, z_ridge_d = 6.10, 7.00, 7.50
    body.append(C.box("dormer_front", (1.60, 0.14, z_eave_d - z_base), (dx, dy_front, (z_base + z_eave_d) / 2.0), "limewash", bevel=0.025, bevel_segments=2))
    gpts = [(dx - 0.80, dy_front - 0.07, z_eave_d), (dx + 0.80, dy_front - 0.07, z_eave_d), (dx, dy_front - 0.07, z_ridge_d)]
    gv = gpts + [(x, y + 0.14, z) for x, y, z in gpts]
    body.append(C.make_obj("dormer_gable", gv, [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "limewash"))
    body.append(C.ring("dormer_ring", 0.24, 0.34, 0.09, (dx, dy_front - 0.10, 6.55), "turmeric", segs=14, rot=(math.pi / 2.0, 0, 0)))
    body.append(C.cyl("dormer_glass", 0.25, 0.25, 0.04, (dx, dy_front - 0.06, 6.55), "indigo_dark", sides=14, rot=(math.pi / 2.0, 0, 0), bevel=0.0))
    # dormer roof: ridge along Y, curved tiles on both slopes
    y_back_d = -0.42
    for sx in (-1, 1):
        n = Vector((sx * (z_ridge_d - z_eave_d), 0.0, 0.95)).normalized()
        a = Vector((dx, dy_front - 0.16, z_ridge_d))
        b = Vector((dx, y_back_d, z_ridge_d))
        c = Vector((dx + sx * 0.95, y_back_d, z_eave_d))
        d = Vector((dx + sx * 0.95, dy_front - 0.16, z_eave_d))
        body.append(C.slab_quad("dormer_deck", a, b, c, d, n, 0.10, "terracotta_dark"))
        cols_d = 4
        for r in range(2):
            t_top = r / 2.0
            t_bot = min(1.0, (r + 1) / 2.0 + 0.08)
            off = 0.04 + (1 - r) * 0.008
            for cc in range(cols_d):
                yc = (dy_front - 0.16) + (cc + 0.5) * (y_back_d - (dy_front - 0.16)) / cols_d
                p_r = Vector((dx, yc, z_ridge_d))
                p_e = Vector((dx + sx * 0.95, yc, z_eave_d))
                C.add_curved_tile(body, "dormer_tile", p_r.lerp(p_e, t_top) + n * off, p_r.lerp(p_e, t_bot) + n * off,
                                  0.30, C._tile_mat(r, cc), n, thickness=0.03, arc_segs=4)
    for k in range(3):
        y0 = dy_front - 0.18 + k * 0.42
        C.add_curved_tile(body, "dormer_ridge", (dx, y0, z_ridge_d + 0.07), (dx, y0 + 0.44, z_ridge_d + 0.07), 0.28,
                          "terracotta_dark", (0, 0, 1), sag=0.13, thickness=0.03, arc_segs=4)
    # --- sacks and grain pots ---
    add_sack_hd(body, (4.55, -1.45, 0.0), s=1.0, rot_z=0.15)
    add_sack_hd(body, (4.60, -0.75, 0.0), s=0.96, rot_z=-0.10)
    add_sack_hd(body, (4.50, -0.05, 0.0), s=0.98, rot_z=0.20)
    add_sack_hd(body, (4.55, -1.10, 0.50), s=0.85, rot_z=0.35)
    add_sack_hd(body, (4.55, -0.40, 0.50), s=0.85, rot_z=-0.25)
    add_sack_hd(body, (4.55, -0.75, 0.98), s=0.75, rot_z=0.10, open_top=True, spill=True)
    add_sack_hd(body, (-4.55, -1.90, 0.0), s=0.98, rot_z=-0.15)
    add_sack_hd(body, (-4.60, -1.20, 0.0), s=0.95, rot_z=0.10)
    add_sack_hd(body, (-4.55, -1.55, 0.50), s=0.84, rot_z=0.30)
    add_grain_pot_hd(body, (-1.95, -2.32, 0.0), s=0.85)
    add_grain_pot_hd(body, (1.95, -2.32, 0.0), s=0.85)
    add_grain_pot_hd(body, (-4.55, -2.15, 0.0), s=1.15)
    add_grain_pot_hd(body, (4.55, -2.15, 0.0), s=1.15)
    # --- extra life: string cot, tulsi pot, garlands, wall lamps, brick patches ---
    C.add_string_cot(body, (5.05, -2.20, 0.0), rot_z=0.0, length=1.75, width=0.88, height=0.46, pillow=True)
    C.add_tulsi(body, (-2.95, -2.42, 0.0), scale=0.85, pedestal=True)
    C.add_garland(body, (-1.70, -2.42, 3.62), (0.0, -2.42, 3.62), sag=0.30, leaves=16, flowers=3)
    C.add_garland(body, (0.0, -2.42, 3.62), (1.70, -2.42, 3.62), sag=0.30, leaves=16, flowers=3)
    C.add_wall_lamp(body, (-1.95, -2.25, 3.05), facing="-Y", scale=1.0, arm=0.28)
    C.add_wall_lamp(body, (1.95, -2.25, 3.05), facing="-Y", scale=1.0, arm=0.28)
    C.add_brick_patch(body, (3.72, -2.252, 0.50), 0.52, 0.95, facing="-Y", plaster_mat="limewash", seed=8, cols=2, courses=3)
    C.add_brick_patch(body, (4.002, -1.85, 0.50), 0.52, 0.95, facing="+X", plaster_mat="limewash", seed=9, cols=2, courses=3)
    add_crack(body, [(3.78, 1.55), (3.70, 1.90), (3.82, 2.25), (3.74, 2.60)], -2.252, 0.03, "stone_dark")

    # --- root empty + body + separate sliding double door child ---
    root = bpy.data.objects.new("grain_store", None)
    bpy.context.scene.collection.objects.link(root)
    body_obj = C.join_objs(body, "body")
    body_obj.parent = root

    # double door leaf in local coords: x[-1.3,1.3], y[-0.07,0.07], z[0,3.1]
    d = []
    d.append(C.box("leaf", (2.6, 0.14, 3.1), (0, 0, 1.55), "indigo", bevel=0.02, bevel_segments=2))
    for sx in (-1, 1):
        d.append(C.box("border_v", (0.14, 0.04, 3.1), (sx * 1.23, -0.075, 1.55), "wood", bevel=0.012))
    for zz in (0.07, 3.03):
        d.append(C.box("border_h", (2.32, 0.04, 0.14), (0, -0.075, zz), "wood", bevel=0.012))
    d.append(C.box("seam", (0.08, 0.04, 2.82), (0, -0.075, 1.55), "wood", bevel=0.012))
    for zz in (1.03, 2.07):
        d.append(C.box("band", (2.32, 0.035, 0.10), (0, -0.08, zz), "turmeric", bevel=0.01))
    for sx in (-1, 1):
        for zc in (0.52, 1.55, 2.58):
            d.append(C.box("panel", (0.86, 0.03, 0.72), (sx * 0.64, -0.08, zc), "indigo_dark", bevel=0.018, bevel_segments=1))
            pts = [(sx * 0.64 + math.cos(math.pi * i / 4.0) * 0.12, -0.10, zc + math.sin(math.pi * i / 4.0) * 0.12) for i in range(8)]
            d.append(C.make_obj("stud", pts, [tuple(range(8))], "gold", recalc=False, flat=True))
            for k in (-1, 1):
                d.append(C.uvsphere("panel_stud", 0.024, (sx * 0.64 + k * 0.30, -0.10, zc + k * 0.24), "gold", segs=5, rings=3))
    for sx in (-1, 1):
        d.append(C.torus("ring_handle", 0.16, 0.04, (sx * 0.22, -0.13, 1.55), "gold", major_segs=12, minor_segs=5,
                         rot=(math.pi / 2.0, 0, 0)))
        d.append(C.uvsphere("ring_boss", 0.06, (sx * 0.22, -0.11, 1.75), "gold", segs=8, rings=5))
    door_obj = C.join_objs(d, "door")
    door_obj.location = (0.0, -2.38, 0.50)
    door_obj.parent = root
    return [root]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("house_tile_a", build_house_tile_a, "earth"),
    ("house_tile_b", build_house_tile_b, "earth"),
    ("grain_store", build_grain_store, "earth"),
    ("porch_avva", build_porch_avva, "earth"),
]

LIMITS = {"house_tile_a": 15000, "house_tile_b": 15000, "grain_store": 25000, "porch_avva": 15000}


def _all_meshes(roots):
    out = []
    for r in roots:
        if r.type == "MESH":
            out.append(r)
        for ch in r.children:
            if ch.type == "MESH":
                out.append(ch)
    return out


def build_all(only=None, render=True):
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
        path = C.export_glb(name, roots, vc_variation=0.10, vc_tint=0.025)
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
            r.location = ((idx - 1.5) * 11.0, 0.0, 0.0)
    C._plane_obj("LibraryGround", 120, 120, (0, 0, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 44.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 55.0
    cam.location = (0.579 * D, -0.579 * D, 2.5 + 0.574 * D)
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
    C.save_blend(os.path.join(C.BLENDER_DIR, "houses.blend"))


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
    stats_path = os.path.join(C.BLENDER_DIR, "stats_houses.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE houses:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
