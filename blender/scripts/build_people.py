"""Build the high-detail people for Levels 1-3:
hero, farmer, merchant, old_woman, minister, clerk, foreman, builder, old_man, worker.

Run:  blender --background --factory-startup --python blender/scripts/build_people.py
      (optional) -- --only hero,old_woman

One shared 1.70 m body (rounded head, face, fingers, sandals), different clothes,
colours, hair, jewellery and props. Every character is a single mesh object (no bones),
origin at the base centre, facing -Y. Smooth shading, bevels and vertex colours.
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
# Small geometry helpers
# ===========================================================================

def ell(objs, name, center, radii, mat, segs=14, rings=9, rot=(0, 0, 0)):
    objs.append(C.uvsphere(name, 1.0, center, mat, segs=segs, rings=rings, scale=radii, rot=rot))


def oriented_ell(objs, name, center, radii, axes, mat, segs=12, rings=8):
    """Ellipsoid with arbitrary local axes (ax, ay, az) and radii (rx, ry, rz)."""
    v, f = C.uv_sphere_geo(1.0, segs, rings)
    ax, ay, az = axes
    c = Vector(center)
    wv = []
    for (x, y, z) in v:
        p = c + ax * (x * radii[0]) + ay * (y * radii[1]) + az * (z * radii[2])
        wv.append((p.x, p.y, p.z))
    objs.append(C.make_obj(name, wv, f, mat, smooth=True))


def loft_rings(objs, name, specs, mat, n=16, cap_start=True, cap_end=True, phase=0.0):
    """Loft through rings. specs: list of dicts with z, rx, ry, optional cx, cy, mod, zmod."""
    rings = []
    for sp in specs:
        z, rx, ry = sp["z"], sp["rx"], sp["ry"]
        cx, cy = sp.get("cx", 0.0), sp.get("cy", 0.0)
        mod, zmod = sp.get("mod"), sp.get("zmod")
        pts = []
        for i in range(n):
            a = phase + TAU * i / n
            m = mod(a) if mod else 1.0
            zz = z + (zmod(a) if zmod else 0.0)
            pts.append((cx + math.cos(a) * rx * m, cy + math.sin(a) * ry * m, zz))
        rings.append(pts)
    objs.append(C.loft(name, rings, mat, cap_start=cap_start, cap_end=cap_end))


def lean_pt(p, lean, pivot_z=0.88):
    if abs(lean) < 1e-9:
        return Vector(p)
    x, y, z = p
    dz = z - pivot_z
    return Vector((x, y - math.sin(lean) * dz, pivot_z + math.cos(lean) * dz))


def pleat_mod(center=-math.pi / 2.0, width=0.75, count=4, amp=0.045):
    def mod(a):
        d = (a - center + math.pi) % TAU - math.pi
        if abs(d) > width:
            return 1.0
        fall = 0.5 + 0.5 * math.cos(d / width * math.pi)
        return 1.0 + amp * fall * math.cos(d / width * math.pi * count)
    return mod


def fold_mod(count=8, amp=0.018, phase=0.0):
    return lambda a: 1.0 + amp * math.sin(a * count + phase)


# ===========================================================================
# Hands with simple fingers
# ===========================================================================

def add_ribbon(objs, name, pts, width, mat, normal_hint=(0, -1, 0), rows=3, ridge=0.008):
    """Flat/ridged ribbon along a 3D polyline (for straps, belts, cloth edges)."""
    n = len(pts)
    cols = []
    for i in range(n):
        p = Vector(pts[i])
        if i == 0:
            tang = (Vector(pts[1]) - p).normalized()
        elif i == n - 1:
            tang = (p - Vector(pts[i - 1])).normalized()
        else:
            tang = (Vector(pts[i + 1]) - Vector(pts[i - 1])).normalized()
        nrm = Vector(normal_hint)
        nrm = nrm - tang * nrm.dot(tang)
        if nrm.length < 1e-6:
            nrm = Vector((0, 0, 1))
        nrm.normalize()
        across = tang.cross(nrm).normalized()
        col = []
        for r in range(rows):
            u = (r / (rows - 1.0)) * 2.0 - 1.0
            off = ridge * (1.0 - abs(u)) if rows > 2 else 0.0
            col.append(p + across * (u * width / 2.0) + nrm * off)
        cols.append(col)
    verts = [tuple(p) for col in cols for p in col]
    faces = []
    for i in range(n - 1):
        for r in range(rows - 1):
            a = i * rows + r
            b = (i + 1) * rows + r
            faces.append((a, b, b + 1, a + 1))
    objs.append(C.make_obj(name, verts, faces, mat, recalc=False, flat=True))


def add_hand(objs, wrist, forearm_dir, palm_normal, thumb_sign, skin, curl=0.35, scale=1.0):
    """Palm + 4 two-segment fingers + thumb. thumb_sign: +1 if thumb is on +s side."""
    f = Vector(forearm_dir).normalized()
    n = Vector(palm_normal)
    n = (n - f * n.dot(f))
    if n.length < 1e-6:
        n = Vector((1, 0, 0))
    n.normalize()
    s = f.cross(n).normalized()
    w = Vector(wrist)
    # palm
    pc = w + f * (0.055 * scale)
    oriented_ell(objs, "palm", pc, (0.043 * scale, 0.021 * scale, 0.058 * scale), (s, n, f), skin,
                 segs=10, rings=6)
    # wrist joint
    ell(objs, "wrist", w, (0.036 * scale, 0.036 * scale, 0.036 * scale), skin, segs=8, rings=5)
    # fingers
    a1 = 0.30 + curl * 1.15
    a2 = 0.35 + curl * 1.05
    for k, off in enumerate((-0.030, -0.010, 0.010, 0.030)):
        base = w + f * (0.098 * scale) + s * (off * scale)
        fan = s * (off * 2.2)
        d1 = (f * math.cos(a1) + n * math.sin(a1) + fan).normalized()
        p1 = base + d1 * (0.044 * scale)
        d2 = (f * math.cos(a1 + a2) + n * math.sin(a1 + a2) + fan * 0.6).normalized()
        p2 = p1 + d2 * (0.036 * scale)
        r = (0.0125 if k in (1, 2) else 0.0115) * scale
        objs.append(C.capsule("finger_a", base, p1, r, r * 0.92, skin, sides=5, cap_rings=2, body_rings=1))
        objs.append(C.capsule("finger_b", p1, p2, r * 0.92, r * 0.78, skin, sides=5, cap_rings=2, body_rings=1))
    # thumb
    tb = w + f * (0.032 * scale) + s * (thumb_sign * 0.040 * scale) + n * (0.006 * scale)
    td1 = (f * 0.55 + s * (thumb_sign * 0.72) + n * 0.35).normalized()
    tp1 = tb + td1 * (0.046 * scale)
    td2 = (f * 0.75 + s * (thumb_sign * 0.25) + n * 0.55).normalized()
    tp2 = tp1 + td2 * (0.036 * scale)
    tr = 0.015 * scale
    objs.append(C.capsule("thumb_a", tb, tp1, tr, tr * 0.9, skin, sides=5, cap_rings=2, body_rings=1))
    objs.append(C.capsule("thumb_b", tp1, tp2, tr * 0.9, tr * 0.75, skin, sides=5, cap_rings=2, body_rings=1))


# ===========================================================================
# Feet and sandals
# ===========================================================================

def add_foot(objs, side, skin, sole_mat="wood", strap_mat="sack_dark", style="sandal",
             foot_mat=None, toe_mat=None):
    """Foot at x = side*0.115, heel near y=+0.07, toes near y=-0.19."""
    fx = side * 0.115
    fm = foot_mat or skin
    tm = toe_mat or skin
    # compact sole, just past the toes (no long ski look)
    objs.append(C.box("sole", (0.100, 0.250, 0.026), (fx, -0.050, 0.013), sole_mat, bevel=0.012))
    # foot body: heel -> ball, rounded
    objs.append(C.capsule("foot", (fx, 0.035, 0.065), (fx, -0.085, 0.055), 0.048, 0.052, fm, sides=8, cap_rings=2, body_rings=1))
    # instep / arch
    ell(objs, "instep", (fx, -0.015, 0.085), (0.050, 0.078, 0.045), fm, segs=10, rings=6)
    # toes (5 small rounded shapes)
    for k in range(5):
        tx = fx + (k - 2) * 0.020 * (-side)  # big toe on the inner side
        ty = -0.132 - (0.010 if k == 0 else 0.0) + abs(k - 1.5) * 0.005
        r = 0.016 if k == 0 else 0.0125 - abs(k - 1.5) * 0.001
        ell(objs, "toe", (tx, ty, 0.040), (r, r * 1.25, r * 0.95), tm, segs=6, rings=4)
    if style == "sandal":
        # thin toe strap + ankle strap
        objs.append(C.torus("toe_strap", 0.054, 0.008, (fx, -0.082, 0.068), strap_mat, major_segs=10, minor_segs=4,
                            rot=(0.18, 0, 0), scale=(1.0, 1.12, 1.0)))
        objs.append(C.torus("ankle_strap", 0.050, 0.009, (fx, 0.015, 0.135), strap_mat, major_segs=10, minor_segs=4,
                            scale=(1.0, 1.12, 1.0)))
    elif style == "shoe":
        # closed shoe upper + gold trim
        ell(objs, "shoe_upper", (fx, -0.055, 0.075), (0.056, 0.105, 0.055), fm, segs=10, rings=6)
        objs.append(C.torus("shoe_trim", 0.052, 0.009, (fx, -0.010, 0.105), strap_mat, major_segs=10, minor_segs=4,
                            scale=(1.0, 1.12, 1.0)))


# ===========================================================================
# Head and face
# ===========================================================================

def add_head(objs, hc, hs, skin="skin", lip="lip", brow_mat="hair", hair_mat="hair",
             hair_style="short", smile=True, lip_scale=1.0, brow_thick=1.0, age=0.0,
             moustache=0, moustache_mat=None, beard=False, beard_mat="grey", bindi=None,
             glasses=False, glasses_mat="gold", earrings=None, tilak=False):
    """Detailed rounded head. hc = cranium centre (world), hs = (sx, sy, sz) scale."""
    hx, hy, hz = hc
    sx, sy, sz = hs

    def P(x, y, z):
        return (hx + x * sx, hy + y * sy, hz + z * sz)

    def R(rx, ry, rz):
        return (rx * sx, ry * sy, rz * sz)

    if moustache_mat is None:
        moustache_mat = hair_mat
    # cranium, jaw, chin, cheeks
    ell(objs, "cranium", P(0, 0.01, 0.0), R(0.148, 0.155, 0.145), skin, segs=18, rings=10)
    ell(objs, "jaw", P(0, -0.02, -0.065), R(0.115, 0.125, 0.090), skin, segs=14, rings=8)
    ell(objs, "chin", P(0, -0.090, -0.115), R(0.050, 0.050, 0.040), skin, segs=10, rings=6)
    for s in (-1, 1):
        ell(objs, "cheek", P(s * 0.070, -0.095, -0.045), R(0.050, 0.045, 0.045), skin, segs=10, rings=6)
    # ears
    for s in (-1, 1):
        ell(objs, "ear", P(s * 0.152, 0.005, -0.010), R(0.028, 0.045, 0.060), skin, segs=10, rings=6)
        ell(objs, "ear_in", P(s * 0.160, -0.005, -0.010), R(0.012, 0.025, 0.035), "skin_dark", segs=8, rings=5)
    # eyes: sclera, iris, pupil, highlight, eyelids (set slightly into the face)
    for s in (-1, 1):
        ex, ey, ez = s * 0.058, -0.132, 0.012
        ell(objs, "eye_white", P(ex, ey, ez), R(0.027, 0.014, 0.023), "white", segs=10, rings=6)
        ell(objs, "iris", P(ex, ey - 0.011, ez - 0.002), R(0.015, 0.007, 0.015), "hair_brown", segs=8, rings=5)
        ell(objs, "pupil", P(ex, ey - 0.015, ez - 0.002), R(0.008, 0.004, 0.009), "hair", segs=8, rings=4)
        ell(objs, "glint", P(ex - 0.005, ey - 0.018, ez + 0.007), R(0.004, 0.003, 0.004), "white", segs=6, rings=4)
        # upper eyelid (skin) and lower lid (slightly darker)
        ell(objs, "lid_up", P(ex, ey - 0.003, ez + 0.021), R(0.029, 0.017, 0.010), skin, segs=10, rings=5)
        ell(objs, "lid_low", P(ex, ey - 0.002, ez - 0.020), R(0.026, 0.015, 0.005), "skin_dark", segs=10, rings=5)
        # brow: two capsules, arched
        b0 = P(s * 0.022, -0.140, 0.058)
        b1 = P(s * 0.060, -0.147, 0.070)
        b2 = P(s * 0.100, -0.130, 0.058)
        br = 0.010 * brow_thick
        objs.append(C.capsule("brow_a", b0, b1, br, br * 0.95, brow_mat, sides=5, cap_rings=2, body_rings=1))
        objs.append(C.capsule("brow_b", b1, b2, br * 0.95, br * 0.65, brow_mat, sides=5, cap_rings=2, body_rings=1))
    # nose: bridge, tip, wings, nostrils
    objs.append(C.capsule("nose_bridge", P(0, -0.145, 0.020), P(0, -0.180, -0.040), 0.013 * sx, 0.019 * sx, skin,
                          sides=8, cap_rings=2, body_rings=2))
    ell(objs, "nose_tip", P(0, -0.188, -0.050), R(0.022, 0.023, 0.019), skin, segs=10, rings=6)
    for s in (-1, 1):
        ell(objs, "nose_wing", P(s * 0.021, -0.168, -0.052), R(0.016, 0.018, 0.014), skin, segs=8, rings=5)
        ell(objs, "nostril", P(s * 0.015, -0.180, -0.061), R(0.0065, 0.0065, 0.004), "skin_dark", segs=6, rings=4)
    # lips
    ls = lip_scale
    for s in (-1, 1):
        ell(objs, "lip_up", P(s * 0.021, -0.145, -0.092), R(0.024 * ls, 0.013 * ls, 0.010 * ls), lip, segs=8, rings=5)
        ell(objs, "lip_corner", P(s * 0.043, -0.137, -0.086 if smile else -0.096), R(0.013 * ls, 0.011 * ls, 0.008 * ls),
            lip, segs=6, rings=4)
    ell(objs, "lip_low", P(0, -0.148, -0.105), R(0.033 * ls, 0.015 * ls, 0.012 * ls), lip, segs=10, rings=5)
    # moustache
    if moustache == 1:
        for s in (-1, 1):
            objs.append(C.capsule("moustache", P(s * 0.010, -0.150, -0.072), P(s * 0.060, -0.140, -0.078),
                                  0.012 * sx, 0.008 * sx, moustache_mat, sides=5, cap_rings=2, body_rings=1))
    elif moustache >= 2:
        for s in (-1, 1):
            objs.append(C.capsule("moustache_in", P(s * 0.008, -0.152, -0.070), P(s * 0.060, -0.145, -0.082),
                                  0.016 * sx, 0.012 * sx, moustache_mat, sides=6, cap_rings=2, body_rings=1))
            objs.append(C.capsule("moustache_out", P(s * 0.060, -0.145, -0.082), P(s * 0.105, -0.125, -0.052),
                                  0.012 * sx, 0.006 * sx, moustache_mat, sides=6, cap_rings=2, body_rings=1))
    # beard (builder)
    if beard:
        ell(objs, "beard_main", P(0, -0.085, -0.145), R(0.115, 0.090, 0.115), beard_mat, segs=14, rings=8)
        ell(objs, "beard_low", P(0, -0.095, -0.235), R(0.080, 0.065, 0.085), beard_mat, segs=12, rings=7)
        for s in (-1, 1):
            ell(objs, "beard_side", P(s * 0.085, -0.060, -0.105), R(0.050, 0.065, 0.085), beard_mat, segs=10, rings=6)
            objs.append(C.capsule("beard_moust", P(s * 0.010, -0.155, -0.070), P(s * 0.075, -0.140, -0.085),
                                  0.016 * sx, 0.010 * sx, beard_mat, sides=6, cap_rings=2, body_rings=1))
    # hair
    if hair_style != "none":
        if hair_style == "receding":
            ell(objs, "hair_back", P(0, 0.055, 0.020), R(0.152, 0.135, 0.115), hair_mat, segs=14, rings=8)
            for s in (-1, 1):
                ell(objs, "hair_side", P(s * 0.135, 0.010, 0.005), R(0.030, 0.075, 0.065), hair_mat, segs=10, rings=6)
        else:
            ell(objs, "hair_cap", P(0, 0.035, 0.040), R(0.158, 0.160, 0.115), hair_mat, segs=16, rings=9)
            for s in (-1, 1):
                ell(objs, "sideburn", P(s * 0.143, -0.025, -0.010), R(0.014, 0.025, 0.038), hair_mat, segs=8, rings=5)
            if hair_style == "side_part":
                # natural side-parted hair: two soft swept masses hugging the top of the head, no brim
                ell(objs, "hair_sweep_l", P(-0.045, -0.020, 0.112), R(0.120, 0.112, 0.048), hair_mat, segs=12, rings=7,
                    rot=(0.18, 0.10, 0.22))
                ell(objs, "hair_sweep_r", P(0.070, -0.030, 0.102), R(0.072, 0.090, 0.040), hair_mat, segs=10, rings=6,
                    rot=(0.12, -0.12, -0.20))
                ell(objs, "hair_part", P(0.030, -0.075, 0.128), R(0.014, 0.070, 0.022), "skin_dark", segs=8, rings=5)
            elif hair_style == "short":
                # soft hairline roll hugging the top of the forehead
                ell(objs, "hair_roll", P(0, -0.070, 0.108), R(0.128, 0.070, 0.040), hair_mat, segs=12, rings=7,
                    rot=(0.25, 0.0, 0.0))
            elif hair_style == "bun":
                # grey hairline tucked under the veil
                for k, (fx, fy, fz, rx, ry, rz) in enumerate((
                        (-0.090, -0.092, 0.096, 0.055, 0.022, 0.022),
                        (-0.030, -0.100, 0.102, 0.058, 0.020, 0.022),
                        (0.030, -0.098, 0.102, 0.058, 0.020, 0.022),
                        (0.088, -0.088, 0.096, 0.050, 0.020, 0.020))):
                    ell(objs, "fringe", P(fx, fy, fz), R(rx, ry, rz), hair_mat, segs=8, rings=5)
                ell(objs, "hair_bun", P(0, 0.165, 0.020), R(0.075, 0.075, 0.070), hair_mat, segs=14, rings=8)
    # bindi / tilak
    if bindi == "round":
        ell(objs, "bindi", P(0, -0.142, 0.075), R(0.016, 0.008, 0.016), "red", segs=8, rings=5)
    elif bindi == "tilak":
        ell(objs, "tilak", P(0, -0.140, 0.078), R(0.012, 0.008, 0.030), "turmeric", segs=8, rings=5)
    # thick round glasses (old man)
    if glasses:
        for s in (-1, 1):
            gx, gy, gz = s * 0.058, -0.160, 0.008
            objs.append(C.torus("glasses_rim", 0.040, 0.010, P(gx, gy, gz), glasses_mat, major_segs=14, minor_segs=5,
                                rot=(math.pi / 2.0, 0, 0)))
            ell(objs, "glasses_lens", P(gx, gy - 0.002, gz), R(0.036, 0.006, 0.036), "water_light", segs=12, rings=5)
            objs.append(C.capsule("glasses_arm", P(s * 0.098, -0.155, 0.012), P(s * 0.150, -0.010, 0.005),
                                  0.007, 0.006, glasses_mat, sides=5, cap_rings=2, body_rings=1))
        objs.append(C.capsule("glasses_bridge", P(-0.020, -0.163, 0.012), P(0.020, -0.163, 0.012),
                              0.007, 0.007, glasses_mat, sides=5, cap_rings=2, body_rings=1))
    # earrings
    if earrings:
        for s in (-1, 1):
            ell(objs, "earring", P(s * 0.160, 0.000, -0.070), R(0.018, 0.018, 0.022), earrings, segs=8, rings=5)
            objs.append(C.torus("earring_ring", 0.020, 0.006, P(s * 0.160, -0.002, -0.095), earrings,
                                major_segs=10, minor_segs=4, rot=(math.pi / 2.0, 0, 0)))


# ===========================================================================
# Shared high-detail body
# ===========================================================================

def build_body(objs, skin="skin", lip="lip", hair="hair", brow_mat=None, torso_mat="skin",
               arm_mat="skin", leg_mat="skin", foot_mat=None, sole_mat="wood", strap_mat="sack_dark",
               torso_scale=1.0, belly=0.0, female=False, arm_radius=0.07, forearm_mat=None,
               arm_pose=None, hand_pose=None, head_shift=(0.0, 0.0, 0.0), head_scale=(1.0, 1.0, 1.0),
               stoop=0.0, hair_style="short", hair_mat=None, brow_thick=1.0, lip_scale=1.0,
               smile=True, leg_radius_scale=1.0, bare_chest=False, foot_style="sandal",
               moustache=0, moustache_mat=None, beard=False, beard_mat="grey", bindi=None,
               glasses=False, glasses_mat="gold", earrings=None, tilak=False, age=0.0):
    """Build the shared body and return key joint positions (world space)."""
    if brow_mat is None:
        brow_mat = hair
    if hair_mat is None:
        hair_mat = hair
    lean = 0.16 * stoop
    s = torso_scale
    # --- legs + feet ---
    for side in (-1, 1):
        add_foot(objs, side, skin, sole_mat=sole_mat, strap_mat=strap_mat, style=foot_style, foot_mat=foot_mat)
        hip = Vector((side * 0.10 * s, 0.0, 0.88))
        knee = Vector((side * 0.115, -0.012, 0.50))
        ankle = Vector((side * 0.115, 0.0, 0.10))
        lr = leg_radius_scale
        objs.append(C.capsule("thigh", hip, knee, 0.095 * lr * s, 0.070 * lr, leg_mat, sides=10, cap_rings=2, body_rings=1))
        ell(objs, "knee", knee, (0.072 * lr, 0.072 * lr, 0.070 * lr), leg_mat, segs=10, rings=6)
        objs.append(C.capsule("calf", knee, ankle, 0.070 * lr, 0.048 * lr, leg_mat, sides=10, cap_rings=2, body_rings=1))
    # --- hips ---
    ell(objs, "hips", (0, 0.0, 0.90), (0.20 * s, 0.14 * s, 0.12), leg_mat, segs=14, rings=8)
    # --- torso loft (leaned by stoop) ---
    base_specs = [
        (0.88, 0.200, 0.135), (0.96, 0.205, 0.140), (1.06, 0.215, 0.148),
        (1.16, 0.232, 0.155), (1.24, 0.248, 0.158), (1.31, 0.252, 0.150), (1.36, 0.170, 0.120), (1.39, 0.100, 0.090),
    ]
    rings = []
    n = 18
    for (z, rx, ry) in base_specs:
        rx *= s
        ry *= s
        if female and 1.10 <= z <= 1.28:
            ry += 0.018
        if belly > 0 and 0.94 <= z <= 1.26:
            ry += belly * 0.05
        pts = []
        for i in range(n):
            a = TAU * i / n
            p = Vector((math.cos(a) * rx, math.sin(a) * ry, z))
            if belly > 0 and 0.94 <= z <= 1.26:
                p.y -= belly * 0.05 * max(0.0, -math.sin(a))
            pts.append(tuple(lean_pt(p, lean)))
        rings.append(pts)
    objs.append(C.loft("torso", rings, torso_mat, cap_start=True, cap_end=True))
    if bare_chest:
        for side in (-1, 1):
            p = lean_pt((side * 0.095 * s, -0.132 * s, 1.215), lean)
            ell(objs, "pec", p, (0.085 * s, 0.045, 0.062), skin, segs=14, rings=8)
        for k, zz in enumerate((1.10, 1.02)):
            p = lean_pt((0, -0.140 * s, zz), lean)
            ell(objs, "abs", p, (0.045, 0.025, 0.035), skin, segs=10, rings=6)
    # --- shoulders, arms, hands ---
    default_pose = {
        -1: ((-0.245 * s, 0.0, 1.31), (-0.300, -0.01, 1.08), (-0.315, -0.04, 0.85)),
        1: ((0.245 * s, 0.0, 1.31), (0.300, -0.01, 1.08), (0.315, -0.04, 0.85)),
    }
    poses = arm_pose or default_pose
    default_hands = {
        -1: {"palm_normal": (1, 0, 0), "thumb": 1, "curl": 0.35},
        1: {"palm_normal": (-1, 0, 0), "thumb": -1, "curl": 0.35},
    }
    hposes = hand_pose or default_hands
    info = {"shoulder": {}, "elbow": {}, "wrist": {}, "hand": {}, "hip": {}, "knee": {}, "ankle": {}}
    for side in (-1, 1):
        sh0, el0, wr0 = poses[side]
        sh = lean_pt(sh0, lean)
        el = lean_pt(el0, lean)
        wr = lean_pt(wr0, lean)
        info["shoulder"][side], info["elbow"][side], info["wrist"][side] = sh, el, wr
        # shoulder ball (kept modest so the sleeves do not look puffy)
        sr = 0.078 * (arm_radius / 0.07)
        ell(objs, "shoulder", sh, (sr, sr, sr * 0.95), arm_mat, segs=12, rings=7)
        fm = forearm_mat or arm_mat
        objs.append(C.capsule("upper_arm", sh, el, arm_radius, arm_radius * 0.86, arm_mat, sides=10, cap_rings=2, body_rings=1))
        ell(objs, "elbow", el, (arm_radius * 0.86,) * 3, fm, segs=10, rings=6)
        objs.append(C.capsule("forearm", el, wr, arm_radius * 0.86, arm_radius * 0.70, fm, sides=10, cap_rings=2, body_rings=1))
        hp = hposes[side]
        fd = (wr - el).normalized()
        add_hand(objs, wr, fd, hp["palm_normal"], hp["thumb"], skin, curl=hp.get("curl", 0.35),
                 scale=hp.get("scale", 1.0))
        info["hand"][side] = wr + fd * 0.06
    # --- neck + head ---
    neck_base = lean_pt((0, 0.01, 1.34), lean)
    hc = lean_pt((0, 0.0, 1.56), lean) + Vector(head_shift)
    neck_top = Vector((hc.x, hc.y + 0.01, hc.z - 0.10))
    objs.append(C.capsule("neck", neck_base, neck_top, 0.068, 0.062, skin, sides=12, cap_rings=2, body_rings=1))
    add_head(objs, hc, head_scale, skin=skin, lip=lip, brow_mat=brow_mat, hair_mat=hair_mat,
             hair_style=hair_style, smile=smile, lip_scale=lip_scale, brow_thick=brow_thick, age=age,
             moustache=moustache, moustache_mat=moustache_mat, beard=beard, beard_mat=beard_mat,
             bindi=bindi, glasses=glasses, glasses_mat=glasses_mat, earrings=earrings, tilak=tilak)
    info["head"] = hc
    info["head_scale"] = head_scale
    info["lean"] = lean
    info["torso_scale"] = s
    info["skin"] = skin
    return info


# ===========================================================================
# Clothing helpers
# ===========================================================================

def add_kurta(objs, info, mat, trim="turmeric", hem_z=0.55, hem_flare=0.035, buttons=4,
              collar=True, placket=True, sleeve_trim=True, fold_amp=0.018):
    """Long tunic over the torso from hem_z to the shoulders, with trim, placket and buttons."""
    s = info["torso_scale"]
    lean = info["lean"]
    n = 20
    specs = [
        (hem_z, 0.235 * s + hem_flare, 0.155 * s + hem_flare * 0.7),
        (hem_z + 0.10, 0.225 * s + hem_flare * 0.6, 0.148 * s + hem_flare * 0.4),
        (0.88, 0.210 * s, 0.142 * s),
        (0.98, 0.212 * s, 0.145 * s),
        (1.10, 0.225 * s, 0.152 * s),
        (1.22, 0.245 * s, 0.160 * s),
        (1.31, 0.255 * s, 0.152 * s),
        (1.36, 0.175 * s, 0.122 * s),
    ]
    rings = []
    for k, (z, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + (fold_amp * math.sin(a * 7.0 + k * 0.6) if k < 3 else 0.0)
            zz = z + (0.012 * math.sin(a * 5.0 + 0.5) if k == 0 else 0.0)
            p = Vector((math.cos(a) * rx * m, math.sin(a) * ry * m, zz))
            pts.append(tuple(lean_pt(p, lean)))
        rings.append(pts)
    objs.append(C.loft("kurta", rings, mat, cap_start=False, cap_end=True))
    # hem trim band
    trim_rings = []
    for (z, rx, ry) in ((hem_z - 0.005, 0.237 * s + hem_flare, 0.157 * s + hem_flare * 0.7),
                        (hem_z + 0.045, 0.236 * s + hem_flare, 0.156 * s + hem_flare * 0.7)):
        pts = []
        for i in range(n):
            a = TAU * i / n
            zz = z + (0.012 * math.sin(a * 5.0 + 0.5) if z < hem_z + 0.02 else 0.0)
            p = Vector((math.cos(a) * rx, math.sin(a) * ry, zz))
            pts.append(tuple(lean_pt(p, lean)))
        trim_rings.append(pts)
    objs.append(C.loft("kurta_hem", trim_rings, trim, cap_start=False, cap_end=False))
    # collar
    if collar:
        c = lean_pt((0, 0.0, 1.365), lean)
        objs.append(C.torus("collar", 0.105 * s, 0.028, c, trim, major_segs=14, minor_segs=5, scale=(1.0, 0.92, 1.0)))
    # placket + buttons
    if placket:
        for k in range(buttons):
            z = 1.31 - k * (0.36 / max(1, buttons - 1)) if buttons > 1 else 1.2
            ry = 0.150 * s if z > 1.2 else 0.145 * s
            p = lean_pt((0, -ry - 0.012, z), lean)
            ell(objs, "button", p, (0.018, 0.012, 0.018), trim, segs=8, rings=5)
        # placket strip
        p0 = lean_pt((0, -0.160 * s, 1.34), lean)
        p1 = lean_pt((0, -0.150 * s, 0.95), lean)
        objs.append(C.beam_box("placket", p0, p1, 0.022, 0.045, trim, bevel=0.006))
    # sleeve cuffs
    if sleeve_trim:
        for side in (-1, 1):
            wr = info["wrist"][side]
            el = info["elbow"][side]
            fd = (wr - el).normalized()
            objs.append(C.torus("cuff", 0.050, 0.014, wr - fd * 0.02, trim, major_segs=10, minor_segs=4,
                                rot=(math.acos(max(-1.0, min(1.0, fd.z))), 0, math.atan2(fd.x, -fd.y) if abs(fd.z) < 0.99 else 0)))


def add_dhoti(objs, info, mat="limewash", hem_z=0.16, trim="turmeric", pleats=True, waist_z=0.98,
              waist_band="sack_dark", fold_amp=0.02):
    """Dhoti wrap from hem_z to the waist, with front pleats, hem trim and waistband."""
    s = info["torso_scale"]
    n = 24
    specs = [
        (hem_z, 0.245 * s, 0.165 * s),
        (hem_z + 0.12, 0.238 * s, 0.160 * s),
        (0.55, 0.228 * s, 0.155 * s),
        (0.75, 0.218 * s, 0.148 * s),
        (0.90, 0.208 * s, 0.142 * s),
        (waist_z, 0.205 * s, 0.140 * s),
    ]
    pm = pleat_mod(width=0.85, count=4, amp=0.05) if pleats else None
    rings = []
    for k, (z, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = pm(a) if (pm and k < 4) else 1.0
            m *= 1.0 + fold_amp * math.sin(a * 6.0 + k * 0.5)
            zz = z + (0.012 * math.sin(a * 4.0) if k == 0 else 0.0)
            pts.append((math.cos(a) * rx * m, math.sin(a) * ry * m, zz))
        rings.append(pts)
    objs.append(C.loft("dhoti", rings, mat, cap_start=False, cap_end=False))
    # hem trim
    trim_rings = []
    for z in (hem_z - 0.004, hem_z + 0.055):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = pm(a) if pm else 1.0
            zz = z + (0.012 * math.sin(a * 4.0) if z < hem_z + 0.02 else 0.0)
            pts.append((math.cos(a) * 0.248 * s * m, math.sin(a) * 0.167 * s * m, zz))
        trim_rings.append(pts)
    objs.append(C.loft("dhoti_hem", trim_rings, trim, cap_start=False, cap_end=False))
    # waistband (rolled cloth)
    objs.append(C.torus("waistband", 0.205 * s, 0.030, (0, 0, waist_z + 0.01), waist_band, major_segs=20, minor_segs=6,
                        scale=(1.0, 0.69, 1.0)))
    # front pleat panel hanging from the waist
    if pleats:
        for k, (px, w, L) in enumerate(((0.0, 0.13, 0.62), (-0.055, 0.07, 0.52), (0.055, 0.07, 0.50))):
            objs.append(C.tapered_box("pleat", w, 0.035, w * 1.25, 0.03, L, (px, -0.168 * s, waist_z - L - 0.02), mat,
                                      bevel=0.012))
            objs.append(C.box("pleat_trim", (w * 1.22, 0.038, 0.045), (px, -0.168 * s, waist_z - L - 0.01), trim, bevel=0.008))


def add_saree_skirt(objs, info, mat="white", border="indigo", hem_z=0.08, waist_z=0.98):
    s = info["torso_scale"]
    n = 24
    specs = [
        (hem_z, 0.265 * s, 0.175 * s),
        (hem_z + 0.14, 0.252 * s, 0.168 * s),
        (0.55, 0.235 * s, 0.158 * s),
        (0.78, 0.220 * s, 0.148 * s),
        (0.92, 0.208 * s, 0.140 * s),
        (waist_z, 0.202 * s, 0.136 * s),
    ]
    pm = pleat_mod(width=0.8, count=5, amp=0.045)
    rings = []
    for k, (z, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = pm(a) if k < 4 else 1.0
            m *= 1.0 + 0.018 * math.sin(a * 7.0 + k * 0.4)
            zz = z + (0.010 * math.sin(a * 5.0) if k == 0 else 0.0)
            pts.append((math.cos(a) * rx * m, math.sin(a) * ry * m, zz))
        rings.append(pts)
    objs.append(C.loft("saree_skirt", rings, mat, cap_start=False, cap_end=False))
    # border at the hem
    trim_rings = []
    for z in (hem_z - 0.004, hem_z + 0.075):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = pm(a)
            zz = z + (0.010 * math.sin(a * 5.0) if z < hem_z + 0.02 else 0.0)
            pts.append((math.cos(a) * 0.268 * s * m, math.sin(a) * 0.177 * s * m, zz))
        trim_rings.append(pts)
    objs.append(C.loft("saree_border", trim_rings, border, cap_start=False, cap_end=False))


def add_draped_band(objs, name, centerline, width_fn, normal_fn, mat, rows=3, fold_amp=0.012,
                    fold_freq=3.0, border=None, border_w=0.035, n_cols=9):
    """Soft draped cloth strip along a 3D centerline. centerline(t) -> Vector; width_fn(t) -> half width;
    normal_fn(t) -> outward unit normal. Builds rows across the width with fold ridges."""
    cols = []
    for i in range(n_cols):
        t = i / (n_cols - 1.0)
        c = Vector(centerline(t))
        nrm = Vector(normal_fn(t)).normalized()
        # tangent along the band
        t2 = min(1.0, t + 0.02)
        t1 = max(0.0, t - 0.02)
        tang = (Vector(centerline(t2)) - Vector(centerline(t1))).normalized()
        across = tang.cross(nrm).normalized()
        hw = width_fn(t)
        col = []
        for r in range(rows):
            u = (r / (rows - 1.0)) * 2.0 - 1.0  # -1..1 across
            fold = fold_amp * math.cos(u * math.pi * 1.5) * (0.6 + 0.4 * math.sin(t * math.pi * fold_freq))
            p = c + across * (u * hw) + nrm * (0.012 + fold)
            col.append(p)
        cols.append(col)
    verts = [tuple(p) for col in cols for p in col]
    faces = []
    for i in range(n_cols - 1):
        for r in range(rows - 1):
            a = i * rows + r
            b = (i + 1) * rows + r
            faces.append((a, b, b + 1, a + 1))
    objs.append(C.make_obj(name, verts, faces, mat, recalc=False, flat=True))
    if border:
        # narrow border strip along the lower edge (r = rows-1)
        bcols = []
        for i in range(n_cols):
            t = i / (n_cols - 1.0)
            c = Vector(centerline(t))
            nrm = Vector(normal_fn(t)).normalized()
            t2 = min(1.0, t + 0.02)
            t1 = max(0.0, t - 0.02)
            tang = (Vector(centerline(t2)) - Vector(centerline(t1))).normalized()
            across = tang.cross(nrm).normalized()
            hw = width_fn(t)
            boff = 0.012 + fold_amp + 0.012
            p0 = c + across * (hw - border_w * 0.2) + nrm * boff
            p1 = c + across * (hw + border_w * 0.8) + nrm * boff
            bcols.append((p0, p1))
        bv = [tuple(p) for col in bcols for p in col]
        bf = []
        for i in range(n_cols - 1):
            a = i * 2
            b = (i + 1) * 2
            bf.append((a, b, b + 1, a + 1))
        objs.append(C.make_obj(name + "_border", bv, bf, border, recalc=False, flat=True))


def add_necklace(objs, info, mat="gold", beads=13, drop=0.16, radius=0.155, bead_r=0.016, pendant=None):
    """Bead chain hanging in a U on the chest, with optional pendant."""
    s = info["torso_scale"]
    lean = info["lean"]
    for k in range(beads):
        t = k / (beads - 1.0)
        a = math.pi * (0.15 + 0.70 * t)  # from one shoulder to the other
        x = math.cos(a) * radius * s
        z = 1.345 - math.sin(a) * drop
        y = -0.150 * s - 0.02 * math.sin(a)
        p = lean_pt((x, y, z), lean)
        ell(objs, "bead", p, (bead_r, bead_r, bead_r), mat, segs=6, rings=4)
    if pendant:
        p = lean_pt((0, -0.175 * s, 1.345 - drop - 0.025), lean)
        ell(objs, "pendant", p, (0.045, 0.020, 0.055), pendant, segs=10, rings=6)
        ell(objs, "pendant_gem", lean_pt((0, -0.195 * s, 1.345 - drop - 0.025), lean), (0.022, 0.012, 0.028),
            "red", segs=8, rings=5)


def add_bangles(objs, info, mat="gold", sides=(-1, 1), count=2):
    for side in sides:
        wr = info["wrist"][side]
        el = info["elbow"][side]
        fd = (wr - el).normalized()
        for k in range(count):
            p = wr - fd * (0.025 + k * 0.022)
            # torus around the forearm axis
            ang_x = math.acos(max(-1.0, min(1.0, fd.z)))
            ang_z = math.atan2(fd.x, -fd.y) if abs(fd.z) < 0.99 else 0.0
            objs.append(C.torus("bangle", 0.050, 0.010, p, mat, major_segs=10, minor_segs=4,
                                rot=(ang_x, 0, ang_z)))


def add_turban(objs, info, mat="indigo", band_mat="turmeric", gold_mat="gold", style="big",
               jewel=True, scale=1.0):
    """Wrapped turban / headcloth on the head. style: big, wrapped, cap."""
    hc = info["head"]
    hx, hy, hz = hc
    n = 18
    if style == "big":
        # raised so the brows and eyes stay visible under the turban
        specs = [
            (1.665, 0.215, 0.205, 0.0, 0.01),
            (1.71, 0.250, 0.235, 0.0, 0.01),
            (1.79, 0.265, 0.245, 0.0, 0.01),
            (1.87, 0.245, 0.225, 0.0, 0.01),
            (1.95, 0.205, 0.190, 0.0, 0.01),
            (2.01, 0.150, 0.140, 0.0, 0.01),
            (2.05, 0.070, 0.065, 0.0, 0.01),
        ]
        rings = []
        for k, (z, rx, ry, cx, cy) in enumerate(specs):
            pts = []
            for i in range(n):
                a = TAU * i / n
                m = 1.0 + 0.035 * math.sin(a * 5.0 + k * 0.9) + 0.02 * math.sin(a * 9.0 - k * 0.5)
                pts.append((hx + cx + math.cos(a) * rx * m, hy + cy + math.sin(a) * ry * m, hz + (z - 1.56)))
            rings.append(pts)
        objs.append(C.loft("turban", rings, mat, cap_start=True, cap_end=True))
        # wrapped bands (tilted tori)
        for (z, R, r, m, tilt) in ((1.795, 0.262, 0.036, band_mat, 0.12), (1.915, 0.222, 0.032, gold_mat, -0.10),
                                   (1.715, 0.245, 0.030, band_mat, 0.06)):
            objs.append(C.torus("turban_band", R, r, (hx, hy + 0.01, hz + (z - 1.56)), m, major_segs=18, minor_segs=6,
                                rot=(tilt, 0.05, 0.0), scale=(1.0, 0.94, 1.0)))
        # top knot / fan
        ell(objs, "turban_top", (hx, hy + 0.01, hz + (2.07 - 1.56)), (0.075, 0.070, 0.055), mat, segs=12, rings=7)
        if jewel:
            ell(objs, "turban_jewel", (hx, hy - 0.235, hz + (1.85 - 1.56)), (0.060, 0.035, 0.075), gold_mat, segs=10, rings=6)
            ell(objs, "turban_gem", (hx, hy - 0.265, hz + (1.85 - 1.56)), (0.028, 0.020, 0.036), "red", segs=8, rings=5)
    elif style == "wrapped":
        # headcloth: taller dome + twisted band + knot/tail
        specs = [
            (1.585, 0.168, 0.163, 0.0, 0.01),
            (1.64, 0.176, 0.170, 0.0, 0.01),
            (1.70, 0.160, 0.152, 0.0, 0.01),
            (1.745, 0.115, 0.108, 0.0, 0.01),
            (1.775, 0.055, 0.052, 0.0, 0.01),
        ]
        rings = []
        for k, (z, rx, ry, cx, cy) in enumerate(specs):
            pts = []
            for i in range(n):
                a = TAU * i / n
                m = 1.0 + 0.03 * math.sin(a * 6.0 + k * 1.1)
                pts.append((hx + cx + math.cos(a) * rx * m, hy + cy + math.sin(a) * ry * m, hz + (z - 1.56)))
            rings.append(pts)
        objs.append(C.loft("headcloth", rings, mat, cap_start=False, cap_end=True))
        objs.append(C.torus("headcloth_band", 0.166, 0.038, (hx, hy + 0.01, hz + (1.665 - 1.56)), band_mat,
                            major_segs=18, minor_segs=6, scale=(1.0, 0.96, 0.82)))
        ell(objs, "headcloth_knot", (hx + 0.155, hy + 0.055, hz + (1.67 - 1.56)), (0.050, 0.045, 0.045), band_mat, segs=10, rings=6)
        objs.append(C.capsule("headcloth_tail", (hx + 0.16, hy + 0.065, hz + (1.66 - 1.56)),
                              (hx + 0.215, hy + 0.13, hz + (1.43 - 1.56)), 0.042, 0.028, band_mat, sides=8, cap_rings=2, body_rings=2))
    elif style == "wrap_simple":
        # simple white head wrap (worker)
        objs.append(C.torus("headwrap_band", 0.163, 0.036, (hx, hy + 0.01, hz + (1.655 - 1.56)), mat,
                            major_segs=18, minor_segs=6, scale=(1.0, 0.96, 0.85)))
        ell(objs, "headwrap_top", (hx, hy + 0.02, hz + (1.705 - 1.56)), (0.140, 0.135, 0.075), mat, segs=14, rings=8)
        ell(objs, "headwrap_knot", (hx + 0.12, hy + 0.06, hz + (1.69 - 1.56)), (0.045, 0.040, 0.040), band_mat, segs=10, rings=6)
        objs.append(C.capsule("headwrap_tail", (hx + 0.125, hy + 0.07, hz + (1.68 - 1.56)),
                              (hx + 0.17, hy + 0.12, hz + (1.47 - 1.56)), 0.038, 0.026, mat, sides=8, cap_rings=2, body_rings=2))
    elif style == "tall_cap":
        # minister's tall cap: base band, tall tapered body, gold bands, front flap, top plume
        specs = [
            (1.63, 0.175, 0.170, 0.0, 0.01),
            (1.68, 0.180, 0.175, 0.0, 0.01),
            (1.78, 0.165, 0.160, 0.0, 0.01),
            (1.98, 0.140, 0.135, 0.0, 0.01),
            (2.10, 0.125, 0.120, 0.0, 0.01),
            (2.16, 0.070, 0.068, 0.0, 0.01),
        ]
        rings = []
        for k, (z, rx, ry, cx, cy) in enumerate(specs):
            pts = []
            for i in range(n):
                a = TAU * i / n
                m = 1.0 + 0.02 * math.sin(a * 6.0 + k * 0.8)
                pts.append((hx + cx + math.cos(a) * rx * m, hy + cy + math.sin(a) * ry * m, hz + (z - 1.56)))
            rings.append(pts)
        objs.append(C.loft("tall_cap", rings, mat, cap_start=True, cap_end=True))
        for (z, R, r, m) in ((1.69, 0.180, 0.028, gold_mat), (1.98, 0.145, 0.024, gold_mat), (2.10, 0.128, 0.022, band_mat)):
            objs.append(C.torus("cap_band", R, r, (hx, hy + 0.01, hz + (z - 1.56)), m, major_segs=18, minor_segs=5,
                                scale=(1.0, 0.97, 1.0)))
        # front flap / jewel
        ell(objs, "cap_flap", (hx, hy - 0.165, hz + (1.80 - 1.56)), (0.070, 0.030, 0.110), band_mat, segs=12, rings=7)
        ell(objs, "cap_jewel", (hx, hy - 0.195, hz + (1.80 - 1.56)), (0.035, 0.020, 0.045), gold_mat, segs=10, rings=6)
        # plume / top ornament
        ell(objs, "cap_top", (hx, hy + 0.01, hz + (2.18 - 1.56)), (0.055, 0.055, 0.050), gold_mat, segs=12, rings=7)
        objs.append(C.capsule("cap_plume", (hx, hy + 0.01, hz + (2.21 - 1.56)), (hx + 0.02, hy + 0.03, hz + (2.36 - 1.56)),
                              0.030, 0.008, band_mat, sides=8, cap_rings=2, body_rings=1))


def add_shawl(objs, info, mat="turmeric", stripe="terracotta", fringe="gold"):
    """Shawl draped over the shoulders with two hanging ends and stripes."""
    s = info["torso_scale"]
    lean = info["lean"]
    n = 22
    # shoulder wrap
    specs = [
        (1.20, 0.270 * s, 0.175 * s),
        (1.28, 0.285 * s, 0.180 * s),
        (1.35, 0.245 * s, 0.165 * s),
        (1.39, 0.175 * s, 0.130 * s),
    ]
    rings = []
    for k, (z, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + 0.035 * math.sin(a * 7.0 + k * 0.8)
            p = Vector((math.cos(a) * rx * m, math.sin(a) * ry * m, z))
            pts.append(tuple(lean_pt(p, lean)))
        rings.append(pts)
    objs.append(C.loft("shawl_wrap", rings, mat, cap_start=False, cap_end=False))
    # hanging ends on the front (left and right)
    for side in (-1, 1):
        x = side * 0.155 * s
        top = lean_pt((x, -0.175 * s, 1.24), lean)
        bot = Vector((x + side * 0.015, -0.185 * s, 0.72))
        # curved strip with folds
        cols = []
        for i in range(7):
            t = i / 6.0
            c = top.lerp(bot, t)
            c.y -= 0.025 * math.sin(t * math.pi)
            hw = 0.075 + 0.015 * t
            col = []
            for r in range(3):
                u = (r / 2.0) * 2.0 - 1.0
                col.append((c.x + u * hw, c.y - 0.012 * math.cos(u * math.pi * 1.5) - 0.008 * math.sin(t * 9.0 + side), c.z))
            cols.append(col)
        verts = [p for col in cols for p in col]
        faces = []
        for i in range(6):
            for r in range(2):
                a = i * 3 + r
                b = (i + 1) * 3 + r
                faces.append((a, b, b + 1, a + 1))
        objs.append(C.make_obj("shawl_end", verts, faces, mat, recalc=False, flat=True))
        # stripe near the bottom
        objs.append(C.box("shawl_stripe", (0.16, 0.03, 0.045), (bot.x, bot.y - 0.012, bot.z + 0.07), stripe, bevel=0.008))
        # fringe
        for k in range(4):
            fx = bot.x - 0.06 + k * 0.04
            objs.append(C.capsule("fringe", (fx, bot.y - 0.01, bot.z + 0.01), (fx, bot.y - 0.015, bot.z - 0.055),
                                  0.008, 0.005, fringe, sides=5, cap_rings=2, body_rings=1))


def add_sash(objs, info, mat="indigo", buckle="gold", z=0.94, r=0.215):
    s = info["torso_scale"]
    lean = info["lean"]
    objs.append(C.torus("sash", r * s, 0.040, tuple(lean_pt((0, 0, z), lean)), mat, major_segs=22, minor_segs=7,
                        scale=(1.0, 0.70, 1.0)))
    if buckle:
        p = lean_pt((0, -0.165 * s, z), lean)
        objs.append(C.box("buckle", (0.10, 0.035, 0.085), p, buckle, bevel=0.012))


def add_strap(objs, info, p0, p1, mat="wood", width=0.055, thick=0.022, n=8, bulge=0.0):
    """Curved strap from p0 to p1 across the chest/back (bulging outward in -Y)."""
    pts = []
    for i in range(n):
        t = i / (n - 1.0)
        p = Vector(p0).lerp(Vector(p1), t)
        p.y -= bulge * math.sin(t * math.pi)
        pts.append(p)
    add_ribbon(objs, "strap", pts, width, mat, normal_hint=(0, -1, 0), rows=3, ridge=0.010)


# ===========================================================================
# 1. hero: young clerk with a shoulder bag
# ===========================================================================

def build_hero():
    objs = []
    arm_pose = {
        -1: ((-0.245, 0.0, 1.31), (-0.300, -0.01, 1.08), (-0.315, -0.04, 0.85)),
        1: ((0.245, 0.0, 1.31), (0.345, -0.06, 1.08), (0.385, -0.12, 0.87)),
    }
    hand_pose = {
        -1: {"palm_normal": (1, 0, 0), "thumb": 1, "curl": 0.35},
        1: {"palm_normal": (-0.6, -0.8, 0), "thumb": -1, "curl": 0.30},
    }
    info = build_body(objs, skin="skin", lip="lip", hair="hair", torso_mat="indigo", arm_mat="indigo",
                      leg_mat="limewash", foot_mat="skin", sole_mat="wood", strap_mat="sack_dark",
                      torso_scale=0.98, arm_radius=0.066, arm_pose=arm_pose, hand_pose=hand_pose,
                      head_shift=(0.0, -0.005, 0.04), head_scale=(1.04, 1.0, 0.97), stoop=-0.18,
                      hair_style="side_part", bindi="tilak", smile=True, lip_scale=0.95, brow_thick=0.9)
    add_kurta(objs, info, "indigo", trim="turmeric", hem_z=0.55, hem_flare=0.035, buttons=4)
    # trouser cuffs
    for side in (-1, 1):
        objs.append(C.torus("trouser_cuff", 0.055, 0.016, (side * 0.115, 0.0, 0.135), "limewash",
                            major_segs=14, minor_segs=5, scale=(1.0, 1.0, 1.0)))
    # shoulder bag on the left hip (viewer's right)
    bx, by, bz = 0.40, 0.10, 0.93
    objs.append(C.box("bag", (0.15, 0.34, 0.32), (bx, by, bz), "sack", bevel=0.045, bevel_segments=2))
    objs.append(C.box("bag_flap", (0.16, 0.36, 0.13), (bx + 0.005, by, bz + 0.11), "turmeric", bevel=0.035, bevel_segments=2))
    ell(objs, "bag_button", (bx + 0.005, by - 0.185, bz + 0.06), (0.028, 0.016, 0.028), "gold", segs=8, rings=5)
    # a scroll peeking out of the bag
    objs.append(C.cyl("bag_scroll", 0.035, 0.035, 0.22, (bx - 0.02, by + 0.06, bz + 0.12), "sack_dark", sides=8,
                      rot=(0.15, 0.1, 0.0)))
    # strap across chest and back
    add_strap(objs, info, (-0.20, -0.165, 1.36), (0.38, -0.07, 1.10), mat="wood", width=0.055, thick=0.022, bulge=0.02)
    add_strap(objs, info, (-0.20, 0.155, 1.36), (0.38, 0.25, 1.10), mat="wood", width=0.055, thick=0.022, bulge=0.02)
    return [C.join_objs(objs, "hero")]


# ===========================================================================
# 2. clerk: hero body in green
# ===========================================================================

def build_clerk():
    objs = []
    arm_pose = {
        -1: ((-0.245, 0.0, 1.31), (-0.300, -0.01, 1.08), (-0.315, -0.04, 0.85)),
        1: ((0.245, 0.0, 1.31), (0.345, -0.06, 1.08), (0.385, -0.12, 0.87)),
    }
    hand_pose = {
        -1: {"palm_normal": (1, 0, 0), "thumb": 1, "curl": 0.35},
        1: {"palm_normal": (-0.6, -0.8, 0), "thumb": -1, "curl": 0.30},
    }
    info = build_body(objs, skin="skin", lip="lip", hair="hair", torso_mat="leaf", arm_mat="leaf",
                      leg_mat="limewash", foot_mat="skin", sole_mat="wood", strap_mat="sack_dark",
                      torso_scale=0.98, arm_radius=0.066, arm_pose=arm_pose, hand_pose=hand_pose,
                      head_shift=(0.0, 0.0, 0.025), head_scale=(1.0, 0.97, 0.98), stoop=-0.05,
                      hair_style="short", bindi="tilak", smile=True, lip_scale=0.9)
    add_kurta(objs, info, "leaf", trim="turmeric", hem_z=0.55, hem_flare=0.035, buttons=4)
    for side in (-1, 1):
        objs.append(C.torus("trouser_cuff", 0.055, 0.016, (side * 0.115, 0.0, 0.135), "limewash",
                            major_segs=14, minor_segs=5))
    # shoulder bag with indigo flap
    bx, by, bz = 0.40, 0.10, 0.93
    objs.append(C.box("bag", (0.15, 0.34, 0.32), (bx, by, bz), "sack", bevel=0.045, bevel_segments=2))
    objs.append(C.box("bag_flap", (0.16, 0.36, 0.13), (bx + 0.005, by, bz + 0.11), "indigo", bevel=0.035, bevel_segments=2))
    ell(objs, "bag_button", (bx + 0.005, by - 0.185, bz + 0.06), (0.028, 0.016, 0.028), "gold", segs=8, rings=5)
    objs.append(C.cyl("bag_scroll", 0.035, 0.035, 0.22, (bx - 0.02, by + 0.06, bz + 0.12), "sack_dark", sides=8,
                      rot=(0.15, 0.1, 0.0)))
    add_strap(objs, info, (-0.20, -0.165, 1.36), (0.38, -0.07, 1.10), mat="wood", width=0.055, thick=0.022, bulge=0.02)
    add_strap(objs, info, (-0.20, 0.155, 1.36), (0.38, 0.25, 1.10), mat="wood", width=0.055, thick=0.022, bulge=0.02)
    return [C.join_objs(objs, "clerk")]


# ===========================================================================
# 3. farmer: headcloth, dhoti
# ===========================================================================

def build_farmer():
    objs = []
    info = build_body(objs, skin="skin_dark", lip="terracotta_dark", hair="hair", torso_mat="skin_dark",
                      arm_mat="skin_dark", leg_mat="skin_dark", foot_mat="skin_dark", sole_mat="wood",
                      torso_scale=0.93, arm_radius=0.064, bare_chest=True, hair_style="none",
                      moustache=1, smile=True, lip_scale=0.85, brow_thick=1.0)
    add_dhoti(objs, info, mat="limewash", hem_z=0.16, trim="turmeric", pleats=True, waist_z=0.98, waist_band="sack_dark")
    # turmeric shoulder cloth (angavastram): one continuous curved drape over the left shoulder
    def angavastram(t):
        a = t * math.pi
        return Vector((0.17 + 0.05 * math.sin(a), -0.17 + 0.35 * t, 0.93 + 0.45 * (math.sin(a) ** 0.9)))
    add_draped_band(objs, "angavastram", angavastram, lambda t: 0.075 + 0.022 * math.sin(t * math.pi),
                    lambda t: Vector((0.2, -math.cos(t * math.pi), 0.35 + 0.65 * math.sin(t * math.pi))),
                    "turmeric", rows=4, fold_amp=0.012, fold_freq=2.0, border="gold", border_w=0.025, n_cols=13)
    add_turban(objs, info, mat="turmeric", band_mat="turmeric", style="wrapped")
    return [C.join_objs(objs, "farmer")]


# ===========================================================================
# 4. merchant: big turban, gold chain, round belly
# ===========================================================================

def build_merchant():
    objs = []
    arm_pose = {
        -1: ((-0.255, 0.0, 1.30), (-0.395, -0.04, 1.07), (-0.275, -0.25, 1.00)),
        1: ((0.255, 0.0, 1.30), (0.395, -0.04, 1.07), (0.275, -0.25, 1.00)),
    }
    hand_pose = {
        -1: {"palm_normal": (0.3, 0.95, 0), "thumb": 1, "curl": 0.55},
        1: {"palm_normal": (-0.3, 0.95, 0), "thumb": -1, "curl": 0.55},
    }
    info = build_body(objs, skin="skin", lip="terracotta_dark", hair="hair", torso_mat="turmeric",
                      arm_mat="turmeric", leg_mat="limewash", foot_mat="wood", sole_mat="wood",
                      strap_mat="gold", torso_scale=1.05, belly=1.0, arm_radius=0.08,
                      arm_pose=arm_pose, hand_pose=hand_pose, hair_style="none",
                      moustache=2, smile=True, lip_scale=0.85, brow_thick=1.25, foot_style="shoe")
    # big round belly
    ell(objs, "belly", (0, -0.10, 1.02), (0.295, 0.255, 0.275), "turmeric", segs=20, rings=12)
    # kurta tail + indigo hem
    n = 22
    specs = [(0.42, 0.335, 0.255), (0.55, 0.325, 0.248), (0.75, 0.305, 0.235), (0.92, 0.285, 0.220)]
    rings = []
    for k, (z, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + (0.018 * math.sin(a * 7.0 + k * 0.5) if k < 2 else 0.0)
            zz = z + (0.012 * math.sin(a * 5.0) if k == 0 else 0.0)
            pts.append((math.cos(a) * rx * m, math.sin(a) * ry * m, zz))
        rings.append(pts)
    objs.append(C.loft("kurta_tail", rings, "turmeric", cap_start=False, cap_end=False))
    trim_rings = []
    for z in (0.415, 0.485):
        pts = []
        for i in range(n):
            a = TAU * i / n
            zz = z + (0.012 * math.sin(a * 5.0) if z < 0.44 else 0.0)
            pts.append((math.cos(a) * 0.338, math.sin(a) * 0.258, zz))
        trim_rings.append(pts)
    objs.append(C.loft("kurta_hem", trim_rings, "indigo", cap_start=False, cap_end=False))
    # indigo sash + gold buckle
    add_sash(objs, info, mat="indigo", buckle="gold", z=0.92, r=0.30)
    # indigo vest: back panel, shoulder straps, front lapels with gold trim
    objs.append(C.box("vest_back", (0.48, 0.06, 0.36), (0, 0.155, 1.22), "indigo", bevel=0.03, bevel_segments=3))
    for side in (-1, 1):
        objs.append(C.box("vest_shoulder", (0.15, 0.30, 0.06), (side * 0.17, 0.0, 1.37), "indigo", bevel=0.025, bevel_segments=3))
        objs.append(C.box("vest_lapel", (0.14, 0.06, 0.22), (side * 0.19, -0.175, 1.28), "indigo", bevel=0.025, bevel_segments=3))
        objs.append(C.box("vest_trim", (0.03, 0.025, 0.22), (side * 0.13, -0.208, 1.28), "gold", bevel=0.008))
    # gold chain + pendant
    add_necklace(objs, info, mat="gold", beads=10, drop=0.17, radius=0.165, bead_r=0.025, pendant="gold")
    # big turban
    add_turban(objs, info, mat="indigo", band_mat="turmeric", gold_mat="gold", style="big", jewel=True)
    # gold ring on the right hand
    wr = info["wrist"][-1]
    ell(objs, "ring", (wr.x + 0.02, wr.y - 0.05, wr.z - 0.07), (0.020, 0.020, 0.012), "gold", segs=8, rings=5)
    return [C.join_objs(objs, "merchant")]


# ===========================================================================
# 5. old_woman: white saree, soft diagonal fold, veil, bun, walking stick
# ===========================================================================

def build_old_woman():
    objs = []
    hx, hy, hz = 0.0, -0.10, -0.035
    arm_pose = {
        -1: ((-0.235, -0.065, 1.27), (-0.335, -0.115, 1.05), (-0.36, -0.265, 1.02)),
        1: ((0.235, -0.065, 1.27), (0.295, -0.075, 1.05), (0.305, -0.105, 0.83)),
    }
    hand_pose = {
        -1: {"palm_normal": (0.85, -0.5, 0), "thumb": 1, "curl": 0.80},
        1: {"palm_normal": (-1, 0, 0), "thumb": -1, "curl": 0.35},
    }
    info = build_body(objs, skin="skin", lip="lip", hair="grey", torso_mat="limewash", arm_mat="limewash",
                      forearm_mat="skin", leg_mat="limewash", foot_mat="skin", sole_mat="wood", strap_mat="gold",
                      torso_scale=0.94, female=True, arm_radius=0.062, arm_pose=arm_pose, hand_pose=hand_pose,
                      head_shift=(hx, hy, hz), head_scale=(1.0, 0.97, 0.95), stoop=0.9,
                      hair_style="bun", bindi="round", smile=True, lip_scale=1.0, brow_thick=0.7,
                      earrings="gold")
    add_saree_skirt(objs, info, mat="white", border="indigo", hem_z=0.08, waist_z=0.98)
    add_bangles(objs, info, mat="gold", sides=(-1, 1), count=2)
    # --- soft diagonal saree pallu across the chest (curved, folded cloth, not a box) ---
    lean = info["lean"]
    s = info["torso_scale"]

    def torso_front(x, z, extra=0.0):
        """Approximate front surface of the leaned torso at world x, z."""
        zl = 0.88 + (z - 0.88) / max(0.2, math.cos(lean))
        t = max(0.0, min(1.0, (zl - 0.88) / 0.48))
        r = (0.20 + 0.06 * t) * s
        ry = (0.135 + 0.025 * t) * s
        if 1.10 <= zl <= 1.28:
            ry += 0.018
        xx = max(-0.95 * r, min(0.95 * r, x))
        yl = -ry * math.sqrt(max(0.0, 1.0 - (xx / r) ** 2)) - extra
        return lean_pt((x, yl, zl), lean)

    def pallu_center(t):
        x = -0.225 + 0.42 * t
        z = 0.925 + 0.44 * t + 0.02 * math.sin(t * math.pi)
        return torso_front(x, z, extra=0.040)

    def pallu_normal(t):
        return Vector((0.15 + 0.25 * t, -1.0, 0.10))

    add_draped_band(objs, "pallu_front", pallu_center, lambda t: 0.115 + 0.065 * t, pallu_normal, "white",
                    rows=5, fold_amp=0.018, fold_freq=2.5, border="indigo", border_w=0.050, n_cols=11)
    # over the left shoulder (front -> top -> back)
    def shoulder_center(t):
        a = t * math.pi
        return Vector((0.195 - 0.015 * t, -0.15 + 0.29 * t, 1.355 + 0.055 * math.sin(a)))
    add_draped_band(objs, "pallu_shoulder", shoulder_center, lambda t: 0.10,
                    lambda t: Vector((0.2, -math.cos(t * math.pi), 0.55 + 0.45 * math.sin(t * math.pi))),
                    "white", rows=4, fold_amp=0.012, border="indigo", border_w=0.035, n_cols=9)
    # back drape: narrower, tapered, folded cloth hugging the back
    def back_center(t):
        return Vector((0.17 - 0.025 * t, 0.13 + 0.025 * math.sin(t * math.pi), 1.31 - 0.58 * t))
    add_draped_band(objs, "pallu_back", back_center, lambda t: 0.095 + 0.020 * t, lambda t: Vector((0.1, 1.0, 0.0)),
                    "white", rows=5, fold_amp=0.016, fold_freq=2.0, border="indigo", border_w=0.035, n_cols=9)
    # --- white saree veil draped over the head and shoulders (front open, wavy hem) ---
    hc = info["head"]
    hxw, hyw, hzw = hc
    n = 20
    veil_specs = [
        (1.40, 0.205, 0.165, 0.075, 0.35),
        (1.50, 0.198, 0.165, 0.070, 0.45),
        (1.60, 0.188, 0.165, 0.065, 0.55),
        (1.67, 0.160, 0.150, 0.060, 0.75),
        (1.715, 0.100, 0.095, 0.055, 1.00),
    ]
    rings = []
    for k, (z, rx, ry, cy, pull) in enumerate(veil_specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + 0.030 * math.sin(a * 6.0 + k * 0.7)
            px = math.cos(a) * rx * m
            py = math.sin(a) * ry * m
            if py < 0:
                py *= pull
            zz = z + (0.018 * math.sin(a * 3.0 + 0.5) if k == 0 else 0.0)
            pts.append((hxw + px, hyw + cy + py, hzw + (zz - 1.56)))
        rings.append(pts)
    objs.append(C.loft("saree_veil", rings, "white", cap_start=False, cap_end=True))
    # grey hair bun peeking out behind the veil
    ell(objs, "hair_bun", (hxw, hyw + 0.245, hzw + 0.085), (0.075, 0.070, 0.070), "grey", segs=14, rings=8)
    objs.append(C.torus("bun_band", 0.060, 0.012, (hxw, hyw + 0.215, hzw + 0.085), "gold", major_segs=14, minor_segs=5,
                        rot=(math.pi / 2.0, 0, 0)))
    # --- walking stick in the right hand ---
    stick_bot = Vector((-0.385, -0.315, 0.0))
    stick_top = Vector((-0.36, -0.275, 1.12))
    objs.append(C.capsule("stick", stick_bot, stick_top, 0.034, 0.028, "wood", sides=12, cap_rings=3, body_rings=3))
    ell(objs, "stick_knob", (-0.357, -0.273, 1.15), (0.060, 0.060, 0.070), "wood", segs=14, rings=8)
    objs.append(C.torus("stick_band", 0.032, 0.010, (-0.362, -0.278, 1.05), "gold", major_segs=14, minor_segs=5))
    return [C.join_objs(objs, "old_woman")]


# ===========================================================================
# 6. minister: long coat, tall cap, proud stance
# ===========================================================================

def build_minister():
    objs = []
    arm_pose = {
        -1: ((-0.245, 0.0, 1.31), (-0.40, -0.02, 1.08), (-0.265, -0.06, 0.98)),
        1: ((0.245, 0.0, 1.31), (0.315, -0.06, 1.07), (0.345, -0.16, 0.92)),
    }
    hand_pose = {
        -1: {"palm_normal": (0.5, 0.85, 0), "thumb": 1, "curl": 0.55},
        1: {"palm_normal": (-0.5, -0.85, 0), "thumb": -1, "curl": 0.65},
    }
    info = build_body(objs, skin="skin_light", lip="terracotta_dark", hair="grey", brow_mat="grey",
                      torso_mat="indigo", arm_mat="indigo", leg_mat="limewash", foot_mat="wood", sole_mat="wood",
                      strap_mat="gold", torso_scale=1.0, arm_radius=0.072, arm_pose=arm_pose, hand_pose=hand_pose,
                      head_shift=(0.0, 0.015, 0.03), head_scale=(1.0, 1.0, 1.0), stoop=-0.35,
                      hair_style="none", moustache=1, moustache_mat="grey", smile=False, lip_scale=0.8,
                      brow_thick=1.2, foot_style="shoe")
    # long indigo coat to the ankles (z 0.14 - 1.36)
    s = info["torso_scale"]
    lean = info["lean"]
    n = 22
    specs = [(0.14, 0.315, 0.235), (0.30, 0.295, 0.220), (0.55, 0.265, 0.195), (0.80, 0.235, 0.170),
             (0.95, 0.215, 0.150), (1.10, 0.225, 0.155), (1.22, 0.245, 0.162), (1.31, 0.255, 0.152), (1.36, 0.175, 0.122)]
    rings = []
    for k, (z, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + (0.02 * math.sin(a * 7.0 + k * 0.5) if k < 4 else 0.0)
            zz = z + (0.012 * math.sin(a * 5.0) if k == 0 else 0.0)
            p = Vector((math.cos(a) * rx * m, math.sin(a) * ry * m, zz))
            pts.append(tuple(lean_pt(p, lean)))
        rings.append(pts)
    objs.append(C.loft("coat", rings, "indigo", cap_start=False, cap_end=True))
    # gold hem trim
    trim_rings = []
    for z in (0.135, 0.20):
        pts = []
        for i in range(n):
            a = TAU * i / n
            zz = z + (0.012 * math.sin(a * 5.0) if z < 0.16 else 0.0)
            p = Vector((math.cos(a) * 0.318, math.sin(a) * 0.238, zz))
            pts.append(tuple(lean_pt(p, lean)))
        trim_rings.append(pts)
    objs.append(C.loft("coat_hem", trim_rings, "gold", cap_start=False, cap_end=False))
    # front placket + gold buttons
    for k in range(6):
        z = 1.30 - k * 0.19
        ry = 0.160 if z > 1.15 else 0.150
        p = lean_pt((0, -ry - 0.015, z), lean)
        ell(objs, "coat_button", p, (0.020, 0.014, 0.020), "gold", segs=10, rings=6)
    p0 = lean_pt((0, -0.165, 1.34), lean)
    p1 = lean_pt((0, -0.155, 0.22), lean)
    objs.append(C.beam_box("coat_placket", p0, p1, 0.022, 0.050, "gold", bevel=0.006))
    # high collar + white inner collar
    c = lean_pt((0, 0.0, 1.37), lean)
    objs.append(C.torus("coat_collar", 0.115, 0.035, c, "gold", major_segs=18, minor_segs=6, scale=(1.0, 0.92, 1.0)))
    objs.append(C.torus("inner_collar", 0.095, 0.025, c + Vector((0, 0, 0.025)), "white", major_segs=18, minor_segs=6,
                        scale=(1.0, 0.92, 1.0)))
    # gold belt + buckle
    add_sash(objs, info, mat="gold", buckle="gold", z=0.95, r=0.218)
    # gold medallion on the chest
    add_necklace(objs, info, mat="gold", beads=11, drop=0.12, radius=0.13, bead_r=0.014, pendant="gold")
    # tall cap
    add_turban(objs, info, mat="indigo", band_mat="turmeric", gold_mat="gold", style="tall_cap")
    # rolled scroll in the left hand
    wr = info["wrist"][1]
    sc0 = Vector((wr.x - 0.02, wr.y - 0.10, wr.z - 0.16))
    sc1 = Vector((wr.x + 0.04, wr.y - 0.16, wr.z + 0.14))
    objs.append(C.capsule("scroll", sc0, sc1, 0.032, 0.032, "sack", sides=10, cap_rings=3, body_rings=2))
    objs.append(C.torus("scroll_tie", 0.034, 0.010, sc0.lerp(sc1, 0.5), "wood", major_segs=12, minor_segs=5,
                        rot=(math.acos(max(-1, min(1, (sc1 - sc0).normalized().z))), 0, 0)))
    return [C.join_objs(objs, "minister")]


# ===========================================================================
# 7. foreman: strong arms, headcloth, digging spade
# ===========================================================================

def build_foreman():
    objs = []
    arm_pose = {
        -1: ((-0.265, 0.0, 1.31), (-0.37, -0.08, 1.08), (-0.385, -0.23, 1.02)),
        1: ((0.265, 0.0, 1.31), (0.325, -0.01, 1.07), (0.335, -0.04, 0.84)),
    }
    hand_pose = {
        -1: {"palm_normal": (0.85, -0.5, 0), "thumb": 1, "curl": 0.80},
        1: {"palm_normal": (-1, 0, 0), "thumb": -1, "curl": 0.35},
    }
    info = build_body(objs, skin="skin_dark", lip="terracotta_dark", hair="hair", torso_mat="skin_dark",
                      arm_mat="skin_dark", leg_mat="skin_dark", foot_mat="skin_dark", sole_mat="wood",
                      torso_scale=1.08, arm_radius=0.094, arm_pose=arm_pose, hand_pose=hand_pose,
                      bare_chest=True, hair_style="none", moustache=1, smile=True, lip_scale=0.85,
                      brow_thick=1.2)
    add_dhoti(objs, info, mat="limewash", hem_z=0.28, trim="turmeric", pleats=True, waist_z=0.98, waist_band="sack_dark")
    add_turban(objs, info, mat="indigo", band_mat="turmeric", style="wrapped")
    # digging spade in the right hand
    blade_top = Vector((-0.405, -0.285, 0.36))
    handle_top = Vector((-0.375, -0.235, 1.42))
    objs.append(C.capsule("spade_handle", blade_top, handle_top, 0.032, 0.030, "wood_light", sides=12, cap_rings=3, body_rings=3))
    # D-grip
    objs.append(C.torus("spade_grip", 0.075, 0.020, (-0.372, -0.232, 1.45), "wood", major_segs=14, minor_segs=6,
                        rot=(math.pi / 2.0, 0, 0)))
    # iron blade: tapered, pointed
    blade = [(-0.405, -0.285, 0.36), (-0.405, -0.285, 0.02)]
    objs.append(C.tapered_box("spade_socket", 0.085, 0.085, 0.075, 0.075, 0.14, (-0.405, -0.285, 0.30), "iron"))
    # blade as a flattened prism (pentagon) facing -Y
    pts = [(-0.15, 0.0), (0.15, 0.0), (0.15, -0.26), (0.0, -0.38), (-0.15, -0.26)]
    v = [(-0.405 + x, -0.285 + y, 0.30 + z) for (x, y) in pts for z in (0.0, 0.045)]
    # build as a prism along Y? simpler: a tapered box + pointed tip
    objs.append(C.tapered_box("spade_blade", 0.30, 0.055, 0.24, 0.045, 0.28, (-0.405, -0.285, 0.02), "iron",
                              bevel=0.02, bevel_segments=3))
    objs.append(C.tapered_box("spade_tip", 0.24, 0.045, 0.05, 0.03, 0.12, (-0.405, -0.285, -0.10), "iron",
                              bevel=0.015, bevel_segments=3))
    return [C.join_objs(objs, "foreman")]


# ===========================================================================
# 8. builder: grey beard, measuring rod
# ===========================================================================

def build_builder():
    objs = []
    arm_pose = {
        -1: ((-0.245, 0.0, 1.31), (-0.33, -0.06, 1.08), (-0.365, -0.21, 1.03)),
        1: ((0.245, 0.0, 1.31), (0.30, -0.01, 1.07), (0.315, -0.04, 0.84)),
    }
    hand_pose = {
        -1: {"palm_normal": (0.85, -0.5, 0), "thumb": 1, "curl": 0.80},
        1: {"palm_normal": (-1, 0, 0), "thumb": -1, "curl": 0.35},
    }
    info = build_body(objs, skin="skin", lip="terracotta_dark", hair="grey", brow_mat="grey",
                      torso_mat="limewash", arm_mat="limewash", leg_mat="limewash", foot_mat="wood",
                      sole_mat="wood", strap_mat="wood", torso_scale=0.98, arm_radius=0.07,
                      arm_pose=arm_pose, hand_pose=hand_pose, stoop=0.15, hair_style="receding",
                      moustache=0, beard=True, beard_mat="grey", smile=False, lip_scale=0.8,
                      brow_thick=1.2, foot_style="shoe")
    add_kurta(objs, info, "limewash", trim="indigo", hem_z=0.52, hem_flare=0.035, buttons=4)
    add_sash(objs, info, mat="indigo", buckle="gold", z=0.95, r=0.212)
    # measuring rod in the right hand (1.65 m, with alternating bands)
    rod_bot = Vector((-0.385, -0.255, 0.0))
    rod_top = Vector((-0.36, -0.215, 1.66))
    objs.append(C.capsule("rod", rod_bot, rod_top, 0.028, 0.026, "wood_light", sides=12, cap_rings=3, body_rings=3))
    axis = (rod_top - rod_bot).normalized()
    for k in range(6):
        p = rod_bot.lerp(rod_top, 0.12 + k * 0.15)
        mat = "turmeric" if k % 2 == 0 else "wood"
        objs.append(C.torus("rod_band", 0.031, 0.010, p, mat, major_segs=14, minor_segs=5,
                            rot=(math.acos(max(-1, min(1, axis.z))), 0, 0)))
    ell(objs, "rod_cap", rod_top, (0.036, 0.036, 0.030), "iron", segs=10, rings=6)
    return [C.join_objs(objs, "builder")]


# ===========================================================================
# 9. old_man: thick round glasses, shawl
# ===========================================================================

def build_old_man():
    objs = []
    info = build_body(objs, skin="skin", lip="terracotta_dark", hair="grey", brow_mat="grey",
                      torso_mat="limewash", arm_mat="limewash", leg_mat="indigo", foot_mat="skin",
                      sole_mat="wood", strap_mat="sack_dark", torso_scale=0.95, arm_radius=0.066,
                      stoop=0.45, head_shift=(0.0, -0.035, -0.015), head_scale=(1.0, 1.0, 0.98),
                      hair_style="receding", moustache=0, smile=True, lip_scale=0.85,
                      brow_thick=1.0, glasses=True, glasses_mat="gold")
    add_kurta(objs, info, "limewash", trim="indigo", hem_z=0.50, hem_flare=0.035, buttons=4)
    add_shawl(objs, info, mat="turmeric", stripe="terracotta", fringe="gold")
    # simple wooden walking staff in the right hand? keep hands free; add a small cloth bag at the waist
    return [C.join_objs(objs, "old_man")]


# ===========================================================================
# 10. worker: simple digger with pickaxe
# ===========================================================================

def build_worker():
    objs = []
    arm_pose = {
        -1: ((-0.255, 0.0, 1.30), (-0.34, -0.10, 1.08), (-0.30, -0.20, 1.12)),
        1: ((0.255, 0.0, 1.30), (0.315, -0.01, 1.07), (0.325, -0.04, 0.84)),
    }
    hand_pose = {
        -1: {"palm_normal": (0.6, -0.8, 0), "thumb": 1, "curl": 0.75},
        1: {"palm_normal": (-1, 0, 0), "thumb": -1, "curl": 0.35},
    }
    info = build_body(objs, skin="skin_dark", lip="terracotta_dark", hair="hair", torso_mat="skin_dark",
                      arm_mat="skin_dark", leg_mat="skin_dark", foot_mat="skin_dark", sole_mat="wood",
                      torso_scale=1.02, arm_radius=0.085, arm_pose=arm_pose, hand_pose=hand_pose,
                      stoop=0.10, bare_chest=True, hair_style="none", moustache=1, smile=True,
                      lip_scale=0.85, brow_thick=1.1)
    add_dhoti(objs, info, mat="limewash", hem_z=0.32, trim="turmeric", pleats=True, waist_z=0.98, waist_band="sack_dark")
    add_turban(objs, info, mat="limewash", band_mat="turmeric", style="wrap_simple")
    # pickaxe resting on the right shoulder (shifted outward so the handle is visible)
    handle_bot = Vector((-0.34, -0.22, 0.94))
    handle_top = Vector((-0.26, 0.12, 1.70))
    objs.append(C.capsule("pick_handle", handle_bot, handle_top, 0.030, 0.028, "wood_light", sides=10, cap_rings=2, body_rings=2))
    # double-pointed iron head at the top
    head_l = Vector((-0.52, 0.12, 1.64))
    head_r = Vector((-0.02, 0.12, 1.74))
    objs.append(C.capsule("pick_head", head_l, head_r, 0.020, 0.020, "iron", sides=8, cap_rings=2, body_rings=2))
    ell(objs, "pick_eye", handle_top, (0.055, 0.050, 0.050), "iron", segs=10, rings=6)
    return [C.join_objs(objs, "worker")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("hero", build_hero),
    ("farmer", build_farmer),
    ("merchant", build_merchant),
    ("old_woman", build_old_woman),
    ("minister", build_minister),
    ("clerk", build_clerk),
    ("foreman", build_foreman),
    ("builder", build_builder),
    ("old_man", build_old_man),
    ("worker", build_worker),
]

LIMITS = {name: 12000 for name, _ in MODELS}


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
        path = C.export_glb(name, roots, vc_variation=0.09, vc_tint=0.02)
        print("MODEL %-12s tris=%5d limit=%s  size=%.2f x %.2f x %.2f  -> %s" % (
            name, tris, LIMITS.get(name), hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], path))
        if render:
            C.render_previews(name, roots, ground="earth")
    return stats


def build_library_blend():
    C.reset_scene()
    for idx, (name, builder) in enumerate(MODELS):
        roots = builder()
        for r in roots:
            r.location = ((idx - 4.5) * 1.25, 0.0, 0.0)
    C._plane_obj("LibraryGround", 60, 60, (0, 0, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 15.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 40.0
    cam.location = (0.579 * D, -0.579 * D, 1.1 + 0.574 * D)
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
