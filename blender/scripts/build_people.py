"""Build the Level 2 people: hero, farmer, merchant, old_woman.

Run:  blender --background --factory-startup --python blender/scripts/build_people.py
      (optional) -- --only hero,merchant

One shared 1.7 m body, different clothes, colours, hair and props. Every character
is a single mesh object (no bones, no fingers), origin at the base centre, facing -Y.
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
# Shared 1.7 m body
# ===========================================================================

def _flat_xz(name, pts_xz, y, mat):
    """Flat polygon in the XZ plane facing -Y (double-sided material)."""
    v = [(x, y, z) for x, z in pts_xz]
    return C.make_obj(name, v, [tuple(range(len(v)))], mat, recalc=False, flat=True)


def build_body(objs, skin="skin", hair="hair", torso="skin", arm_mat="skin", leg_mat="skin",
               foot_mat="skin", sole_mat="wood", arm_pose=None, torso_scale=1.0,
               arm_radius=0.075, moustache=0, bindi=None, brow_mat=None,
               head_shift=(0.0, 0.0, 0.0), head_scale=(0.95, 0.90, 1.0),
               stoop=0.0, smile=True):
    """Shared low-poly body, 1.70 m tall, origin at base centre, facing -Y.

    arm_pose: optional dict {-1: (shoulder, elbow, wrist), 1: (...)} where -1 is the
    character's right side (viewer's left) and +1 is the character's left side.
    stoop: 0..1 forward lean of the torso, shoulders and head (used for old_woman).
    """
    if brow_mat is None:
        brow_mat = hair
    hx, hy, hz = head_shift
    fx = head_scale[0] / 0.95
    fy = head_scale[1] / 0.90
    lean = 0.16 * stoop
    lean_y = -0.48 * math.sin(lean)
    lean_z = 0.48 * (math.cos(lean) - 1.0)
    # Feet: sandal sole + chunky foot
    for sx in (-1, 1):
        fx0 = sx * 0.115
        objs.append(C.box("sole", (0.19, 0.32, 0.035), (fx0, -0.05, 0.0175), sole_mat))
        objs.append(C.tapered_box("foot", 0.17, 0.28, 0.15, 0.24, 0.085, (fx0, -0.04, 0.035), foot_mat))
    # Legs (slim enough to stay inside the kurta / dhoti / saree)
    for sx in (-1, 1):
        objs.append(C.beam_cyl("leg", (sx * 0.11, 0.0, 0.10), (sx * 0.105, 0.0, 0.86),
                               0.08, 0.105, leg_mat, sides=6, cap=True))
    # Pelvis
    objs.append(C.cyl("pelvis", 0.20, 0.19, 0.18, (0, 0, 0.80), leg_mat, sides=8,
                      scale_xy=(1.0, 0.62), cap_bottom=True, cap_top=False))
    # Torso (leans forward when stoop > 0)
    objs.append(C.cyl("torso", 0.21 * torso_scale, 0.26 * torso_scale, 0.48, (0, 0, 0.88), torso,
                      sides=8, scale_xy=(1.0, 0.62), cap_bottom=False, cap_top=True, rot=(lean, 0, 0)))
    # Arms + hands
    default_pose = {
        -1: ((-0.255, lean_y, 1.29 + lean_z), (-0.31, -0.01 + lean_y, 1.07 + lean_z), (-0.32, -0.04 + lean_y, 0.84)),
        1: ((0.255, lean_y, 1.29 + lean_z), (0.31, -0.01 + lean_y, 1.07 + lean_z), (0.32, -0.04 + lean_y, 0.84)),
    }
    poses = arm_pose or default_pose
    for sx in (-1, 1):
        sh, el, wr = poses[sx]
        objs.append(C.ico("shoulder", arm_radius * 0.95, sh, arm_mat, subdiv=0))
        objs.append(C.beam_cyl("upper_arm", sh, el, arm_radius, arm_radius * 0.86, arm_mat, sides=6, cap=True))
        objs.append(C.beam_cyl("forearm", el, wr, arm_radius * 0.86, arm_radius * 0.72, arm_mat, sides=6, cap=True))
        hand = (wr[0], wr[1] - 0.01, wr[2] - 0.06)
        objs.append(C.ico("hand", 0.078, hand, skin, subdiv=0, scale=(0.85, 0.95, 1.05)))
    # Neck
    objs.append(C.beam_cyl("neck", (0, lean_y * 0.8, 1.34 + lean_z), (hx, hy, 1.45 + hz),
                           0.075, 0.07, skin, sides=6, cap=False))
    # Head (rounder / wider when head_scale says so)
    hc = (hx, hy, 1.54 + hz)
    objs.append(C.uvsphere("head", 0.155, hc, skin, segs=8, rings=5, scale=head_scale))
    # Ears (small)
    for sx in (-1, 1):
        objs.append(C.box("ear", (0.028, 0.05, 0.06), (hx + sx * 0.145 * fx, hy, 1.54 + hz), skin))
    # Hair cap (top and back of the head, leaves the face clear)
    objs.append(C.uvsphere("hair", 1.0, (hx, hy + 0.03, 1.59 + hz), hair, segs=8, rings=4,
                           scale=(0.150 * fx, 0.145 * fy, 0.110)))
    # Face: small simple dark eyes, thin brows, small nose, gentle smile
    for sx in (-1, 1):
        ex = hx + sx * 0.055 * fx
        objs.append(C.box("eye", (0.038, 0.022, 0.034), (ex, hy - 0.135 * fy, 1.575 + hz), "hair"))
        objs.append(C.box("brow", (0.060, 0.024, 0.014), (ex, hy - 0.114 * fy, 1.612 + hz), brow_mat))
    objs.append(C.beam_box("nose", (hx, hy - 0.125 * fy, 1.54 + hz), (hx, hy - 0.178 * fy, 1.533 + hz),
                           0.044, 0.058, "skin_dark", w1=0.026, h1=0.03))
    if smile:
        objs.append(C.box("mouth", (0.060, 0.02, 0.016), (hx, hy - 0.132 * fy, 1.481 + hz), "terracotta_dark"))
        for sx in (-1, 1):
            objs.append(C.box("smile_corner", (0.026, 0.02, 0.014),
                              (hx + sx * 0.038 * fx, hy - 0.128 * fy, 1.487 + hz),
                              "terracotta_dark", rot=(0, -sx * 0.55, 0)))
    else:
        objs.append(C.box("mouth", (0.075, 0.02, 0.016), (hx, hy - 0.132 * fy, 1.478 + hz), "terracotta_dark"))
    # Moustache (farmer = simple, merchant = big curled)
    if moustache == 1:
        for sx in (-1, 1):
            objs.append(C.box("moustache", (0.085, 0.03, 0.032), (hx + sx * 0.043 * fx, hy - 0.138 * fy, 1.505 + hz),
                              "hair", rot=(0, -sx * 0.25, 0)))
    elif moustache >= 2:
        for sx in (-1, 1):
            objs.append(C.box("moustache_in", (0.095, 0.035, 0.045), (hx + sx * 0.048 * fx, hy - 0.140 * fy, 1.50 + hz),
                              "hair", rot=(0, -sx * 0.15, 0)))
            objs.append(C.box("moustache_out", (0.075, 0.035, 0.04), (hx + sx * 0.125 * fx, hy - 0.132 * fy, 1.518 + hz),
                              "hair", rot=(0, -sx * 0.65, 0)))
    # Bindi / tilak
    if bindi == "round":
        pts = [(hx + math.cos(TAU * i / 8.0) * 0.024 * fx, 1.63 + hz + math.sin(TAU * i / 8.0) * 0.024)
               for i in range(8)]
        objs.append(_flat_xz("bindi", pts, hy - 0.118 * fy, "terracotta_dark"))
    elif bindi == "tilak":
        objs.append(C.box("tilak", (0.028, 0.02, 0.06), (hx, hy - 0.112 * fy, 1.63 + hz), "turmeric"))


# ===========================================================================
# 1. hero: young clerk with a shoulder bag
# ===========================================================================

def build_hero():
    objs = []
    arm_pose = {
        -1: ((-0.255, 0.0, 1.29), (-0.31, -0.01, 1.07), (-0.32, -0.04, 0.84)),
        1: ((0.255, 0.0, 1.29), (0.36, -0.06, 1.07), (0.39, -0.12, 0.86)),
    }
    build_body(objs, skin="skin", hair="hair", torso="indigo", arm_mat="indigo", leg_mat="limewash",
               foot_mat="skin", sole_mat="wood", arm_pose=arm_pose, bindi="tilak", smile=True)
    # Kurta tail (indigo) to mid-thigh with turmeric hem
    objs.append(C.cyl("kurta_tail", 0.28, 0.235, 0.44, (0, 0, 0.50), "indigo", sides=8,
                      scale_xy=(1.0, 0.66), cap_bottom=True, cap_top=False))
    objs.append(C.cyl("kurta_hem", 0.288, 0.288, 0.055, (0, 0, 0.50), "turmeric", sides=8,
                      scale_xy=(1.0, 0.66), cap_bottom=False, cap_top=False))
    # Turmeric placket + collar
    objs.append(C.box("placket", (0.055, 0.03, 0.36), (0, -0.155, 1.14), "turmeric"))
    objs.append(C.cyl("collar", 0.115, 0.11, 0.055, (0, 0, 1.355), "turmeric", sides=8,
                      scale_xy=(1.0, 0.9), cap_bottom=False, cap_top=True))
    # Shoulder bag on the left hip (viewer's right), strap across chest and back
    objs.append(C.box("bag", (0.16, 0.36, 0.34), (0.40, 0.10, 0.95), "sack"))
    objs.append(C.box("bag_flap", (0.17, 0.38, 0.13), (0.405, 0.10, 1.07), "turmeric"))
    objs.append(C.ico("bag_button", 0.045, (0.405, -0.095, 1.02), "gold", subdiv=0, scale=(1.0, 0.5, 1.0)))
    objs.append(C.beam_box("strap_front", (-0.20, -0.175, 1.37), (0.38, -0.02, 1.12), 0.035, 0.06, "wood"))
    objs.append(C.beam_box("strap_back", (-0.20, 0.17, 1.37), (0.38, 0.24, 1.12), 0.035, 0.06, "wood"))
    return [C.join_objs(objs, "hero")]


# ===========================================================================
# 2. farmer: thin, headcloth, dhoti
# ===========================================================================

def build_farmer():
    objs = []
    build_body(objs, skin="skin_dark", hair="hair", torso="skin_dark", arm_mat="skin_dark",
               leg_mat="limewash", foot_mat="skin_dark", sole_mat="wood",
               torso_scale=0.92, arm_radius=0.068, moustache=1, smile=True)
    # Dhoti: white wrap from ankles to waist, turmeric hem, front pleat
    objs.append(C.cyl("dhoti", 0.25, 0.21, 0.80, (0, 0, 0.16), "limewash", sides=8,
                      scale_xy=(1.0, 0.68), cap_bottom=True, cap_top=False))
    objs.append(C.cyl("dhoti_hem", 0.257, 0.257, 0.06, (0, 0, 0.16), "turmeric", sides=8,
                      scale_xy=(1.0, 0.68), cap_bottom=False, cap_top=False))
    objs.append(C.tapered_box("dhoti_pleat", 0.14, 0.04, 0.22, 0.04, 0.62, (0, -0.175, 0.30), "limewash"))
    objs.append(C.box("pleat_border", (0.035, 0.045, 0.62), (0.085, -0.175, 0.61), "turmeric"))
    # Waist cord
    objs.append(C.cyl("waist_cord", 0.222, 0.222, 0.055, (0, 0, 0.94), "sack_dark", sides=8,
                      scale_xy=(1.0, 0.68), cap_bottom=False, cap_top=False))
    # Turmeric shoulder cloth (angavastram): over left shoulder, front and back
    objs.append(C.beam_box("angavastram_front", (0.20, -0.145, 1.37), (0.17, -0.15, 0.98), 0.14, 0.04, "turmeric"))
    objs.append(C.beam_box("angavastram_back", (0.20, 0.02, 1.37), (0.16, 0.17, 0.92), 0.16, 0.04, "turmeric"))
    # Turmeric headcloth: dome + thick wrapped band + side knot/tail, sitting above the brows
    objs.append(C.cyl("headcloth_dome", 0.165, 0.10, 0.09, (0, 0.01, 1.62), "turmeric", sides=8,
                      scale_xy=(1.0, 0.96), cap_bottom=False, cap_top=True))
    objs.append(C.torus("headcloth_band", 0.15, 0.045, (0, 0.01, 1.665), "turmeric",
                        major_segs=10, minor_segs=5, scale=(1.0, 0.96, 0.80)))
    objs.append(C.ico("headcloth_knot", 0.055, (0.15, 0.06, 1.67), "turmeric", subdiv=0))
    objs.append(C.beam_box("headcloth_tail", (0.155, 0.07, 1.66), (0.21, 0.13, 1.44), 0.08, 0.04, "turmeric"))
    return [C.join_objs(objs, "farmer")]


# ===========================================================================
# 3. merchant: big turban, gold chain, round belly
# ===========================================================================

def build_merchant():
    objs = []
    arm_pose = {
        -1: ((-0.255, 0.0, 1.29), (-0.39, -0.04, 1.07), (-0.27, -0.25, 1.00)),
        1: ((0.255, 0.0, 1.29), (0.39, -0.04, 1.07), (0.27, -0.25, 1.00)),
    }
    build_body(objs, skin="skin", hair="hair", torso="turmeric", arm_mat="turmeric", leg_mat="limewash",
               foot_mat="wood", sole_mat="wood", arm_pose=arm_pose, torso_scale=1.05,
               arm_radius=0.08, moustache=2, smile=True)
    # Round belly + long kurta tail + indigo hem
    objs.append(C.uvsphere("belly", 1.0, (0, -0.08, 1.00), "turmeric", segs=8, rings=5,
                           scale=(0.30, 0.26, 0.28)))
    objs.append(C.cyl("kurta_tail", 0.34, 0.30, 0.48, (0, 0, 0.42), "turmeric", sides=8,
                      scale_xy=(1.0, 0.78), cap_bottom=True, cap_top=False))
    objs.append(C.cyl("kurta_hem", 0.347, 0.347, 0.06, (0, 0, 0.42), "indigo", sides=8,
                      scale_xy=(1.0, 0.78), cap_bottom=False, cap_top=False))
    # Indigo sash around the waist + gold buckle
    objs.append(C.cyl("sash", 0.315, 0.315, 0.14, (0, -0.04, 0.84), "indigo", sides=8,
                      scale_xy=(1.0, 0.82), cap_bottom=False, cap_top=False))
    objs.append(C.box("buckle", (0.14, 0.05, 0.12), (0, -0.335, 0.91), "gold"))
    # Indigo vest: back panel, shoulder straps, front lapels with gold trim
    objs.append(C.box("vest_back", (0.48, 0.06, 0.34), (0, 0.15, 1.22), "indigo"))
    for sx in (-1, 1):
        objs.append(C.box("vest_shoulder", (0.15, 0.30, 0.06), (sx * 0.17, 0.0, 1.37), "indigo"))
        objs.append(C.box("vest_lapel", (0.14, 0.06, 0.20), (sx * 0.19, -0.17, 1.28), "indigo"))
        objs.append(C.box("vest_trim", (0.03, 0.02, 0.20), (sx * 0.13, -0.205, 1.28), "gold"))
    # Gold chain + pendant
    objs.append(C.torus("chain", 0.17, 0.035, (0, -0.19, 1.34), "gold", major_segs=8, minor_segs=4,
                        rot=(math.pi / 2.0, 0, 0), arc_start=math.pi, arc_end=2.0 * math.pi))
    objs.append(C.ico("pendant", 0.075, (0, -0.21, 1.14), "gold", subdiv=0, scale=(1.0, 0.5, 1.2)))
    objs.append(C.ico("pendant_gem", 0.035, (0, -0.25, 1.14), "terracotta", subdiv=0))
    # Big turban: three stacked indigo wraps, turmeric + gold bands, front jewel.
    # Bottom edge at z=1.66 so the brows and eyes stay visible.
    objs.append(C.cyl("turban_low", 0.23, 0.25, 0.14, (0, 0.01, 1.66), "indigo", sides=8,
                      scale_xy=(1.02, 0.98), cap_bottom=False, cap_top=False))
    objs.append(C.cyl("turban_mid", 0.25, 0.22, 0.14, (0, 0.01, 1.80), "indigo", sides=8,
                      scale_xy=(1.02, 0.98), cap_bottom=False, cap_top=False))
    objs.append(C.cyl("turban_top", 0.22, 0.11, 0.12, (0, 0.01, 1.94), "indigo", sides=8,
                      scale_xy=(1.02, 0.98), cap_bottom=False, cap_top=True))
    objs.append(C.torus("turban_band_turmeric", 0.245, 0.035, (0, 0.01, 1.80), "turmeric",
                        major_segs=10, minor_segs=4, rot=(0.10, 0.0, 0.0), scale=(1.02, 0.98, 1.0)))
    objs.append(C.torus("turban_band_gold", 0.205, 0.03, (0, 0.01, 1.93), "gold",
                        major_segs=10, minor_segs=4, rot=(-0.08, 0.0, 0.0), scale=(1.02, 0.98, 1.0)))
    objs.append(C.ico("turban_jewel", 0.065, (0, -0.245, 1.84), "gold", subdiv=0, scale=(1.0, 0.6, 1.2)))
    objs.append(C.ico("turban_gem", 0.032, (0, -0.285, 1.84), "terracotta", subdiv=0))
    return [C.join_objs(objs, "merchant")]


# ===========================================================================
# 4. old_woman: white saree over her head, white hair in a bun, slight stoop
# ===========================================================================

def build_old_woman():
    objs = []
    hx, hy, hz = 0.0, -0.12, -0.04          # stooped head position
    arm_pose = {
        -1: ((-0.255, -0.07, 1.28), (-0.34, -0.12, 1.06), (-0.36, -0.27, 1.02)),
        1: ((0.255, -0.07, 1.28), (0.31, -0.08, 1.06), (0.32, -0.11, 0.84)),
    }
    build_body(objs, skin="skin", hair="grey", torso="limewash", arm_mat="limewash", leg_mat="limewash",
               foot_mat="skin", sole_mat="wood", arm_pose=arm_pose, torso_scale=0.95,
               arm_radius=0.068, bindi="round", brow_mat="grey",
               head_shift=(hx, hy, hz), head_scale=(1.0, 0.94, 0.96), stoop=1.0, smile=True)
    # White saree skirt to the ankles, indigo hem, front pleat
    objs.append(C.cyl("saree_skirt", 0.28, 0.21, 0.90, (0, 0, 0.08), "white", sides=8,
                      scale_xy=(1.0, 0.64), cap_bottom=True, cap_top=False))
    objs.append(C.cyl("saree_hem", 0.287, 0.287, 0.07, (0, 0, 0.08), "indigo", sides=8,
                      scale_xy=(1.0, 0.64), cap_bottom=False, cap_top=False))
    objs.append(C.tapered_box("saree_pleat", 0.14, 0.04, 0.20, 0.04, 0.70, (0, -0.175, 0.18), "white"))
    objs.append(C.box("pleat_border", (0.20, 0.045, 0.05), (0, -0.175, 0.205), "indigo"))
    # Pallu across the chest from right waist to left shoulder, with indigo border
    objs.append(C.beam_box("pallu_front", (-0.22, -0.16, 0.98), (0.20, -0.235, 1.34), 0.045, 0.22, "white"))
    objs.append(C.beam_box("pallu_border", (-0.155, -0.165, 0.904), (0.265, -0.24, 1.264), 0.03, 0.05, "indigo"))
    # Back drape with indigo border
    objs.append(C.box("pallu_back", (0.26, 0.05, 0.60), (0.18, 0.11, 1.05), "white"))
    objs.append(C.box("pallu_back_border", (0.26, 0.055, 0.05), (0.18, 0.11, 0.77), "indigo"))
    # White saree veil over the head, set back so it frames the face instead of wrapping the chin
    objs.append(C.uvsphere("head_veil", 1.0, (hx, hy + 0.075, 1.59 + hz), "white", segs=8, rings=4,
                           scale=(0.175, 0.145, 0.13)))
    # White hair bun peeking out at the back-top of the head
    objs.append(C.ico("hair_bun", 0.085, (hx, hy + 0.21, 1.64 + hz), "grey", subdiv=0, scale=(1.0, 0.9, 1.0)))
    # Walking stick in the right hand (viewer's left)
    objs.append(C.beam_cyl("stick", (-0.38, -0.32, 0.0), (-0.36, -0.28, 1.10), 0.038, 0.032, "wood", sides=6, cap=True))
    objs.append(C.ico("stick_knob", 0.065, (-0.357, -0.278, 1.13), "wood", subdiv=0))
    return [C.join_objs(objs, "old_woman")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("hero", build_hero),
    ("farmer", build_farmer),
    ("merchant", build_merchant),
    ("old_woman", build_old_woman),
]

LIMITS = {"hero": 1500, "farmer": 1500, "merchant": 1500, "old_woman": 1500}


def build_all(only=None, render=True):
    stats = {}
    for name, builder in MODELS:
        if only and name not in only:
            continue
        C.reset_scene()
        roots = builder()
        obj = roots[0]
        tris = C.tri_count(obj)
        lo, hi = C.bounds(roots)
        glo, ghi = C.godot_bounds(roots)
        stats[name] = {
            "tris": tris, "limit": LIMITS.get(name),
            "blender_min": [round(v, 3) for v in lo], "blender_max": [round(v, 3) for v in hi],
            "godot_min": [round(v, 3) for v in glo], "godot_max": [round(v, 3) for v in ghi],
            "objects": [obj.name],
        }
        path = C.export_glb(name, roots)
        print("MODEL %-12s tris=%4d limit=%s  size=%.2f x %.2f x %.2f  -> %s" % (
            name, tris, LIMITS.get(name), hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], path))
        if render:
            C.render_previews(name, roots, ground="earth")
    return stats


def build_library_blend():
    C.reset_scene()
    for idx, (name, builder) in enumerate(MODELS):
        roots = builder()
        for r in roots:
            r.location = ((idx - 1.5) * 1.6, 0.0, 0.0)
    C._plane_obj("LibraryGround", 40, 40, (0, 0, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 7.5
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 30.0
    cam.location = (0.579 * D, -0.579 * D, 1.0 + 0.574 * D)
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
    C.save_blend(os.path.join(C.BLENDER_DIR, "people.blend"))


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
    stats_path = os.path.join(C.BLENDER_DIR, "stats_people.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE people:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
