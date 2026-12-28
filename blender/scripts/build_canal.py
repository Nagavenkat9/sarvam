"""Build the high-detail Level 3 canal-gate models:
canal_gate, trench, trench_props, clay_gate, clay_gate_broken, clay_bank, water_pot, writing_seat.

Run:  blender --background --factory-startup --python blender/scripts/build_canal.py
      (optional) -- --only canal_gate,trench

Same names, footprints, origins, facing and colours as before.
Smooth shading, bevels, vertex colours. canal_gate limit 25,000; trench/trench_props 15,000;
clay_gate / clay_gate_broken / clay_bank / water_pot / writing_seat 2,500.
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
# Helpers
# ===========================================================================

def flat_xz(name, pts_xz, y, mat):
    v = [(x, y, z) for x, z in pts_xz]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def flat_yz(name, pts_yz, x, mat):
    v = [(x, y, z) for y, z in pts_yz]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def flat_xy(name, pts_xy, z, mat):
    v = [(x, y, z) for x, y in pts_xy]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def crack_xz(objs, pts, y, width, mat):
    for i in range(len(pts) - 1):
        (x0, z0), (x1, z1) = pts[i], pts[i + 1]
        dx, dz = x1 - x0, z1 - z0
        L = math.hypot(dx, dz)
        if L < 1e-6:
            continue
        nx, nz = -dz / L * width / 2.0, dx / L * width / 2.0
        objs.append(flat_xz("crack", [(x0 + nx, z0 + nz), (x1 + nx, z1 + nz),
                                      (x1 - nx, z1 - nz), (x0 - nx, z0 - nz)], y, mat))


def crack_yz(objs, pts, x, width, mat):
    for i in range(len(pts) - 1):
        (y0, z0), (y1, z1) = pts[i], pts[i + 1]
        dy, dz = y1 - y0, z1 - z0
        L = math.hypot(dy, dz)
        if L < 1e-6:
            continue
        ny, nz = -dz / L * width / 2.0, dy / L * width / 2.0
        objs.append(flat_yz("crack", [(y0 + ny, z0 + nz), (y1 + ny, z1 + nz),
                                      (y1 - ny, z1 - nz), (y0 - ny, z0 - nz)], x, mat))


def arch_pts(w, z_bottom, z_spring, n=8):
    r = w / 2.0
    pts = [(-r, z_bottom), (r, z_bottom), (r, z_spring)]
    for k in range(1, n):
        a = math.pi * k / n
        pts.append((math.cos(a) * r, z_spring + math.sin(a) * r))
    pts.append((-r, z_spring))
    return pts


def hnoise(i, seed=0.0):
    h = math.sin((i + 1) * 12.9898 + seed * 7.13) * 43758.5453
    return h - math.floor(h)


# ===========================================================================
# 1. canal_gate (hero building): wooden gate between two stone towers over water
# ===========================================================================

def _stone_tower(objs, sx):
    tx = sx * 2.9
    # pier + base course + tapered body + cap
    objs.append(C.box("pier", (2.0, 2.6, 0.55), (tx, 0, 0.275), "stone_dark", bevel=0.03, bevel_segments=2))
    objs.append(C.box("tower_base", (2.0, 2.4, 0.35), (tx, 0, 0.725), "stone_dark", bevel=0.03, bevel_segments=2))
    objs.append(C.tapered_box("tower_body", 1.8, 2.2, 1.65, 2.05, 3.90, (tx, 0, 0.90), "stone", bevel=0.03, bevel_segments=2))
    objs.append(C.box("tower_cap", (1.95, 2.35, 0.22), (tx, 0, 4.91), "stone_dark", bevel=0.03, bevel_segments=2))
    # crenellations with cap stones
    for mx in (-0.62, 0.0, 0.62):
        for my in (-0.95, 0.95):
            objs.append(C.box("merlon", (0.42, 0.28, 0.43), (tx + mx, my, 5.235), "stone", bevel=0.02))
            objs.append(C.box("merlon_cap", (0.48, 0.34, 0.07), (tx + mx, my, 5.485), "stone_dark", bevel=0.015))
    for my in (-0.38, 0.38):
        objs.append(C.box("merlon", (0.28, 0.42, 0.43), (tx + sx * 0.80, my, 5.235), "stone", bevel=0.02))
        objs.append(C.box("merlon_cap", (0.34, 0.48, 0.07), (tx + sx * 0.80, my, 5.485), "stone_dark", bevel=0.015))
    # arched window on the front face
    wz, wy = 3.15, -1.075
    frame = [(tx + x, wy, z) for x, z in arch_pts(0.66, wz - 0.42, wz + 0.06)]
    inner = [(tx + x, wy - 0.012, z) for x, z in arch_pts(0.46, wz - 0.32, wz + 0.06)]
    objs.append(C.make_obj("win_frame", frame, [tuple(range(len(frame)))], "stone_dark", recalc=False, flat=True))
    objs.append(C.make_obj("win_dark", inner, [tuple(range(len(inner)))], "indigo_dark", recalc=False, flat=True))
    objs.append(C.box("win_sill", (0.84, 0.14, 0.09), (tx, wy - 0.03, wz - 0.46), "stone_dark", bevel=0.02))
    for bx in (-0.11, 0.11):
        objs.append(C.box("win_bar", (0.035, 0.04, 0.62), (tx + bx, wy - 0.03, wz - 0.10), "iron", bevel=0.008))
    # stone course lines + outer pilaster + corner quoins
    for cz in (1.55, 2.25, 4.15, 4.55):
        objs.append(C.box("course_line", (1.55, 0.035, 0.06), (tx, wy - 0.005, cz), "stone_dark", bevel=0.012))
    objs.append(C.box("pilaster", (0.20, 0.08, 3.85), (tx + sx * 0.72, wy - 0.01, 2.85), "stone_dark", bevel=0.02))
    for k in range(5):
        qz = 1.05 + k * 0.72
        objs.append(C.box("quoin", (0.26, 0.10, 0.30), (tx + sx * 0.80, wy - 0.01, qz), "stone_dark", bevel=0.02))
        objs.append(C.box("quoin_side", (0.10, 0.30, 0.30), (tx + sx * 0.905, -0.86, qz), "stone_dark", bevel=0.02))
    # carved medallion above the window
    objs.append(C.cyl("tower_medallion", 0.16, 0.14, 0.06, (tx, wy - 0.02, 4.05), "stone_dark", sides=12,
                      rot=(math.pi / 2.0, 0, 0), bevel=0.015))
    objs.append(C.uvsphere("tower_medallion_gem", 0.06, (tx, wy - 0.07, 4.05), "turmeric", segs=8, rings=5))
    # flag pole + waving turmeric flag + gold knob
    fx = tx + sx * 0.55
    objs.append(C.cyl("flag_pole", 0.045, 0.038, 1.05, (fx, 0.35, 5.50), "wood", sides=8, bevel=0.01))
    objs.append(C.uvsphere("flag_knob", 0.065, (fx, 0.35, 6.58), "gold", segs=8, rings=5))
    # flag as a slightly wavy 3-segment strip
    fv = []
    for k in range(4):
        t = k / 3.0
        px = fx + sx * (0.04 + 0.50 * t)
        pz = 6.38 - 0.10 * t + 0.05 * math.sin(t * 5.0)
        fv.append((px, 0.35, pz))
        fv.append((px, 0.35, pz - 0.30 + 0.05 * t))
    ff = []
    for k in range(3):
        a = k * 2
        ff.append((a, a + 2, a + 3, a + 1))
    objs.append(C.make_obj("flag", fv, ff, "turmeric", recalc=False, flat=True))
    # small stone steps at the base on the outer side
    for k in range(2):
        objs.append(C.box("tower_step", (0.30, 1.2, 0.16), (tx + sx * (1.05 + k * 0.16), 0, 0.08 + k * 0.16), "stone_dark", bevel=0.02))


def build_canal_gate():
    objs = []
    # --- water base 8.0 x 3.2, top at z=0.25 ---
    objs.append(C.box("water", (8.0, 3.2, 0.25), (0, 0, 0.125), "water", bevel=0.02))
    for (rx, ry, rw, rd) in ((-2.9, -1.25, 1.0, 0.09), (-0.4, -1.15, 0.8, 0.08), (1.4, -1.3, 0.9, 0.08),
                             (-1.2, 1.25, 0.8, 0.08), (2.6, 1.15, 0.9, 0.09), (0.2, 0.9, 0.7, 0.07),
                             (-3.4, 1.05, 0.6, 0.06), (3.3, -1.05, 0.55, 0.06)):
        objs.append(flat_xy("ripple", [(rx - rw / 2, ry - rd / 2), (rx + rw / 2, ry - rd / 2),
                                       (rx + rw / 2, ry + rd / 2), (rx - rw / 2, ry + rd / 2)], 0.256, "water_light"))
    # --- two stone towers ---
    for sx in (-1, 1):
        _stone_tower(objs, sx)
    # --- wooden double gate between the towers ---
    gate_y = -0.15
    for sx in (-1, 1):
        for k in range(5):
            px = sx * (0.195 + k * 0.39)
            mat = "wood_mid" if k % 2 == 0 else "wood_light"
            objs.append(C.box("gate_plank", (0.385, 0.16, 3.40), (px, gate_y, 1.95), mat, bevel=0.015))
        for bz in (0.85, 3.05):
            objs.append(C.box("gate_beam", (1.95, 0.10, 0.22), (sx * 0.975, gate_y - 0.13, bz), "wood", bevel=0.02))
            for k in (-1, 0, 1):
                objs.append(C.uvsphere("gate_stud", 0.065, (sx * (0.975 + k * 0.62), gate_y - 0.19, bz), "gold", segs=6, rings=4,
                                       scale=(1.0, 0.5, 1.0)))
        # iron hinge straps + rivets
        for hz in (0.55, 3.35):
            objs.append(C.box("gate_hinge", (0.55, 0.06, 0.10), (sx * 1.62, gate_y - 0.10, hz), "iron", bevel=0.012))
            for k in range(2):
                objs.append(C.uvsphere("hinge_rivet", 0.035, (sx * (1.45 + k * 0.28), gate_y - 0.14, hz), "iron_light", segs=6, rings=4))
        objs.append(C.beam_box("gate_brace", (sx * 0.25, gate_y - 0.12, 1.05), (sx * 1.70, gate_y - 0.12, 2.85),
                               0.10, 0.08, "wood", bevel=0.015))
        # big ring handle
        objs.append(C.torus("gate_ring", 0.14, 0.035, (sx * 0.22, gate_y - 0.22, 1.75), "gold", major_segs=12, minor_segs=5,
                            rot=(math.pi / 2.0, 0, 0)))
        objs.append(C.uvsphere("gate_ring_boss", 0.06, (sx * 0.22, gate_y - 0.20, 1.93), "gold", segs=8, rings=5))
    # --- stone lintel over the gate + carved diamond + medallion ---
    objs.append(C.box("lintel", (4.3, 0.55, 0.42), (0, -0.10, 3.86), "stone_dark", bevel=0.03, bevel_segments=2))
    objs.append(C.box("lintel_band", (4.3, 0.60, 0.10), (0, -0.10, 4.10), "stone", bevel=0.02))
    pts = [(0, -0.39, 3.70), (0.20, -0.39, 3.86), (0, -0.39, 4.02), (-0.20, -0.39, 3.86)]
    objs.append(C.make_obj("lintel_diamond", pts, [(0, 1, 2, 3)], "turmeric", recalc=False, flat=True))
    objs.append(C.cyl("lintel_medallion", 0.10, 0.09, 0.05, (0, -0.40, 3.86), "gold", sides=12, rot=(math.pi / 2.0, 0, 0), bevel=0.012))
    # --- winch roller + ropes + crank above the gate ---
    objs.append(C.cyl("winch_roller", 0.12, 0.12, 3.3, (-1.65, -0.42, 3.42), "wood_light", sides=10,
                      rot=(0, math.pi / 2.0, 0), bevel=0.015))
    for rx in (-0.85, 0.85):
        objs.append(C.capsule("winch_rope", (rx, -0.42, 3.42), (rx, gate_y - 0.10, 3.65), 0.028, 0.028, "sack", sides=6,
                              cap_rings=2, body_rings=1))
    objs.append(C.beam_box("winch_crank_a", (1.65, -0.42, 3.42), (1.85, -0.42, 3.42), 0.06, 0.06, "wood", bevel=0.012))
    objs.append(C.beam_box("winch_crank_b", (1.85, -0.42, 3.42), (1.85, -0.42, 3.18), 0.06, 0.06, "wood", bevel=0.012))
    objs.append(C.uvsphere("winch_crank_knob", 0.055, (1.85, -0.42, 3.15), "wood_light", segs=8, rings=5))
    # --- wooden gallery on top of the lintel, railing and curved-tile roof ---
    gy = -0.10
    objs.append(C.box("gallery_deck", (4.0, 1.25, 0.14), (0, gy, 4.24), "wood_light", bevel=0.02))
    for sy in (-0.55, 0.35):
        objs.append(C.box("gallery_beam", (4.0, 0.16, 0.16), (0, gy + sy, 4.11), "wood", bevel=0.02))
    for sx in (-1, 1):
        for sy in (-0.52, 0.32):
            objs.append(C.box("gallery_post", (0.12, 0.12, 0.62), (sx * 1.82, gy + sy, 4.62), "wood", bevel=0.015))
    for sx in (-1, 1):
        objs.append(C.box("rail_post", (0.08, 0.08, 0.36), (sx * 0.62, gy - 0.56, 4.49), "wood", bevel=0.012))
    for sy in (-0.56, 0.36):
        objs.append(C.box("top_rail", (3.9, 0.08, 0.08), (0, gy + sy, 4.86), "wood", bevel=0.015))
        objs.append(C.box("mid_rail", (3.9, 0.06, 0.06), (0, gy + sy, 4.58), "wood_light", bevel=0.012))
    C.add_tiled_gable_roof(objs, 2.15, gy - 0.95, gy + 0.95, 4.95, 5.62, rows=2, cols=6, rafters=4,
                           finials=True, finial_scale=0.6)
    # hanging lantern on the gallery front
    C.add_wall_lamp(objs, (0.0, gy - 0.62, 4.55), facing="-Y", scale=0.7, arm=0.18)
    # --- damp crack / wet line on the right tower front near the gate ---
    wy = -1.09
    wet = [(2.22, 3.62), (2.36, 3.30), (2.24, 3.02), (2.42, 2.70), (2.30, 2.38), (2.46, 2.05),
           (2.34, 1.72), (2.48, 1.38), (2.38, 1.05), (2.46, 0.62)]
    crack_xz(objs, wet, wy, 0.13, "water")
    crack_xz(objs, wet, wy - 0.006, 0.055, "water_light")
    crack_xz(objs, [(x + 0.07, z) for x, z in wet], wy - 0.012, 0.04, "indigo_dark")
    stain = [(2.10, 3.55), (2.55, 3.45), (2.62, 2.60), (2.50, 1.80), (2.58, 1.00), (2.30, 0.60),
             (2.16, 1.20), (2.22, 2.20), (2.08, 2.90)]
    objs.append(flat_xz("damp_stain", stain, wy - 0.018, "stone_dark"))
    # wet crack on the right gate leaf + trickle at the base
    crack_xz(objs, [(0.85, 3.30), (0.98, 2.95), (0.86, 2.60), (1.02, 2.20), (0.90, 1.80), (1.00, 1.40)],
             gate_y - 0.20, 0.07, "water")
    crack_xz(objs, [(0.85, 3.30), (0.98, 2.95), (0.86, 2.60), (1.02, 2.20), (0.90, 1.80), (1.00, 1.40)],
             gate_y - 0.206, 0.03, "water_light")
    objs.append(flat_xy("puddle", [(1.85, -1.55), (2.55, -1.58), (2.75, -1.35), (2.35, -1.18), (1.80, -1.28)],
                        0.258, "water_light"))
    # a few water drops falling from the crack
    for k, (dx, dz) in enumerate(((2.44, 0.42), (2.40, 0.30), (2.47, 0.18))):
        objs.append(C.uvsphere("drop", 0.035, (dx, -1.10, dz), "water_light", segs=6, rings=4, scale=(0.8, 0.8, 1.3)))
    return [C.join_objs(objs, "canal_gate")]


# ===========================================================================
# 2 & 3. trench / trench_props (6.0 m earth block with a dug pit)
# ===========================================================================

def _trench_earth(objs, cracks=True, rim_clods=True):
    """6.0 x 2.0 x 0.85 earth block with a 5.2 x 1.1 pit, floor at z=0.12, layered soil."""
    # outer earth block: topsoil band + subsoil band + base band
    for (z0, h, mat) in ((0.0, 0.28, "stone_dark"), (0.28, 0.30, "sack_dark"), (0.58, 0.27, "wood_light")):
        zc = z0 + h / 2.0
        objs.append(C.box("earth_n", (6.0, 0.45, h), (0, 0.775, zc), mat, bevel=0.02))
        objs.append(C.box("earth_s", (6.0, 0.45, h), (0, -0.775, zc), mat, bevel=0.02))
        objs.append(C.box("earth_w", (0.40, 1.10, h), (-2.80, 0, zc), mat, bevel=0.02))
        objs.append(C.box("earth_e", (0.40, 1.10, h), (2.80, 0, zc), mat, bevel=0.02))
    objs.append(C.box("pit_floor", (5.20, 1.10, 0.12), (0, 0, 0.06), "sack_dark", bevel=0.02))
    # inner walls: layered strata (topsoil, subsoil, deep soil)
    for (z0, h, mat) in ((0.12, 0.24, "wood_light"), (0.36, 0.24, "sack_dark"), (0.60, 0.25, "wood_light")):
        zc = z0 + h / 2.0
        objs.append(C.box("wall_n", (5.20, 0.04, h), (0, 0.53, zc), mat, bevel=0.012))
        objs.append(C.box("wall_s", (5.20, 0.04, h), (0, -0.53, zc), mat, bevel=0.012))
        objs.append(C.box("wall_w", (0.04, 1.10, h), (-2.58, 0, zc), mat, bevel=0.012))
        objs.append(C.box("wall_e", (0.04, 1.10, h), (2.58, 0, zc), mat, bevel=0.012))
    # embedded stones in the inner walls
    stones = [(-2.15, 0.30, 0.13, "stone"), (-1.05, 0.55, 0.11, "stone_dark"), (0.25, 0.28, 0.12, "stone"),
              (1.35, 0.62, 0.10, "stone_dark"), (2.25, 0.34, 0.12, "stone"), (-0.45, 0.68, 0.09, "stone")]
    for (sx, sz, sr, sm) in stones:
        objs.append(C.uvsphere("wall_stone", sr, (sx, 0.50, sz), sm, segs=8, rings=5, scale=(1.2, 0.6, 0.85)))
    # rim clods and rocks
    if rim_clods:
        clods = [(-2.60, 0.86, 0.90, 0.16), (-1.65, 0.90, 0.88, 0.13), (-0.55, 0.86, 0.91, 0.15),
                 (0.65, 0.90, 0.88, 0.12), (1.75, 0.86, 0.90, 0.16), (2.65, 0.84, 0.89, 0.13),
                 (-2.25, -0.88, 0.89, 0.13), (0.15, -0.90, 0.88, 0.12), (2.30, -0.86, 0.90, 0.15),
                 (-1.20, -0.86, 0.88, 0.10), (1.20, 0.88, 0.89, 0.11), (-2.82, 0.15, 0.90, 0.12),
                 (2.82, -0.20, 0.90, 0.12)]
        for k, (cx, cy, cz, r) in enumerate(clods):
            mat = "wood_light" if k % 3 == 0 else ("sack_dark" if k % 3 == 1 else "stone_dark")
            objs.append(C.uvsphere("clod", r, (cx, cy, cz), mat, segs=8, rings=5, scale=(1.25, 0.85, 0.65),
                                   rot=(0.2 * math.sin(k), 0.2 * math.cos(k), k * 0.7)))
    # roots poking out of the north wall
    for (rx, rz, dx, dz) in ((-2.25, 0.62, 0.24, -0.10), (0.15, 0.70, 0.20, -0.15), (2.25, 0.50, 0.22, 0.06),
                             (-0.85, 0.48, 0.16, 0.08), (1.55, 0.42, 0.18, -0.06)):
        objs.append(C.capsule("root", (rx, 0.52, rz), (rx + dx, 0.34, rz + dz), 0.035, 0.015, "wood", sides=6,
                              cap_rings=2, body_rings=1))
    if cracks:
        # big cracks on the visible inner walls (north wall faces -Y, west wall faces +X)
        crack_xz(objs, [(-1.85, 0.82), (-1.62, 0.64), (-1.76, 0.48), (-1.48, 0.33), (-1.58, 0.14)], 0.505, 0.07, "wood")
        crack_xz(objs, [(-1.62, 0.64), (-1.42, 0.70), (-1.30, 0.62)], 0.505, 0.045, "wood")
        crack_xz(objs, [(0.50, 0.83), (0.75, 0.66), (0.62, 0.52), (0.90, 0.37), (0.82, 0.18)], 0.505, 0.075, "wood")
        crack_xz(objs, [(0.75, 0.66), (0.98, 0.72), (1.10, 0.64)], 0.505, 0.045, "wood")
        crack_xz(objs, [(1.70, 0.80), (1.92, 0.62), (1.78, 0.47), (2.02, 0.30), (1.94, 0.16)], 0.505, 0.065, "wood")
        crack_xz(objs, [(-0.40, 0.76), (-0.20, 0.60), (-0.34, 0.44), (-0.12, 0.27)], 0.505, 0.055, "wood")
        crack_yz(objs, [(-0.34, 0.80), (-0.08, 0.63), (-0.24, 0.48), (0.10, 0.32), (0.0, 0.16)], -2.555, 0.07, "wood")
        crack_yz(objs, [(-0.08, 0.63), (0.18, 0.68), (0.30, 0.58)], -2.555, 0.045, "wood")
        crack_yz(objs, [(0.28, 0.72), (0.12, 0.55), (0.34, 0.40)], -2.555, 0.055, "wood")
        # cracks on the outer front face (south side)
        crack_xz(objs, [(-1.00, 0.80), (-0.75, 0.63), (-0.90, 0.46), (-0.60, 0.28), (-0.70, 0.08)], -1.005, 0.075, "wood")
        crack_xz(objs, [(-0.75, 0.63), (-0.52, 0.68), (-0.40, 0.58)], -1.005, 0.045, "wood")
        crack_xz(objs, [(1.30, 0.74), (1.52, 0.57), (1.38, 0.40), (1.66, 0.22)], -1.005, 0.07, "wood")
        crack_xz(objs, [(0.25, 0.70), (0.42, 0.52), (0.30, 0.34), (0.48, 0.16)], -1.005, 0.06, "wood")
        # cracks on the top rim
        crack_xy = [(-2.2, 0.86), (-1.9, 0.92), (-1.6, 0.84)]
        for i in range(len(crack_xy) - 1):
            (x0, y0), (x1, y1) = crack_xy[i], crack_xy[i + 1]
            dx, dy = x1 - x0, y1 - y0
            L = math.hypot(dx, dy)
            nx, ny = -dy / L * 0.03, dx / L * 0.03
            objs.append(flat_xy("rim_crack", [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)],
                                0.856, "wood"))


def build_trench():
    objs = []
    _trench_earth(objs, cracks=True, rim_clods=True)
    # a few loose clods on the pit floor
    for (cx, cy, cz, r, mat) in ((-1.8, 0.15, 0.17, 0.10, "sack_dark"), (-0.4, -0.20, 0.16, 0.08, "wood_light"),
                                 (0.9, 0.18, 0.17, 0.09, "sack_dark"), (2.0, -0.15, 0.16, 0.08, "wood_light")):
        objs.append(C.uvsphere("floor_clod", r, (cx, cy, cz), mat, segs=8, rings=5, scale=(1.2, 0.9, 0.7)))
    return [C.join_objs(objs, "trench")]


def build_trench_props():
    objs = []
    _trench_earth(objs, cracks=False, rim_clods=True)
    # outer front face keeps a couple of cracks
    crack_xz(objs, [(-1.00, 0.80), (-0.75, 0.63), (-0.90, 0.46), (-0.60, 0.28), (-0.70, 0.08)], -1.005, 0.075, "wood")
    crack_xz(objs, [(1.30, 0.74), (1.52, 0.57), (1.38, 0.40), (1.66, 0.22)], -1.005, 0.07, "wood")
    # vertical shoring posts along both long inner walls
    for px in (-2.25, -1.35, -0.45, 0.45, 1.35, 2.25):
        for sy in (-1, 1):
            objs.append(C.box("shore_post", (0.12, 0.12, 0.73), (px, sy * 0.44, 0.485), "wood", bevel=0.015))
            objs.append(C.uvsphere("shore_nail", 0.022, (px, sy * 0.375, 0.80), "iron", segs=6, rings=4))
    # horizontal shoring planks against the inner walls (3 rows per side)
    for sy in (-1, 1):
        for (zz, mat) in ((0.25, "wood_light"), (0.48, "wood_mid"), (0.71, "wood_light")):
            objs.append(C.box("shore_plank", (5.20, 0.06, 0.20), (0, sy * 0.52, zz), mat, bevel=0.012))
    # end wall shoring
    for sx in (-1, 1):
        for py in (-0.28, 0.28):
            objs.append(C.box("shore_post_end", (0.12, 0.12, 0.73), (sx * 2.50, py, 0.485), "wood", bevel=0.015))
        for (zz, mat) in ((0.25, "wood_light"), (0.48, "wood_mid"), (0.71, "wood_light")):
            objs.append(C.box("shore_plank_end", (0.06, 1.10, 0.20), (sx * 2.55, 0, zz), mat, bevel=0.012))
    # cross beams spanning the trench at the top + rope lashings
    for bx in (-1.8, 0.0, 1.8):
        objs.append(C.box("cross_beam", (0.16, 2.14, 0.14), (bx, 0, 0.90), "wood", bevel=0.02))
        for sy in (-1, 1):
            objs.append(C.torus("beam_lash", 0.11, 0.028, (bx, sy * 0.90, 0.90), "sack", major_segs=8, minor_segs=4,
                                rot=(0, math.pi / 2.0, 0)))
    # diagonal braces from the cross beams down to the shoring posts
    for bx in (-1.8, 1.8):
        for sy in (-1, 1):
            objs.append(C.beam_box("brace", (bx, sy * 0.98, 0.90), (bx, sy * 0.46, 0.52), 0.08, 0.08, "wood_light", bevel=0.012))
    # plank walkway across the trench on the middle cross beam
    for i, px in enumerate((-0.42, -0.14, 0.14, 0.42)):
        objs.append(C.box("walk_plank", (0.26, 2.10, 0.06), (px, 0, 1.00), "wood_light" if i % 2 == 0 else "wood_mid", bevel=0.012))
    # safety flag on a pole at the left end + small lantern on the right
    objs.append(C.box("flag_pole", (0.05, 0.05, 0.85), (-2.75, -0.90, 1.27), "wood", bevel=0.012))
    objs.append(C.box("flag", (0.34, 0.03, 0.22), (-2.56, -0.90, 1.56), "turmeric", bevel=0.012))
    objs.append(C.box("flag_stripe", (0.34, 0.035, 0.06), (-2.56, -0.90, 1.56), "red", bevel=0.01))
    C.add_wall_lamp(objs, (2.72, -0.92, 1.05), facing="-Y", scale=0.8, arm=0.20)
    return [C.join_objs(objs, "trench_props")]


# ===========================================================================
# 4 & 5. clay_gate / clay_gate_broken (0.8 m wide on a flat stone)
# ===========================================================================

def _clay_base(objs, chipped=True):
    objs.append(C.box("stone_base", (0.80, 0.60, 0.08), (0, 0, 0.04), "stone", bevel=0.025, bevel_segments=2))
    objs.append(C.box("stone_top", (0.72, 0.52, 0.03), (0, 0, 0.095), "stone_light", bevel=0.02))
    if chipped:
        for (cx, cy, r, mat) in ((-0.36, 0.24, 0.045, "stone_dark"), (0.37, -0.20, 0.04, "stone_dark"),
                                 (0.30, 0.27, 0.035, "stone")):
            objs.append(C.uvsphere("stone_chip", r, (cx, cy, 0.06), mat, segs=8, rings=5, scale=(1.2, 1.0, 0.6)))


def build_clay_gate():
    objs = []
    _clay_base(objs)
    # clay water strip
    objs.append(C.box("clay_water", (0.56, 0.16, 0.03), (0, -0.12, 0.125), "water", bevel=0.01))
    # two lumpy clay towers + caps + crenellations
    for sx in (-1, 1):
        rings = []
        for (zz, rr) in ((0.11, 0.095), (0.20, 0.085), (0.32, 0.075), (0.44, 0.070)):
            rings.append(C.ellipse_ring(sx * 0.22, 0.0, zz, rr, rr * 1.05, n=10))
        objs.append(C.loft("clay_tower", rings, "clay", cap_start=True, cap_end=True))
        objs.append(C.box("clay_cap", (0.18, 0.20, 0.05), (sx * 0.22, 0.0, 0.475), "clay_dark", bevel=0.015))
        for k in (-1, 1):
            objs.append(C.box("clay_merlon", (0.05, 0.05, 0.05), (sx * 0.22 + k * 0.05, -0.06, 0.52), "clay", bevel=0.01))
    # clay gate + lintel + planks
    objs.append(C.box("clay_gate", (0.28, 0.08, 0.22), (0, -0.02, 0.22), "clay_dark", bevel=0.015))
    for k in (-1, 0, 1):
        objs.append(C.box("clay_plank", (0.02, 0.02, 0.20), (k * 0.08, -0.065, 0.22), "clay", bevel=0.006))
    objs.append(C.box("clay_lintel", (0.38, 0.10, 0.06), (0, -0.02, 0.37), "clay", bevel=0.015))
    # little crack + wet line on the right tower
    crack_xz(objs, [(0.22, 0.44), (0.26, 0.34), (0.20, 0.25), (0.25, 0.16)], -0.098, 0.022, "clay_dark")
    crack_xz(objs, [(0.25, 0.40), (0.28, 0.30), (0.23, 0.20)], -0.101, 0.012, "water_light")
    # tiny clay flag on the left tower
    objs.append(C.cyl("clay_flagpole", 0.008, 0.007, 0.14, (-0.22, 0.0, 0.50), "clay_dark", sides=6, bevel=0.0))
    objs.append(C.box("clay_flag", (0.07, 0.012, 0.045), (-0.18, 0.0, 0.61), "turmeric", bevel=0.006))
    return [C.join_objs(objs, "clay_gate")]


def build_clay_gate_broken():
    objs = []
    _clay_base(objs)
    # leaning / snapped clay towers (cap sits on the leaning tower)
    objs.append(C.tapered_box("clay_tower_l", 0.17, 0.19, 0.13, 0.15, 0.30, (-0.24, 0.0, 0.11), "clay",
                              rot=(0, 0.30, 0), bevel=0.02, bevel_segments=2))
    objs.append(C.box("clay_cap_l", (0.17, 0.19, 0.05), (-0.151, 0.0, 0.42), "clay_dark", rot=(0, 0.30, 0), bevel=0.015))
    objs.append(C.tapered_box("clay_tower_r", 0.17, 0.19, 0.15, 0.17, 0.17, (0.24, 0.0, 0.11), "clay",
                              rot=(0, -0.12, 0), bevel=0.02, bevel_segments=2))
    objs.append(C.box("clay_cap_r", (0.17, 0.19, 0.05), (0.40, 0.10, 0.13), "clay_dark", rot=(0, 0, 0.5), bevel=0.015))
    # collapsed gate chunks (kept toward the back so the puddle shows in front)
    chunks = [(-0.06, 0.04, 0.16, 0.075, "clay_dark", (0.2, 0.3, 0.4)),
              (0.08, 0.00, 0.14, 0.062, "clay", (0.5, 0.1, 0.2)),
              (-0.14, -0.02, 0.13, 0.055, "clay", (0.1, 0.4, 0.7)),
              (0.18, -0.04, 0.12, 0.050, "clay_dark", (0.3, 0.2, 0.1)),
              (0.0, 0.14, 0.13, 0.055, "clay", (0.4, 0.5, 0.3)),
              (-0.28, 0.06, 0.12, 0.042, "clay_dark", (0.2, 0.1, 0.5)),
              (0.26, 0.16, 0.12, 0.040, "clay", (0.3, 0.3, 0.2))]
    for (cx, cy, cz, r, mat, rot) in chunks:
        objs.append(C.uvsphere("clay_chunk", r, (cx, cy, cz), mat, segs=8, rings=5, scale=(1.25, 0.95, 0.62), rot=rot))
    # broken lintel beam + snapped gate planks lying across
    objs.append(C.beam_box("clay_beam", (-0.16, 0.02, 0.16), (0.18, -0.04, 0.14), 0.07, 0.05, "clay_dark", bevel=0.012))
    for k, (px, py, ang) in enumerate(((-0.10, -0.10, 0.35), (0.06, -0.13, -0.25), (0.20, -0.11, 0.55))):
        objs.append(C.box("clay_plank_broken", (0.16, 0.035, 0.025), (px, py, 0.125), "clay", rot=(0, 0, ang), bevel=0.008))
    # water puddle spreading from the broken gate (visible in front)
    objs.append(flat_xy("puddle", [(-0.24, -0.10), (0.14, -0.12), (0.28, -0.19), (0.10, -0.25),
                                   (-0.16, -0.24), (-0.28, -0.17)], 0.113, "water"))
    objs.append(flat_xy("puddle_light", [(-0.08, -0.16), (0.08, -0.17), (0.14, -0.21), (-0.04, -0.22)],
                        0.116, "water_light"))
    # cracks across the stone base
    crack_xz(objs, [(-0.36, 0.07), (-0.26, 0.05), (-0.18, 0.08), (-0.08, 0.05)], -0.302, 0.022, "stone_dark")
    crack_xz(objs, [(0.10, 0.06), (0.22, 0.04), (0.34, 0.07)], -0.302, 0.02, "stone_dark")
    return [C.join_objs(objs, "clay_gate_broken")]


# ===========================================================================
# 6. clay_bank: mound of soft clay
# ===========================================================================

def build_clay_bank():
    objs = []
    objs.append(C.uvsphere("clay_big", 0.50, (0.0, 0.0, 0.20), "clay", segs=16, rings=10, scale=(1.20, 0.85, 0.58)))
    objs.append(C.uvsphere("clay_mid", 0.34, (0.38, -0.16, 0.15), "clay_dark", segs=14, rings=8, scale=(1.0, 0.9, 0.62)))
    objs.append(C.uvsphere("clay_small", 0.26, (-0.40, -0.20, 0.12), "clay", segs=12, rings=7, scale=(1.0, 0.9, 0.65)))
    objs.append(C.uvsphere("clay_lump_a", 0.14, (0.18, -0.42, 0.08), "clay_dark", segs=10, rings=6, scale=(1.2, 0.9, 0.7)))
    objs.append(C.uvsphere("clay_lump_b", 0.11, (-0.58, 0.05, 0.07), "clay", segs=10, rings=6, scale=(1.2, 0.9, 0.7)))
    # extra soft lumps and thumb scoops embedded in the mound
    objs.append(C.uvsphere("clay_lump_c", 0.20, (-0.22, 0.16, 0.36), "clay", segs=12, rings=7, scale=(1.0, 0.9, 0.55)))
    objs.append(C.uvsphere("clay_lump_d", 0.17, (0.22, 0.18, 0.33), "clay_dark", segs=12, rings=7, scale=(1.0, 0.9, 0.55)))
    objs.append(C.uvsphere("clay_scoop", 0.16, (-0.08, -0.20, 0.36), "clay_dark", segs=10, rings=6, scale=(1.2, 0.8, 0.35)))
    objs.append(C.uvsphere("clay_scoop2", 0.13, (0.34, -0.26, 0.27), "clay", segs=10, rings=6, scale=(1.2, 0.8, 0.35)))
    # small wet sheen sitting on the top surface + loose crumbs
    objs.append(C.uvsphere("clay_wet", 0.13, (0.04, -0.04, 0.487), "water_light", segs=10, rings=5, scale=(1.2, 0.75, 0.10)))
    for (cx, cy, cz, r, mat) in ((-0.62, -0.22, 0.06, 0.09, "clay_dark"), (0.55, 0.22, 0.07, 0.10, "clay"),
                                 (0.05, -0.52, 0.06, 0.08, "clay"), (-0.30, 0.30, 0.30, 0.12, "clay_dark")):
        objs.append(C.uvsphere("clay_crumb", r, (cx, cy, cz), mat, segs=8, rings=5, scale=(1.2, 0.9, 0.7)))
    return [C.join_objs(objs, "clay_bank")]


# ===========================================================================
# 7. water_pot: round pot
# ===========================================================================

def build_water_pot():
    objs = []
    specs = [(0.0, 0.13, 0.13), (0.06, 0.20, 0.20), (0.15, 0.25, 0.25), (0.25, 0.275, 0.275),
             (0.34, 0.265, 0.265), (0.42, 0.22, 0.22), (0.49, 0.15, 0.15), (0.54, 0.14, 0.14),
             (0.58, 0.17, 0.17), (0.61, 0.185, 0.185)]
    rings = [C.ellipse_ring(0, 0, z, rx, ry, n=16) for (z, rx, ry) in specs]
    objs.append(C.loft("pot_body", rings, "terracotta", cap_start=True, cap_end=False))
    objs.append(C.torus("pot_band", 0.272, 0.020, (0, 0, 0.29), "turmeric", major_segs=18, minor_segs=5))
    objs.append(C.torus("pot_band2", 0.225, 0.016, (0, 0, 0.42), "terracotta_dark", major_segs=18, minor_segs=5))
    objs.append(C.torus("pot_rim", 0.185, 0.024, (0, 0, 0.61), "terracotta_dark", major_segs=18, minor_segs=5))
    objs.append(C.cyl("pot_water", 0.155, 0.155, 0.02, (0, 0, 0.585), "water", sides=16, bevel=0.0))
    objs.append(C.uvsphere("pot_water_glint", 0.06, (-0.05, -0.05, 0.607), "water_light", segs=8, rings=5, scale=(1.3, 0.8, 0.15)))
    return [C.join_objs(objs, "water_pot")]


# ===========================================================================
# 8. writing_seat: low wooden seat with an open ledger
# ===========================================================================

def build_writing_seat():
    objs = []
    # low wooden seat 1.4 x 0.7, top at z=0.45, with turned legs and a slatted top
    objs.append(C.box("seat_frame", (1.40, 0.70, 0.07), (0, 0, 0.405), "wood", bevel=0.02, bevel_segments=2))
    for k in range(4):
        py = -0.25 + k * 0.167
        objs.append(C.box("seat_slat", (1.32, 0.14, 0.035), (0, py, 0.455), "wood_light", bevel=0.012))
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * 0.58, sy * 0.25
            objs.append(C.cyl("seat_leg", 0.065, 0.050, 0.37, (px, py, 0.0), "wood", sides=10, bevel=0.015))
            objs.append(C.torus("seat_leg_ring", 0.060, 0.018, (px, py, 0.10), "wood_light", major_segs=10, minor_segs=4))
    objs.append(C.box("seat_apron", (1.20, 0.05, 0.10), (0, -0.30, 0.32), "wood", bevel=0.015))
    # open ledger: cover, two curved page blocks, spine, text lines, ribbon bookmark
    objs.append(C.box("ledger_cover", (0.80, 0.50, 0.025), (0, 0.0, 0.465), "indigo", bevel=0.012))
    for sx in (-1, 1):
        # page block (slightly angled)
        objs.append(C.box("ledger_pages", (0.36, 0.46, 0.045), (sx * 0.19, 0.0, 0.50), "white", rot=(0, sx * 0.10, 0), bevel=0.012))
        for k in range(4):
            objs.append(C.box("ledger_line", (0.25, 0.020, 0.010), (sx * 0.19, -0.15 + k * 0.095, 0.528 - abs(k - 1.5) * 0.002),
                              "indigo_dark", rot=(0, sx * 0.10, 0), bevel=0.0))
    objs.append(C.box("ledger_spine", (0.05, 0.50, 0.06), (0, 0.0, 0.49), "wood", bevel=0.012))
    objs.append(C.box("ledger_ribbon", (0.035, 0.34, 0.012), (0.06, -0.34, 0.50), "red", bevel=0.006))
    # ink pot + reed pen + small brass weight
    objs.append(C.cyl("ink_pot", 0.070, 0.055, 0.095, (0.56, -0.20, 0.47), "indigo_dark", sides=10, bevel=0.015))
    objs.append(C.torus("ink_pot_rim", 0.058, 0.012, (0.56, -0.20, 0.565), "gold", major_segs=10, minor_segs=4))
    objs.append(C.capsule("reed_pen", (0.54, -0.18, 0.58), (0.38, -0.32, 0.72), 0.018, 0.012, "turmeric", sides=6,
                          cap_rings=2, body_rings=1))
    objs.append(C.cyl("paper_weight", 0.055, 0.050, 0.035, (-0.48, 0.18, 0.535), "gold", sides=10, bevel=0.012))
    objs.append(C.uvsphere("paper_weight_knob", 0.025, (-0.48, 0.18, 0.575), "gold", segs=8, rings=5))
    return [C.join_objs(objs, "writing_seat")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("canal_gate", build_canal_gate, "earth"),
    ("trench", build_trench, "earth"),
    ("trench_props", build_trench_props, "earth"),
    ("clay_gate", build_clay_gate, "earth"),
    ("clay_gate_broken", build_clay_gate_broken, "earth"),
    ("clay_bank", build_clay_bank, "earth"),
    ("water_pot", build_water_pot, "earth"),
    ("writing_seat", build_writing_seat, "earth"),
]

LIMITS = {"canal_gate": 25000, "trench": 15000, "trench_props": 15000, "clay_gate": 2500,
          "clay_gate_broken": 2500, "clay_bank": 2500, "water_pot": 2500, "writing_seat": 2500}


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
        print("MODEL %-16s tris=%5d limit=%s  size=%.2f x %.2f x %.2f  -> %s" % (
            name, tris, LIMITS.get(name), hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], path))
        if render:
            C.render_previews(name, roots, ground=ground)
    return stats


def build_library_blend():
    C.reset_scene()
    cols = 4
    dx, dy = 10.0, 9.0
    for idx, (name, builder, ground) in enumerate(MODELS):
        roots = builder()
        col = idx % cols
        row = idx // cols
        for r in roots:
            r.location = (col * dx, -row * dy, 0.0)
    C._plane_obj("LibraryGround", 100, 100, (15, -13, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 44.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 55.0
    cam.location = (15.0 + 0.579 * D, -13.0 - 0.579 * D, 0.574 * D)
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
    C.save_blend(os.path.join(C.BLENDER_DIR, "canal.blend"))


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
    stats_path = os.path.join(C.BLENDER_DIR, "stats_canal.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE canal:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
