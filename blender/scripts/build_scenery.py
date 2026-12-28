"""Build the high-detail small scenery models:
grass_clump, flower_bush, rock_a, rock_b, reeds, well_pulley, string_cot, hen, goat,
resting_bullock, clothes_line, firewood, basket_grain, diya_lamp, signpost, small_boat.

Run:  blender --background --factory-startup --python blender/scripts/build_scenery.py
      (optional) -- --only hen,goat

All small props (limit 2,500 tris each), origin at base centre, front faces -Y.
Smooth shading, bevels, vertex colours.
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

def deformed_sphere(objs, name, loc, radii, mat, seed=0.0, amp=0.14, segs=10, rings=7, rot=(0, 0, 0)):
    """Irregular rock/clod: uv sphere scaled by radii and displaced by smooth noise."""
    v, f = C.uv_sphere_geo(1.0, segs, rings)
    out = []
    for (x, y, z) in v:
        n = 1.0 + amp * (math.sin(x * 3.1 + seed) + math.sin(y * 4.3 + seed * 2.1) + math.sin(z * 3.7 + seed * 3.3)) / 3.0
        out.append((x * radii[0] * n, y * radii[1] * n, z * radii[2] * n))
    objs.append(C.make_obj(name, out, f, mat, loc=loc, rot=rot, smooth=True))


def add_eye(objs, loc, r=0.016, mat="hair"):
    objs.append(C.uvsphere("eye", r, loc, mat, segs=8, rings=5))
    objs.append(C.uvsphere("eye_glint", r * 0.35, (loc[0] - r * 0.3, loc[1] - r * 0.85, loc[2] + r * 0.35), "white",
                           segs=6, rings=4))


def add_marigold(objs, loc, r=0.085, mat="marigold"):
    """Marigold flower head: two rings of flat petals around a small gold core."""
    x, y, z = loc
    for ring, (n, rr, pl, pw, pz, m) in enumerate(((8, r * 0.55, r * 0.78, r * 0.56, 0.0, mat),
                                                   (6, r * 0.30, r * 0.56, r * 0.46, r * 0.16, "turmeric"))):
        for k in range(n):
            a = k * TAU / n + ring * 0.45
            ca, sa = math.cos(a), math.sin(a)
            cx, cy = x + ca * rr, y + sa * rr
            p0 = (cx - ca * pl * 0.5, cy - sa * pl * 0.5, z + pz)
            p1 = (cx - sa * pw * 0.5, cy + ca * pw * 0.5, z + pz + 0.01)
            p2 = (cx + ca * pl * 0.5, cy + sa * pl * 0.5, z + pz + 0.02)
            p3 = (cx + sa * pw * 0.5, cy - ca * pw * 0.5, z + pz + 0.01)
            objs.append(C.make_obj("marigold_petal", [p0, p1, p2, p3], [(0, 1, 2, 3)], m, recalc=False, flat=True))
    objs.append(C.uvsphere("marigold_core", r * 0.32, (x, y, z + r * 0.22), "gold", segs=6, rings=4, scale=(1.0, 1.0, 0.7)))


# ===========================================================================
# 1. grass_clump
# ===========================================================================

def build_grass_clump():
    objs = []
    clumps = [(0.0, 0.0, 1.0), (0.20, 0.10, 0.85), (-0.16, 0.12, 0.9), (0.04, -0.18, 0.8)]
    k = 0
    for (cx, cy, hs) in clumps:
        for j in range(8):
            a = j * TAU / 8.0 + k * 0.7
            ca, sa = math.cos(a), math.sin(a)
            L = (0.30 + 0.22 * N.hnoise(k, 1.0)) * hs
            base = Vector((cx + ca * 0.04, cy + sa * 0.04, 0.0))
            tip = base + Vector((ca * L * 0.55, sa * L * 0.55, L))
            mat = ("leaf", "leaf_light", "leaf_dark")[(j + k) % 3]
            N.leaf_card(objs, "grass_blade", base, tip, 0.055 + 0.02 * N.hnoise(k + j, 2.0), mat,
                        normal_hint=(ca, sa, 0.5), fold=0.012)
            k += 1
    # a few taller seed stalks
    for j in range(4):
        a = j * 1.7 + 0.4
        ca, sa = math.cos(a), math.sin(a)
        p0 = Vector((ca * 0.05, sa * 0.05, 0.0))
        p1 = Vector((ca * 0.16, sa * 0.16, 0.34))
        p2 = Vector((ca * 0.22, sa * 0.22, 0.52))
        N.curved_tube(objs, "seed_stalk", [p0, p1, p2], [0.012, 0.010, 0.007], "leaf_dark", sides=5)
        objs.append(C.uvsphere("seed_head", 0.035, tuple(p2), "turmeric" if j % 2 == 0 else "gold", segs=6, rings=4,
                               scale=(0.8, 0.8, 1.8)))
    return [C.join_objs(objs, "grass_clump")]


# ===========================================================================
# 2. flower_bush (marigold)
# ===========================================================================

def build_flower_bush():
    objs = []
    # leafy mound (lighter greens so the foliage reads under the flowers)
    for (cx, cy, cz, r, mat) in ((0.0, 0.0, 0.22, 0.30, "leaf"), (0.22, 0.10, 0.20, 0.24, "leaf_light"),
                                 (-0.22, 0.08, 0.20, 0.24, "leaf"), (0.02, -0.22, 0.18, 0.22, "leaf_light"),
                                 (-0.05, 0.22, 0.24, 0.22, "leaf"), (0.30, -0.12, 0.16, 0.18, "leaf_dark"),
                                 (-0.30, -0.10, 0.16, 0.18, "leaf_dark")):
        objs.append(C.uvsphere("bush", r, (cx, cy, cz), mat, segs=8, rings=5, scale=(1.1, 1.0, 0.8)))
    # leaf cards around the mound
    for k in range(44):
        a = k * 2.399
        rr = 0.22 + 0.20 * N.hnoise(k, 1.0)
        base = Vector((math.cos(a) * rr * 0.6, math.sin(a) * rr * 0.6, 0.16 + 0.16 * N.hnoise(k, 2.0)))
        tip = base + Vector((math.cos(a) * 0.24, math.sin(a) * 0.24, 0.08 + 0.12 * N.hnoise(k, 3.0)))
        N.leaf_card(objs, "bush_leaf", base, tip, 0.13, ("leaf", "leaf_light", "leaf_dark")[k % 3],
                    normal_hint=(0, 0, 1), fold=0.02)
    # marigold flowers on top
    flowers = [(0.0, 0.0, 0.50, 0.095), (0.24, 0.12, 0.43, 0.085), (-0.24, 0.10, 0.43, 0.085),
               (0.04, -0.24, 0.41, 0.085), (-0.06, 0.24, 0.45, 0.08), (0.18, -0.14, 0.39, 0.075),
               (-0.20, -0.16, 0.39, 0.075), (0.30, -0.04, 0.35, 0.07), (-0.30, -0.02, 0.35, 0.07),
               (0.10, 0.26, 0.40, 0.07), (-0.12, 0.04, 0.54, 0.075)]
    for (fx, fy, fz, fr) in flowers:
        add_marigold(objs, (fx, fy, fz), fr, "marigold" if int(fx * 100) % 2 == 0 else "turmeric")
    return [C.join_objs(objs, "flower_bush")]


# ===========================================================================
# 3 & 4. rock_a / rock_b
# ===========================================================================

def build_rock_a():
    objs = []
    deformed_sphere(objs, "boulder", (0.0, 0.0, 0.36), (0.62, 0.50, 0.42), "stone", seed=1.0, amp=0.24, segs=14, rings=9)
    deformed_sphere(objs, "boulder_top", (-0.28, 0.12, 0.52), (0.34, 0.30, 0.26), "stone", seed=7.0, amp=0.22, segs=10, rings=7)
    deformed_sphere(objs, "rock_side", (0.48, 0.18, 0.17), (0.30, 0.26, 0.20), "stone_dark", seed=2.0, amp=0.20, segs=10, rings=6)
    deformed_sphere(objs, "rock_small", (-0.46, -0.22, 0.12), (0.20, 0.18, 0.14), "stone_light", seed=3.0, amp=0.18, segs=8, rings=5)
    # angular chips wedged at the base
    deformed_sphere(objs, "rock_chip_a", (0.12, -0.42, 0.07), (0.16, 0.12, 0.09), "stone_dark", seed=9.0, amp=0.25, segs=8, rings=5)
    deformed_sphere(objs, "rock_chip_b", (-0.18, 0.40, 0.08), (0.14, 0.12, 0.08), "stone", seed=10.0, amp=0.25, segs=8, rings=5)
    # flat moss patches hugging the top
    for (mx, my, mz, mr) in ((-0.20, 0.10, 0.738, 0.15), (0.16, 0.20, 0.690, 0.11)):
        objs.append(C.uvsphere("moss", mr, (mx, my, mz), "leaf_dark", segs=8, rings=5, scale=(1.2, 1.0, 0.12)))
    return [C.join_objs(objs, "rock_a")]


def build_rock_b():
    objs = []
    deformed_sphere(objs, "standing_stone", (0.0, 0.0, 0.44), (0.28, 0.24, 0.50), "stone", seed=4.0, amp=0.22, segs=14, rings=9)
    deformed_sphere(objs, "leaning_stone", (-0.22, 0.10, 0.22), (0.20, 0.18, 0.26), "stone_light", seed=8.0, amp=0.20, segs=10, rings=7,
                    rot=(0, -0.25, 0))
    deformed_sphere(objs, "flat_rock", (0.36, -0.12, 0.13), (0.38, 0.30, 0.16), "stone_dark", seed=5.0, amp=0.20, segs=10, rings=6)
    deformed_sphere(objs, "small_rock", (-0.34, 0.22, 0.10), (0.20, 0.18, 0.12), "stone_light", seed=6.0, amp=0.18, segs=8, rings=5)
    # flat moss patches hugging the top + grass tuft
    objs.append(C.uvsphere("moss", 0.12, (0.02, 0.08, 0.880), "leaf_dark", segs=8, rings=5, scale=(1.2, 1.0, 0.12)))
    objs.append(C.uvsphere("moss2", 0.08, (-0.10, -0.04, 0.855), "leaf", segs=8, rings=5, scale=(1.2, 1.0, 0.12)))
    for j in range(5):
        a = j * 1.3 + 0.4
        base = Vector((0.42 + math.cos(a) * 0.05, 0.10 + math.sin(a) * 0.05, 0.0))
        tip = base + Vector((math.cos(a) * 0.10, math.sin(a) * 0.10, 0.26))
        N.leaf_card(objs, "tuft", base, tip, 0.05, "leaf" if j % 2 == 0 else "leaf_light", normal_hint=(0, 0, 1), fold=0.01)
    return [C.join_objs(objs, "rock_b")]


# ===========================================================================
# 5. reeds
# ===========================================================================

def build_reeds():
    objs = []
    for k in range(12):
        a = k * 2.399 + 0.3
        rr = 0.06 + 0.20 * N.hnoise(k, 1.0)
        bx, by = math.cos(a) * rr, math.sin(a) * rr
        h = 1.15 + 0.55 * N.hnoise(k, 2.0)
        lean = 0.10 + 0.16 * N.hnoise(k, 3.0)
        p0 = Vector((bx, by, 0.0))
        p1 = Vector((bx + math.cos(a) * lean * 0.4, by + math.sin(a) * lean * 0.4, h * 0.55))
        p2 = Vector((bx + math.cos(a) * lean, by + math.sin(a) * lean, h))
        N.curved_tube(objs, "reed_stalk", [p0, p1, p2], [0.022, 0.016, 0.010], "leaf_dark" if k % 2 else "leaf", sides=5)
        # long blade leaves
        for j in range(2):
            t = 0.25 + 0.35 * j
            base = p0.lerp(p2, t)
            tip = base + Vector((math.cos(a + j * 1.2) * 0.42, math.sin(a + j * 1.2) * 0.42, 0.28 - 0.18 * j))
            N.leaf_card(objs, "reed_leaf", base, tip, 0.07, "leaf" if (k + j) % 2 == 0 else "leaf_light",
                        normal_hint=(0, 0, 1), fold=0.015)
        # cattail heads on some stalks
        if k % 2 == 0:
            head_top = p2 + Vector((math.cos(a) * 0.02, math.sin(a) * 0.02, 0.02))
            head_bot = p2 - Vector((0, 0, 0.20))
            objs.append(C.capsule("cattail", head_bot, head_top, 0.045, 0.045, "sack_dark", sides=8, cap_rings=2, body_rings=1))
            objs.append(C.capsule("cattail_tip", head_top, head_top + Vector((0, 0, 0.12)), 0.012, 0.006, "wood_light", sides=5,
                                  cap_rings=2, body_rings=1))
    return [C.join_objs(objs, "reeds")]


# ===========================================================================
# 6. well_pulley
# ===========================================================================

def build_well_pulley():
    objs = []
    # solid stone well wall + base ring + water inside
    objs.append(C.cyl("well_base", 0.86, 0.84, 0.14, (0, 0, 0.0), "stone_dark", sides=16, bevel=0.025))
    objs.append(C.cyl("well_wall", 0.78, 0.78, 0.72, (0, 0, 0.14), "stone", sides=16, bevel=0.02))
    # decorative protruding stone blocks around the outer face (2 courses)
    for course in range(2):
        zc = 0.28 + course * 0.30
        for k in range(8):
            a = k * TAU / 8.0 + (0.2 if course else 0.0)
            px, py = math.cos(a) * 0.78, math.sin(a) * 0.78
            mat = "stone" if (k + course) % 2 == 0 else "stone_light"
            objs.append(C.box("well_block", (0.32, 0.14, 0.24), (px, py, zc), mat, rot=(0, 0, a + math.pi / 2.0), bevel=0.02))
    objs.append(C.ring("well_rim", 0.50, 0.82, 0.10, (0, 0, 0.86), "stone_dark", segs=16))
    objs.append(C.cyl("well_water", 0.50, 0.50, 0.03, (0, 0, 0.84), "water", sides=16, bevel=0.0))
    objs.append(C.uvsphere("well_glint", 0.10, (-0.12, -0.10, 0.865), "water_light", segs=8, rings=5, scale=(1.3, 0.8, 0.12)))
    # wooden frame: 2 posts + crossbeam + braces
    for sx in (-1, 1):
        objs.append(C.cyl("well_post", 0.075, 0.065, 2.0, (sx * 0.74, 0, 0.0), "wood", sides=8, bevel=0.015))
        objs.append(C.box("well_post_base", (0.26, 0.26, 0.14), (sx * 0.74, 0, 0.07), "stone_dark", bevel=0.02))
        objs.append(C.beam_box("well_brace", (sx * 0.74, 0, 1.55), (sx * 0.40, 0, 1.92), 0.07, 0.07, "wood_light", bevel=0.012))
    objs.append(C.beam_cyl("well_beam", (-0.86, 0, 2.0), (0.86, 0, 2.0), 0.065, 0.065, "wood", sides=8))
    # pulley wheel + axle + crank
    objs.append(C.ring("pulley_rim", 0.15, 0.23, 0.08, (0, 0, 1.82), "wood_light", segs=12, rot=(0, math.pi / 2.0, 0)))
    for k in range(4):
        a = k * TAU / 4.0
        objs.append(C.beam_box("pulley_spoke", (0, 0.05 * math.cos(a), 1.82 + 0.05 * math.sin(a)),
                               (0, 0.17 * math.cos(a), 1.82 + 0.17 * math.sin(a)), 0.04, 0.04, "wood", up=(1, 0, 0), bevel=0.0))
    objs.append(C.beam_cyl("pulley_axle", (-0.86, 0, 1.82), (0.86, 0, 1.82), 0.028, 0.028, "iron", sides=8))
    objs.append(C.beam_box("crank_arm", (0.86, 0, 1.82), (0.86, -0.22, 1.82), 0.05, 0.05, "iron", bevel=0.01))
    objs.append(C.beam_box("crank_grip", (0.86, -0.22, 1.82), (0.86, -0.22, 1.62), 0.05, 0.05, "wood", bevel=0.012))
    objs.append(C.uvsphere("crank_knob", 0.055, (0.86, -0.22, 1.60), "wood_light", segs=8, rings=5))
    # rope over the pulley down to the bucket
    N.curved_tube(objs, "rope_down", [(0.0, -0.23, 1.82), (0.0, -0.23, 1.35), (0.0, -0.23, 0.92)], [0.022, 0.022, 0.022], "sack", sides=6)
    N.curved_tube(objs, "rope_up", [(0.0, 0.23, 1.82), (0.0, 0.23, 1.40), (0.0, 0.10, 1.82)], [0.022, 0.022, 0.022], "sack", sides=6)
    # bucket hanging on the rope
    objs.append(C.cyl("bucket", 0.15, 0.19, 0.30, (0, -0.23, 0.62), "wood_light", sides=12, bevel=0.015))
    objs.append(C.torus("bucket_band", 0.175, 0.016, (0, -0.23, 0.70), "iron", major_segs=12, minor_segs=4))
    objs.append(C.torus("bucket_band2", 0.185, 0.016, (0, -0.23, 0.82), "iron", major_segs=12, minor_segs=4))
    objs.append(C.torus("bucket_handle", 0.19, 0.018, (0, -0.23, 0.92), "sack", major_segs=12, minor_segs=4,
                        rot=(math.pi / 2.0, 0, 0), arc_start=0.0, arc_end=math.pi))
    objs.append(C.cyl("bucket_water", 0.16, 0.16, 0.02, (0, -0.23, 0.88), "water", sides=12, bevel=0.0))
    return [C.join_objs(objs, "well_pulley")]


# ===========================================================================
# 7. string_cot
# ===========================================================================

def build_string_cot():
    objs = []
    C.add_string_cot(objs, (0, 0, 0), rot_z=0.0, length=1.70, width=0.76, height=0.46, pillow=True)
    # folded blanket at the foot
    objs.append(C.box("blanket", (0.42, 0.52, 0.07), (0.48, 0.0, 0.53), "indigo", bevel=0.025, bevel_segments=2))
    objs.append(C.box("blanket_stripe", (0.42, 0.08, 0.075), (0.48, 0.14, 0.532), "turmeric", bevel=0.02))
    return [C.join_objs(objs, "string_cot")]


# ===========================================================================
# 8. hen
# ===========================================================================

def build_hen():
    objs = []
    # body + breast
    objs.append(C.uvsphere("hen_body", 1.0, (0, 0.02, 0.27), "limewash", segs=14, rings=8, scale=(0.20, 0.16, 0.17)))
    objs.append(C.uvsphere("hen_breast", 1.0, (0, -0.10, 0.28), "limewash", segs=12, rings=7, scale=(0.13, 0.11, 0.14)))
    # neck + head
    objs.append(C.capsule("hen_neck", (0, -0.11, 0.33), (0, -0.17, 0.44), 0.060, 0.048, "limewash", sides=10, cap_rings=2, body_rings=1))
    objs.append(C.uvsphere("hen_head", 1.0, (0, -0.19, 0.47), "limewash", segs=12, rings=7, scale=(0.068, 0.072, 0.068)))
    # comb + wattle + beak
    for k in (-1, 0, 1):
        objs.append(C.uvsphere("hen_comb", 0.032, (k * 0.028, -0.19, 0.535 - abs(k) * 0.008), "red", segs=8, rings=5,
                               scale=(0.75, 1.0, 1.15)))
    objs.append(C.capsule("hen_beak", (0, -0.245, 0.468), (0, -0.31, 0.455), 0.024, 0.004, "turmeric", sides=8, cap_rings=2, body_rings=1))
    for k in (-1, 1):
        objs.append(C.uvsphere("hen_wattle", 0.020, (k * 0.012, -0.255, 0.425), "red", segs=8, rings=5, scale=(0.8, 0.9, 1.4)))
    # eyes
    for sx in (-1, 1):
        add_eye(objs, (sx * 0.045, -0.238, 0.488), 0.013)
    # wings
    for sx in (-1, 1):
        objs.append(C.uvsphere("hen_wing", 1.0, (sx * 0.175, 0.02, 0.28), "white", segs=10, rings=6,
                               scale=(0.045, 0.13, 0.095), rot=(0.15, 0, sx * 0.15)))
    # tail feathers
    for k, (ang, mat) in enumerate(((-0.5, "indigo_dark"), (-0.2, "leaf_dark"), (0.15, "indigo_dark"), (0.45, "hair"), (0.0, "leaf_dark"))):
        base = Vector((0, 0.14, 0.33))
        tip = base + Vector((math.sin(ang) * 0.20, 0.20, 0.20 + 0.06 * math.cos(ang)))
        N.leaf_card(objs, "tail_feather", base, tip, 0.075, mat, normal_hint=(0, 0.3, 1), fold=0.02)
    # legs + toes
    for sx in (-1, 1):
        objs.append(C.capsule("hen_leg", (sx * 0.07, 0.0, 0.14), (sx * 0.07, -0.01, 0.015), 0.014, 0.012, "turmeric", sides=6,
                              cap_rings=2, body_rings=1))
        for k in (-1, 0, 1):
            objs.append(C.capsule("hen_toe", (sx * 0.07, -0.01, 0.015), (sx * 0.07 + k * 0.045, -0.075, 0.012), 0.011, 0.006,
                                  "turmeric", sides=5, cap_rings=2, body_rings=1))
        objs.append(C.capsule("hen_toe_back", (sx * 0.07, -0.01, 0.015), (sx * 0.07, 0.04, 0.012), 0.010, 0.006, "turmeric",
                              sides=5, cap_rings=2, body_rings=1))
    return [C.join_objs(objs, "hen")]


# ===========================================================================
# 9. goat
# ===========================================================================

def build_goat():
    objs = []
    # body + chest
    objs.append(C.uvsphere("goat_body", 1.0, (0, 0.04, 0.50), "limewash", segs=14, rings=8, scale=(0.33, 0.19, 0.21)))
    objs.append(C.uvsphere("goat_chest", 1.0, (0, -0.18, 0.52), "limewash", segs=12, rings=7, scale=(0.18, 0.16, 0.20)))
    # neck + head + snout
    objs.append(C.capsule("goat_neck", (0, -0.25, 0.58), (0, -0.34, 0.74), 0.085, 0.065, "limewash", sides=10, cap_rings=2, body_rings=1))
    objs.append(C.uvsphere("goat_head", 1.0, (0, -0.38, 0.78), "limewash", segs=12, rings=7, scale=(0.085, 0.11, 0.09)))
    objs.append(C.uvsphere("goat_snout", 1.0, (0, -0.47, 0.74), "limewash", segs=10, rings=6, scale=(0.058, 0.075, 0.058)))
    objs.append(C.uvsphere("goat_nose", 0.032, (0, -0.538, 0.74), "hair_brown", segs=8, rings=5, scale=(1.0, 0.6, 0.8)))
    # ears
    for sx in (-1, 1):
        objs.append(C.uvsphere("goat_ear", 1.0, (sx * 0.105, -0.36, 0.80), "limewash", segs=10, rings=6,
                               scale=(0.075, 0.030, 0.038), rot=(0, 0, sx * 0.45)))
    # horns (curved back)
    for sx in (-1, 1):
        N.curved_tube(objs, "goat_horn", [(sx * 0.045, -0.36, 0.85), (sx * 0.065, -0.33, 0.95), (sx * 0.075, -0.26, 1.03)],
                      [0.024, 0.018, 0.007], "grey", sides=6)
    # beard
    N.curved_tube(objs, "goat_beard", [(0, -0.44, 0.70), (0, -0.43, 0.62), (0, -0.41, 0.56)], [0.026, 0.020, 0.006], "grey", sides=6)
    # eyes
    for sx in (-1, 1):
        add_eye(objs, (sx * 0.062, -0.45, 0.80), 0.014)
    # legs + hooves
    for sx in (-1, 1):
        for sy, yy in ((-1, -0.13), (1, 0.18)):
            objs.append(C.capsule("goat_leg", (sx * 0.16, yy, 0.38), (sx * 0.16, yy, 0.07), 0.048, 0.032, "limewash",
                                  sides=8, cap_rings=2, body_rings=1))
            objs.append(C.cyl("goat_hoof", 0.036, 0.042, 0.07, (sx * 0.16, yy, 0.0), "hair_brown", sides=8, bevel=0.01))
    # tail
    N.curved_tube(objs, "goat_tail", [(0, 0.34, 0.54), (0, 0.40, 0.60), (0, 0.42, 0.68)], [0.028, 0.020, 0.008], "limewash", sides=6)
    # collar + bell
    objs.append(C.torus("goat_collar", 0.085, 0.020, (0, -0.29, 0.66), "red", major_segs=12, minor_segs=4,
                        rot=(0.9, 0, 0)))
    objs.append(C.uvsphere("goat_bell", 0.038, (0, -0.34, 0.60), "gold", segs=8, rings=5, scale=(1.0, 1.0, 1.15)))
    return [C.join_objs(objs, "goat")]


# ===========================================================================
# 10. resting_bullock
# ===========================================================================

def build_resting_bullock():
    objs = []
    # elongated body lying on the ground + hump blended into the back
    objs.append(C.uvsphere("bull_body", 1.0, (0, 0.02, 0.38), "limewash", segs=16, rings=10, scale=(0.62, 0.36, 0.30)))
    objs.append(C.uvsphere("bull_hump", 1.0, (0, -0.12, 0.62), "limewash", segs=12, rings=7, scale=(0.20, 0.22, 0.15)))
    # folded legs beside the body + hooves
    for sx in (-1, 1):
        objs.append(C.uvsphere("bull_leg_f", 1.0, (sx * 0.40, -0.24, 0.14), "limewash", segs=10, rings=6, scale=(0.10, 0.24, 0.11)))
        objs.append(C.uvsphere("bull_leg_h", 1.0, (sx * 0.42, 0.28, 0.14), "limewash", segs=10, rings=6, scale=(0.11, 0.26, 0.12)))
        objs.append(C.box("bull_hoof_f", (0.09, 0.08, 0.08), (sx * 0.40, -0.46, 0.06), "hair_brown", bevel=0.015))
        objs.append(C.box("bull_hoof_h", (0.09, 0.08, 0.08), (sx * 0.42, 0.52, 0.06), "hair_brown", bevel=0.015))
    # neck + bigger head + snout + nose
    objs.append(C.capsule("bull_neck", (0, -0.40, 0.46), (0, -0.58, 0.60), 0.19, 0.15, "limewash", sides=12, cap_rings=2, body_rings=1))
    objs.append(C.uvsphere("bull_head", 1.0, (0, -0.68, 0.62), "limewash", segs=14, rings=8, scale=(0.16, 0.20, 0.17)))
    objs.append(C.uvsphere("bull_snout", 1.0, (0, -0.86, 0.54), "limewash", segs=12, rings=7, scale=(0.12, 0.12, 0.11)))
    objs.append(C.uvsphere("bull_nose", 0.06, (0, -0.965, 0.54), "hair_brown", segs=8, rings=5, scale=(1.0, 0.45, 0.75)))
    # horns (curved out then up)
    for sx in (-1, 1):
        N.curved_tube(objs, "bull_horn", [(sx * 0.10, -0.64, 0.76), (sx * 0.26, -0.64, 0.86), (sx * 0.30, -0.62, 1.00),
                                          (sx * 0.22, -0.64, 1.08)], [0.036, 0.030, 0.020, 0.008], "grey", sides=8)
        objs.append(C.uvsphere("bull_ear", 1.0, (sx * 0.17, -0.62, 0.68), "limewash", segs=10, rings=6,
                               scale=(0.08, 0.04, 0.05), rot=(0, 0, sx * 0.3)))
    # eyes + small forehead mark
    for sx in (-1, 1):
        add_eye(objs, (sx * 0.11, -0.80, 0.68), 0.022)
    objs.append(C.uvsphere("bull_tilak", 0.035, (0, -0.855, 0.72), "turmeric", segs=8, rings=5, scale=(0.8, 0.35, 1.2)))
    # tail curled around the hind leg
    N.curved_tube(objs, "bull_tail", [(0, 0.56, 0.40), (0.22, 0.60, 0.26), (0.44, 0.50, 0.14), (0.52, 0.34, 0.09)],
                  [0.032, 0.026, 0.020, 0.016], "limewash", sides=6)
    objs.append(C.uvsphere("bull_tail_tuft", 0.050, (0.53, 0.32, 0.09), "sack_dark", segs=8, rings=5, scale=(1.0, 1.0, 1.3)))
    # rope collar + bell
    objs.append(C.torus("bull_collar", 0.17, 0.022, (0, -0.50, 0.54), "red", major_segs=14, minor_segs=5, rot=(1.0, 0, 0)))
    objs.append(C.uvsphere("bull_bell", 0.060, (0, -0.58, 0.42), "gold", segs=10, rings=6, scale=(1.0, 1.0, 1.15)))
    return [C.join_objs(objs, "resting_bullock")]


# ===========================================================================
# 11. clothes_line
# ===========================================================================

def _cloth_panel(objs, xc, top_z, width, height, mat, border=None, folds=3, fold_amp=0.035, seed=0.0):
    """Hanging cloth panel with soft vertical folds and a wavy hem."""
    cols = 5
    rows = 4
    verts = []
    for j in range(rows):
        t = j / (rows - 1.0)
        z = top_z - height * t
        for i in range(cols):
            u = i / (cols - 1.0) * 2.0 - 1.0
            x = xc + u * width / 2.0
            y = fold_amp * math.sin(u * math.pi * folds + seed) * (0.35 + 0.65 * t)
            zz = z + (0.03 * math.sin(u * 4.0 + seed) if j == rows - 1 else 0.0)
            verts.append((x, y, zz))
    faces = []
    for j in range(rows - 1):
        for i in range(cols - 1):
            a = j * cols + i
            b = a + 1
            c = a + cols + 1
            d = a + cols
            faces.append((a, b, c, d))
    objs.append(C.make_obj("cloth", verts, faces, mat, recalc=False, flat=True))
    if border:
        # border strip along the bottom edge
        bv = []
        for i in range(cols):
            u = i / (cols - 1.0) * 2.0 - 1.0
            x = xc + u * width / 2.0
            y = fold_amp * math.sin(u * math.pi * folds + seed)
            zz = top_z - height + 0.03 * math.sin(u * 4.0 + seed)
            bv.append((x, y - 0.012, zz))
            bv.append((x, y - 0.012, zz + 0.07))
        bf = []
        for i in range(cols - 1):
            a = i * 2
            b = (i + 1) * 2
            bf.append((a, b, b + 1, a + 1))
        objs.append(C.make_obj("cloth_border", bv, bf, border, recalc=False, flat=True))


def build_clothes_line():
    objs = []
    # two forked poles with stone bases
    for sx in (-1, 1):
        px = sx * 1.25
        objs.append(C.box("line_base", (0.34, 0.34, 0.16), (px, 0, 0.08), "stone_dark", bevel=0.025))
        objs.append(C.cyl("line_pole", 0.065, 0.050, 1.95, (px, 0, 0.0), "wood", sides=8, bevel=0.015))
        for k in (-1, 1):
            objs.append(C.capsule("pole_fork", (px, 0, 1.85), (px + k * 0.10, 0, 2.06), 0.035, 0.022, "wood", sides=6,
                                  cap_rings=2, body_rings=1))
    # sagging rope
    pts = []
    for i in range(13):
        t = i / 12.0
        pts.append((-1.25 + 2.5 * t, 0.0, 1.86 - 0.16 * math.sin(t * math.pi)))
    for i in range(12):
        objs.append(C.capsule("line_rope", pts[i], pts[i + 1], 0.014, 0.014, "sack_dark", sides=5, cap_rings=2, body_rings=1))
    # hanging clothes
    _cloth_panel(objs, -0.86, 1.80, 0.46, 0.92, "white", border="indigo", folds=3, seed=0.4)
    _cloth_panel(objs, -0.30, 1.78, 0.50, 0.72, "indigo", border="turmeric", folds=2, seed=1.3)
    _cloth_panel(objs, 0.22, 1.80, 0.36, 0.58, "turmeric", border="terracotta", folds=2, seed=2.1)
    _cloth_panel(objs, 0.68, 1.78, 0.32, 0.82, "terracotta", border="gold", folds=2, seed=3.0)
    _cloth_panel(objs, 1.02, 1.80, 0.26, 0.50, "leaf", border="limewash", folds=1, seed=4.2)
    # pegs
    for px in (-0.86, -0.30, 0.22, 0.68, 1.02):
        for k in (-1, 1):
            objs.append(C.box("peg", (0.03, 0.05, 0.10), (px + k * 0.10, -0.02, 1.84), "wood_light", bevel=0.008))
    return [C.join_objs(objs, "clothes_line")]


# ===========================================================================
# 12. firewood
# ===========================================================================

def build_firewood():
    objs = []
    C.add_firewood(objs, (0, 0, 0), rot_z=0.0, rows=(4, 3, 2, 1), log_len=0.64, log_r=0.075)
    # two upright stakes + rope loop tied around the stack
    for sx in (-1, 1):
        objs.append(C.cyl("wood_stake", 0.035, 0.030, 0.62, (sx * 0.36, 0.0, 0.0), "wood", sides=6, bevel=0.01))
    objs.append(C.torus("wood_rope", 0.34, 0.022, (0.0, 0.0, 0.27), "sack", major_segs=12, minor_segs=4,
                        rot=(0, math.pi / 2.0, 0), scale=(0.84, 1.0, 1.0)))
    # two loose logs on the ground beside the stack
    for (px, py, ang) in ((0.55, -0.22, 0.5), (0.58, 0.10, -0.3)):
        p0 = (px - math.cos(ang) * 0.30, py - math.sin(ang) * 0.30, 0.075)
        p1 = (px + math.cos(ang) * 0.30, py + math.sin(ang) * 0.30, 0.075)
        objs.append(C.beam_cyl("loose_log", p0, p1, 0.072, 0.068, "wood_light", sides=6, cap=True, bevel=0.0))
    return [C.join_objs(objs, "firewood")]


# ===========================================================================
# 13. basket_grain
# ===========================================================================

def build_basket_grain():
    objs = []
    # woven basket (lathe profile)
    specs = [(0.0, 0.20), (0.05, 0.26), (0.14, 0.31), (0.24, 0.325), (0.32, 0.30), (0.34, 0.33)]
    rings = [C.ellipse_ring(0, 0, z, r, r, n=16) for (z, r) in specs]
    objs.append(C.loft("basket", rings, "sack_dark", cap_start=True, cap_end=False))
    for zz, rr in ((0.10, 0.295), (0.20, 0.325), (0.29, 0.315)):
        objs.append(C.torus("basket_band", rr, 0.016, (0, 0, zz), "wood_light", major_segs=16, minor_segs=5))
    objs.append(C.torus("basket_rim", 0.325, 0.028, (0, 0, 0.34), "wood_light", major_segs=16, minor_segs=5))
    # grain mound + kernels
    objs.append(C.uvsphere("grain_mound", 0.29, (0, 0, 0.33), "turmeric", segs=14, rings=8, scale=(1.0, 1.0, 0.42)))
    objs.append(C.uvsphere("grain_top", 0.15, (0.02, -0.02, 0.43), "gold", segs=10, rings=6, scale=(1.0, 1.0, 0.45)))
    for k in range(8):
        a = k * 2.399
        rr = 0.10 + 0.12 * N.hnoise(k, 1.0)
        objs.append(C.uvsphere("grain_kernel", 0.022, (math.cos(a) * rr, math.sin(a) * rr, 0.455 - rr * 0.15),
                               "gold" if k % 2 == 0 else "turmeric", segs=6, rings=4, scale=(1.4, 0.8, 0.6)))
    # wooden scoop stuck in the grain
    objs.append(C.cyl("scoop_cup", 0.055, 0.065, 0.10, (0.10, -0.08, 0.40), "wood_light", sides=10, bevel=0.012))
    objs.append(C.capsule("scoop_handle", (0.10, -0.08, 0.48), (0.22, -0.20, 0.62), 0.022, 0.018, "wood", sides=6,
                          cap_rings=2, body_rings=1))
    # a few spilled kernels at the base
    for k in range(5):
        a = k * 1.3 + 0.5
        objs.append(C.uvsphere("spill_kernel", 0.022, (0.42 + math.cos(a) * 0.05, -0.10 + math.sin(a) * 0.05, 0.018),
                               "turmeric" if k % 2 == 0 else "gold", segs=6, rings=4, scale=(1.4, 0.8, 0.6)))
    return [C.join_objs(objs, "basket_grain")]


# ===========================================================================
# 14. diya_lamp
# ===========================================================================

def build_diya_lamp():
    objs = []
    # standing brass lamp
    objs.append(C.cyl("lamp_base1", 0.17, 0.15, 0.05, (0, 0, 0.0), "gold", sides=14, bevel=0.015))
    objs.append(C.cyl("lamp_base2", 0.12, 0.09, 0.06, (0, 0, 0.05), "gold", sides=14, bevel=0.015))
    objs.append(C.capsule("lamp_stem", (0, 0, 0.10), (0, 0, 0.56), 0.038, 0.030, "gold", sides=10, cap_rings=2, body_rings=2))
    for zz in (0.22, 0.40):
        objs.append(C.uvsphere("lamp_knop", 0.065, (0, 0, zz), "gold", segs=10, rings=6, scale=(1.0, 1.0, 0.65)))
    # oil bowl + spout + flame
    specs = [(0.0, 0.045), (0.03, 0.10), (0.07, 0.145), (0.10, 0.14)]
    rings = [C.ellipse_ring(0, 0, 0.56 + z, r, r, n=14) for (z, r) in specs]
    objs.append(C.loft("lamp_bowl", rings, "gold", cap_start=True, cap_end=False))
    objs.append(C.capsule("lamp_spout", (0.10, -0.08, 0.64), (0.20, -0.16, 0.68), 0.035, 0.018, "gold", sides=8, cap_rings=2, body_rings=1))
    objs.append(C.uvsphere("lamp_flame", 0.055, (0.21, -0.17, 0.76), "turmeric", segs=10, rings=6, scale=(0.75, 0.75, 1.4)))
    objs.append(C.uvsphere("lamp_flame_core", 0.028, (0.21, -0.17, 0.75), "gold", segs=8, rings=5, scale=(0.8, 0.8, 1.3)))
    # decorative arch behind the bowl
    objs.append(C.torus("lamp_arch", 0.16, 0.018, (0, 0.04, 0.66), "gold", major_segs=14, minor_segs=5,
                        rot=(math.pi / 2.0, 0, 0), arc_start=0.0, arc_end=math.pi))
    # two small terracotta diyas on a tray beside the lamp
    objs.append(C.box("diya_tray", (0.42, 0.26, 0.025), (0.34, -0.12, 0.0125), "gold", bevel=0.012))
    for k, (dx, dy) in enumerate(((0.24, -0.16), (0.42, -0.08))):
        objs.append(C.cyl("diya_bowl", 0.045, 0.075, 0.045, (dx, dy, 0.025), "terracotta", sides=10, bevel=0.012))
        objs.append(C.uvsphere("diya_flame", 0.030, (dx, dy, 0.10), "turmeric", segs=8, rings=5, scale=(0.8, 0.8, 1.4)))
    return [C.join_objs(objs, "diya_lamp")]


# ===========================================================================
# 15. signpost
# ===========================================================================

def _arrow_board(objs, x, y, z, length, height, direction, mat="wood_light", symbol=None):
    """Arrow-shaped sign board pointing +X (direction=1) or -X (direction=-1)."""
    # shaft + pointed tip as a prism in the XZ plane, thickness along Y
    L = length
    h = height
    tip = 0.16
    pts = [(-L / 2.0, -h / 2.0), (L / 2.0 - tip, -h / 2.0), (L / 2.0, 0.0), (L / 2.0 - tip, h / 2.0), (-L / 2.0, h / 2.0)]
    if direction < 0:
        pts = [(-px, pz) for px, pz in pts]
    v = [(x + px, y - 0.025, z + pz) for px, pz in pts] + [(x + px, y + 0.025, z + pz) for px, pz in pts]
    n = len(pts)
    f = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
    for i in range(n):
        j = (i + 1) % n
        f.append((i, j, n + j, n + i))
    objs.append(C.make_obj("sign_board", v, f, mat, bevel=0.012, smooth=True))
    # painted symbol (flat shapes on the front face)
    if symbol == "grain":
        for k in (-1, 0, 1):
            objs.append(C.box("sign_grain", (0.035, 0.012, 0.12), (x - 0.12 + k * 0.07, y - 0.036, z), "turmeric", rot=(0, 0.35 * k, 0), bevel=0.006))
    elif symbol == "water":
        for k in (-1, 0, 1):
            objs.append(C.box("sign_wave", (0.16, 0.012, 0.035), (x - 0.14 + k * 0.12, y - 0.036, z + 0.03 * (k % 2)), "indigo", bevel=0.006))
    elif symbol == "fort":
        objs.append(C.box("sign_fort", (0.16, 0.012, 0.10), (x - 0.10, y - 0.036, z - 0.02), "terracotta", bevel=0.006))
        for k in (-1, 0, 1):
            objs.append(C.box("sign_fort_merlon", (0.04, 0.012, 0.04), (x - 0.10 + k * 0.055, y - 0.036, z + 0.05), "terracotta", bevel=0.005))


def build_signpost():
    objs = []
    objs.append(C.box("post_base", (0.42, 0.42, 0.18), (0, 0, 0.09), "stone_dark", bevel=0.03, bevel_segments=2))
    objs.append(C.cyl("post", 0.075, 0.060, 1.95, (0, 0, 0.0), "wood", sides=10, bevel=0.015))
    objs.append(C.uvsphere("post_cap", 0.085, (0, 0, 1.97), "wood_light", segs=10, rings=6, scale=(1.0, 1.0, 0.7)))
    _arrow_board(objs, 0.20, -0.07, 1.62, 0.72, 0.22, 1, "wood_light", "grain")
    _arrow_board(objs, -0.20, -0.07, 1.30, 0.72, 0.22, -1, "wood_mid", "water")
    _arrow_board(objs, 0.18, -0.07, 0.98, 0.68, 0.22, 1, "wood_light", "fort")
    # iron nails
    for (nx, nz) in ((0.0, 1.62), (0.0, 1.30), (0.0, 0.98)):
        objs.append(C.uvsphere("post_nail", 0.028, (nx, -0.10, nz), "iron", segs=6, rings=4))
    return [C.join_objs(objs, "signpost")]


# ===========================================================================
# 16. small_boat (round coracle)
# ===========================================================================

def build_small_boat():
    objs = []
    # woven round hull (lathe)
    specs = [(0.0, 0.26), (0.05, 0.42), (0.14, 0.54), (0.26, 0.62), (0.36, 0.64)]
    rings = [C.ellipse_ring(0, 0, z, r, r, n=18) for (z, r) in specs]
    objs.append(C.loft("coracle_hull", rings, "sack", cap_start=True, cap_end=False))
    # outer woven bands + dark tarred rim
    for zz, rr in ((0.10, 0.50), (0.20, 0.585), (0.30, 0.625)):
        objs.append(C.torus("hull_band", rr, 0.022, (0, 0, zz), "sack_dark", major_segs=18, minor_segs=5))
    objs.append(C.torus("hull_rim", 0.64, 0.050, (0, 0, 0.36), "wood", major_segs=18, minor_segs=6))
    # dark waterproof inner lining + seat plank + rope coil + paddle
    objs.append(C.cyl("hull_inside", 0.56, 0.56, 0.03, (0, 0, 0.20), "indigo_dark", sides=18, bevel=0.0))
    objs.append(C.box("seat_plank", (0.92, 0.22, 0.045), (0, 0.05, 0.34), "wood_light", bevel=0.015))
    objs.append(C.torus("rope_coil", 0.16, 0.045, (-0.22, -0.18, 0.26), "sack", major_segs=14, minor_segs=6))
    objs.append(C.torus("rope_coil2", 0.12, 0.040, (-0.22, -0.18, 0.31), "sack_dark", major_segs=14, minor_segs=6))
    # paddle resting across the boat
    p0 = Vector((-0.62, -0.30, 0.44))
    p1 = Vector((0.48, 0.34, 0.46))
    objs.append(C.capsule("paddle_shaft", p0, p1, 0.028, 0.024, "wood", sides=8, cap_rings=2, body_rings=2))
    # paddle blade at the p1 end
    axis = (p1 - p0).normalized()
    side = Vector((-axis.y, axis.x, 0.0)).normalized()
    b0 = p1 - axis * 0.02
    b1 = p1 + axis * 0.34
    blade = [tuple(b0 + side * 0.05), tuple(b0 - side * 0.05), tuple(b1 - side * 0.11), tuple(b1 + axis * 0.06), tuple(b1 + side * 0.11)]
    objs.append(C.make_obj("paddle_blade", blade, [(0, 1, 2, 3, 4)], "wood_light", recalc=False, flat=True))
    objs.append(C.box("paddle_blade_thick", (0.26, 0.16, 0.025), tuple(p1 + axis * 0.18), "wood_light",
                      rot=(0, 0, math.atan2(axis.y, axis.x)), bevel=0.012))
    return [C.join_objs(objs, "small_boat")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("grass_clump", build_grass_clump, "earth"),
    ("flower_bush", build_flower_bush, "earth"),
    ("rock_a", build_rock_a, "earth"),
    ("rock_b", build_rock_b, "earth"),
    ("reeds", build_reeds, "earth"),
    ("well_pulley", build_well_pulley, "earth"),
    ("string_cot", build_string_cot, "earth"),
    ("hen", build_hen, "earth"),
    ("goat", build_goat, "earth"),
    ("resting_bullock", build_resting_bullock, "earth"),
    ("clothes_line", build_clothes_line, "earth"),
    ("firewood", build_firewood, "earth"),
    ("basket_grain", build_basket_grain, "earth"),
    ("diya_lamp", build_diya_lamp, "earth"),
    ("signpost", build_signpost, "earth"),
    ("small_boat", build_small_boat, "earth"),
]

LIMITS = {name: 2500 for name, _, _ in MODELS}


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
    dx, dy = 4.0, 4.0
    for idx, (name, builder, ground) in enumerate(MODELS):
        roots = builder()
        col = idx % cols
        row = idx // cols
        for r in roots:
            r.location = (col * dx, -row * dy, 0.0)
    C._plane_obj("LibraryGround", 60, 60, (6, -6, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 22.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 45.0
    cam.location = (6.0 + 0.579 * D, -6.0 - 0.579 * D, 1.0 + 0.574 * D)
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
    C.save_blend(os.path.join(C.BLENDER_DIR, "scenery.blend"))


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
    stats_path = os.path.join(C.BLENDER_DIR, "stats_scenery.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE scenery:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
