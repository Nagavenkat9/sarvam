"""Build the high-detail Level 2 nature and cart models: banyan, palm, banana, cart_bullock.

Run:  blender --background --factory-startup --python blender/scripts/build_nature.py
      (optional) -- --only banyan,palm

Same names, footprints, origins, facing and colours as before.
Smooth shading, bevels, vertex colours. Tree limit 12,000, cart limit 2,500.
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

def curved_tube(objs, name, pts, radii, mat, sides=6, cap_start=True, cap_end=True):
    """Loft a tapered tube along a 3D polyline."""
    pts = [Vector(p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        if i == 0:
            tang = (pts[1] - p).normalized()
        elif i == len(pts) - 1:
            tang = (p - pts[i - 1]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        ref = Vector((0, 0, 1)) if abs(tang.z) < 0.95 else Vector((1, 0, 0))
        x_axis = tang.cross(ref).normalized()
        z_axis = x_axis.cross(tang).normalized()
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            q = p + x_axis * (math.cos(a) * r) + z_axis * (math.sin(a) * r)
            ring.append(tuple(q))
        rings.append(ring)
    objs.append(C.loft(name, rings, mat, cap_start=cap_start, cap_end=cap_end))


def leaf_card(objs, name, base, tip, width, mat, normal_hint=(0, 0, 1), fold=0.03):
    """Pointed leaf card (4 tris, double-sided) with a slight centre fold."""
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    L = axis.length
    if L < 1e-5:
        return
    axis.normalize()
    n = Vector(normal_hint)
    n = n - axis * n.dot(axis)
    if n.length < 1e-5:
        n = Vector((0, 0, 1))
    n.normalize()
    side = axis.cross(n).normalized()
    mid = base + axis * (L * 0.45)
    ridge = mid + n * fold
    v = [tuple(base), tuple(mid + side * width / 2.0), tuple(tip), tuple(mid - side * width / 2.0), tuple(ridge)]
    f = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
    objs.append(C.make_obj(name, v, f, mat, recalc=False, flat=True))


def hnoise(i, seed=0.0):
    h = math.sin((i + 1) * 12.9898 + seed * 7.13) * 43758.5453
    return h - math.floor(h)


# ===========================================================================
# 1. banyan: twisted trunk, many hanging roots, leaf clusters, stone platform
# ===========================================================================

def build_banyan():
    objs = []
    # --- octagonal stone platform (two tiers + step) ---
    objs.append(C.cyl("platform_low", 1.95, 1.95, 0.26, (0, 0, 0), "stone_dark", sides=8, phase=math.pi / 8.0, bevel=0.03))
    objs.append(C.cyl("platform_high", 1.62, 1.62, 0.16, (0, 0, 0.26), "stone", sides=8, phase=math.pi / 8.0, bevel=0.03))
    objs.append(C.box("platform_step", (0.90, 0.36, 0.14), (0, -1.98, 0.07), "stone_dark", bevel=0.025))
    # carved rim blocks around the lower tier
    for k in range(8):
        a = k * TAU / 8.0 + math.pi / 8.0
        px, py = math.cos(a) * 1.90, math.sin(a) * 1.90
        objs.append(C.box("platform_block", (0.34, 0.20, 0.10), (px, py, 0.30), "stone", rot=(0, 0, a + math.pi / 2.0), bevel=0.02))
    # --- twisted, fluted trunk (loft with spiralling ridges) ---
    n = 16
    trunk_rings = []
    zs = [0.42, 0.70, 1.00, 1.35, 1.75, 2.15, 2.55, 2.95, 3.30, 3.60]
    rs = [0.98, 0.90, 0.84, 0.78, 0.72, 0.66, 0.60, 0.54, 0.48, 0.42]
    for k, (z, r) in enumerate(zip(zs, rs)):
        cx = 0.14 * math.sin(z * 1.55 + 0.3)
        cy = 0.11 * math.cos(z * 1.25)
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + 0.075 * math.sin(a * 5.0 + z * 2.3) + 0.035 * math.sin(a * 3.0 - z * 1.6)
            pts.append((cx + math.cos(a) * r * m, cy + math.sin(a) * r * m, z))
        trunk_rings.append(pts)
    objs.append(C.loft("trunk", trunk_rings, "wood_light", cap_start=True, cap_end=True))
    # --- buttress roots (curved, flared) ---
    for k in range(7):
        a = k * TAU / 7.0 + 0.25
        ca, sa = math.cos(a), math.sin(a)
        p0 = (ca * 0.45, sa * 0.45, 1.25)
        p1 = (ca * 0.95, sa * 0.95, 0.80)
        p2 = (ca * 1.42, sa * 1.42, 0.42)
        curved_tube(objs, "buttress", [p0, p1, p2], [0.22, 0.28, 0.34], "wood_light", sides=8)
        # small secondary root
        a2 = a + 0.35
        curved_tube(objs, "rootlet", [(math.cos(a2) * 0.55, math.sin(a2) * 0.55, 1.0),
                                      (math.cos(a2) * 1.05, math.sin(a2) * 1.05, 0.62),
                                      (math.cos(a2) * 1.35, math.sin(a2) * 1.35, 0.42)], [0.10, 0.13, 0.16], "wood_light", sides=6)
    # --- main branches spreading into the crown ---
    branch_ends = [(2.3, 1.6, 4.35), (-2.3, 1.6, 4.35), (2.3, -1.6, 4.35), (-2.3, -1.6, 4.35),
                   (2.7, 0.0, 4.25), (-2.7, 0.0, 4.25), (0.2, 0.2, 4.75)]
    for (ex, ey, ez) in branch_ends:
        p0 = (0.10 * math.sin(3.4 * 1.55), 0.08, 3.25)
        p1 = (ex * 0.50, ey * 0.50, 3.85 + (ez - 4.3) * 0.3)
        p2 = (ex, ey, ez)
        curved_tube(objs, "branch", [p0, p1, p2], [0.30, 0.22, 0.13], "wood_light", sides=8)
        # secondary twigs
        for j in (-1, 1):
            q0 = Vector(p1).lerp(Vector(p2), 0.45)
            q1 = Vector((ex * 0.85 + j * 0.55, ey * 0.85 + j * 0.35, ez + 0.35))
            curved_tube(objs, "twig", [tuple(q0), tuple(q1)], [0.10, 0.05], "wood_light", sides=6)
    # --- wide lumpy crown: overlapping smooth leaf clusters + leaf cards ---
    clusters = [
        ((0.0, 0.0, 4.55), (2.25, 2.15, 1.05), "leaf"),
        ((-1.95, -1.55, 4.20), (1.45, 1.40, 0.88), "leaf"),
        ((1.95, -1.55, 4.25), (1.45, 1.40, 0.92), "leaf_light"),
        ((-1.85, 1.65, 4.35), (1.50, 1.40, 0.92), "leaf_dark"),
        ((1.85, 1.65, 4.30), (1.50, 1.40, 0.92), "leaf_dark"),
        ((-2.30, 0.0, 4.35), (1.30, 1.50, 0.86), "leaf_dark"),
        ((2.30, 0.0, 4.40), (1.30, 1.50, 0.86), "leaf"),
        ((0.35, -0.25, 5.15), (1.75, 1.65, 0.58), "leaf_light"),
        ((-0.95, 0.65, 5.10), (1.35, 1.35, 0.52), "leaf"),
        ((1.05, 0.85, 5.05), (1.25, 1.25, 0.50), "leaf_light"),
        ((-0.65, -1.75, 4.85), (1.20, 1.15, 0.55), "leaf"),
        ((0.85, -1.70, 4.80), (1.15, 1.10, 0.52), "leaf_dark"),
        ((-2.55, -0.85, 4.10), (1.05, 1.15, 0.70), "leaf"),
        ((2.55, 0.85, 4.15), (1.05, 1.15, 0.70), "leaf_dark"),
    ]
    for k, (loc, sc, mat) in enumerate(clusters):
        objs.append(C.uvsphere("crown", 1.0, loc, mat, segs=10, rings=6, scale=sc,
                               rot=(0.2 * math.sin(k * 1.7), 0.2 * math.cos(k * 1.3), k * 0.7)))
    # leaf cards scattered over the crown surface (leafy silhouette)
    for k in range(620):
        h1, h2, h3 = hnoise(k, 1.0), hnoise(k, 2.0), hnoise(k, 3.0)
        loc, sc, mat = clusters[k % len(clusters)]
        theta = h1 * TAU
        phi = 0.18 + h2 * 1.35
        d = Vector((math.cos(theta) * math.sin(phi), math.sin(theta) * math.sin(phi), math.cos(phi)))
        p = Vector(loc) + Vector((d.x * sc[0], d.y * sc[1], d.z * sc[2])) * 0.96
        outward = Vector((d.x / sc[0], d.y / sc[1], d.z / sc[2])).normalized()
        L = 0.42 + 0.28 * h3
        tip = p + (outward * 0.45 + Vector((0, 0, -0.60 - 0.25 * h1))).normalized() * L
        lm = ("leaf", "leaf_light", "leaf_dark")[(k + int(h1 * 3)) % 3]
        leaf_card(objs, "banyan_leaf", p, tip, 0.26 + 0.12 * h2, lm, normal_hint=tuple(outward), fold=0.04)
    # --- many hanging roots (curved tapered tubes) ---
    roots = [
        (-1.60, -1.20, 3.85, 0.42, 0.085), (-2.20, -0.40, 3.95, 1.55, 0.065), (-1.20, -2.00, 3.75, 0.42, 0.075),
        (1.50, -1.50, 3.85, 0.42, 0.080), (2.30, -0.50, 3.95, 1.75, 0.060), (1.00, -2.20, 3.75, 1.05, 0.055),
        (-0.40, -2.30, 3.75, 1.95, 0.060), (0.50, 2.20, 3.85, 0.42, 0.070), (-2.00, 1.20, 3.85, 1.25, 0.060),
        (2.00, 1.30, 3.85, 0.42, 0.075), (0.20, -1.50, 3.65, 2.25, 0.050), (-0.90, 1.90, 3.75, 0.95, 0.055),
        (-2.45, -0.95, 3.85, 0.42, 0.070), (2.55, -0.90, 3.85, 1.20, 0.055), (-0.55, -0.60, 3.55, 0.42, 0.060),
        (0.75, -0.45, 3.55, 0.42, 0.065), (-1.85, -1.75, 3.70, 0.42, 0.060), (1.85, -1.80, 3.70, 0.42, 0.060),
        (-0.20, 0.85, 3.55, 0.42, 0.060), (0.95, 0.95, 3.60, 1.40, 0.050), (-1.10, 0.35, 3.60, 0.42, 0.055),
        (1.35, 0.25, 3.60, 0.42, 0.060), (-2.65, 0.45, 3.80, 1.85, 0.050), (2.65, 0.45, 3.80, 0.42, 0.055),
        (-0.75, -2.55, 3.70, 1.45, 0.050), (0.35, -2.55, 3.70, 0.42, 0.055), (-1.45, 2.20, 3.80, 1.70, 0.050),
        (1.45, 2.20, 3.80, 0.42, 0.055), (-2.10, -1.95, 3.80, 1.10, 0.045), (2.10, -1.95, 3.80, 0.42, 0.050),
        (-0.30, -1.05, 3.50, 2.55, 0.040), (0.55, -1.10, 3.50, 2.35, 0.040), (-1.55, -0.65, 3.55, 2.10, 0.040),
        (1.60, -0.70, 3.55, 1.95, 0.040), (-0.95, -1.65, 3.60, 1.70, 0.040), (1.05, -1.70, 3.60, 1.55, 0.040),
        (-2.35, 0.95, 3.85, 0.42, 0.050), (2.35, 1.00, 3.85, 1.65, 0.045), (0.05, 1.55, 3.65, 0.42, 0.050),
        (-1.25, 1.55, 3.70, 0.42, 0.045), (1.25, 1.60, 3.70, 0.42, 0.045), (-0.55, 2.55, 3.75, 1.35, 0.045),
        (0.65, 2.55, 3.75, 0.42, 0.045),
    ]
    for k, (x, y, z0, z1, r) in enumerate(roots):
        sway = 0.08 * math.sin(k * 1.7)
        p0 = (x, y, z0)
        p1 = (x + sway, y - sway * 0.6, (z0 + z1) * 0.5)
        p2 = (x + sway * 0.4, y - sway * 0.2, z1)
        curved_tube(objs, "hang_root", [p0, p1, p2], [r * 1.15, r, r * 0.65], "sack", sides=5)
    # --- small offering pot + tulsi on the platform ---
    C.add_tulsi(objs, (0.62, -1.30, 0.42), scale=0.55, pedestal=False)
    return [C.join_objs(objs, "banyan")]


# ===========================================================================
# 2. palm: curved ringed trunk, split fronds, visible coconuts
# ===========================================================================

def build_palm():
    objs = []
    # --- curved ringed trunk (loft with alternating ring ridges) ---
    n = 10
    rings = []
    zs = [0.0, 0.25, 0.55, 0.90, 1.30, 1.75, 2.20, 2.65, 3.10, 3.55, 4.00, 4.45, 4.85]
    for k, z in enumerate(zs):
        t = z / 4.85
        cx = 0.34 * t * t + 0.06 * math.sin(t * 3.0)
        cy = 0.10 * t * t
        r = 0.30 - 0.15 * t
        if k == 0:
            r = 0.36
        elif k % 2 == 1:
            r *= 1.07
        else:
            r *= 0.96
        rings.append(C.ellipse_ring(cx, cy, z, r, r, n=n))
    objs.append(C.loft("trunk", rings, "wood_light", cap_start=True, cap_end=True))
    top = Vector((0.34 + 0.06 * math.sin(3.0), 0.10, 4.85))
    # crown knob
    objs.append(C.uvsphere("crown_knob", 0.24, tuple(top + Vector((0, 0, 0.02))), "sack_dark", segs=12, rings=7, scale=(1.0, 1.0, 0.85)))
    # --- 11 full split fronds: curved rachis + overlapping leaflets ---
    n_fronds = 11
    for f in range(n_fronds):
        ang = f * TAU / n_fronds + 0.22
        ca, sa = math.cos(ang), math.sin(ang)
        zs = 0.86 + 0.26 * hnoise(f, 4.0)
        # rachis nodes: rise then arch and droop
        nodes = [(0.10, 0.05 * zs), (0.72, 0.70 * zs), (1.48, 0.92 * zs), (2.20, 0.60 * zs), (2.82, 0.02 * zs)]
        pts = [top + Vector((ca * r, sa * r, z)) for (r, z) in nodes]
        curved_tube(objs, "rachis", pts, [0.060, 0.050, 0.040, 0.028, 0.012], "leaf_dark" if f % 2 else "wood_light", sides=5)
        # leaflets along both sides (full, overlapping)
        n_pairs = 12
        for j in range(n_pairs):
            t = 0.12 + 0.84 * j / (n_pairs - 1.0)
            idx = min(len(nodes) - 2, int(t * (len(nodes) - 1)))
            lt = t * (len(nodes) - 1) - idx
            r0 = nodes[idx][0] + (nodes[idx + 1][0] - nodes[idx][0]) * lt
            z0 = nodes[idx][1] + (nodes[idx + 1][1] - nodes[idx][1]) * lt
            base = top + Vector((ca * r0, sa * r0, z0))
            tang = (pts[idx + 1] - pts[idx]).normalized()
            side = Vector((-sa, ca, 0.0))
            L = (0.95 - 0.38 * t) * (0.92 + 0.16 * hnoise(f * 13 + j, 1.0))
            for sgn in (-1, 1):
                tip = base + side * (sgn * L) + tang * (L * 0.28) + Vector((0, 0, -0.26 * L))
                lm = ("leaf", "leaf_light", "leaf", "leaf_dark")[(f + j + (0 if sgn > 0 else 1)) % 4]
                leaf_card(objs, "leaflet", base, tip, 0.22, lm, normal_hint=(0, 0, 1), fold=0.035)
        # tip leaflet
        tip = pts[-1] + Vector((ca * 0.34, sa * 0.34, -0.26))
        leaf_card(objs, "leaflet_tip", pts[-1], tip, 0.18, "leaf", normal_hint=(0, 0, 1), fold=0.02)
    # two dry hanging fronds under the crown
    for f, ang in enumerate((0.8, 3.6)):
        ca, sa = math.cos(ang), math.sin(ang)
        pts = [top + Vector((ca * 0.12, sa * 0.12, -0.05)), top + Vector((ca * 0.55, sa * 0.55, -0.55)),
               top + Vector((ca * 0.85, sa * 0.85, -1.25))]
        curved_tube(objs, "dry_rachis", pts, [0.045, 0.035, 0.015], "sack_dark", sides=5)
        for j in range(5):
            t = 0.2 + 0.65 * j / 4.0
            base = pts[0].lerp(pts[2], t)
            side = Vector((-sa, ca, 0.0))
            for sgn in (-1, 1):
                tip = base + side * (sgn * 0.42) + Vector((0, 0, -0.30))
                leaf_card(objs, "dry_leaflet", base, tip, 0.14, "sack_dark", normal_hint=(0, 0, 1), fold=0.02)
    # --- visible coconuts under the crown ---
    cocos = [(0.30, -0.18, 4.52, "sack_dark"), (0.05, 0.20, 4.48, "leaf_dark"), (0.52, 0.16, 4.50, "sack_dark"),
             (0.22, 0.42, 4.46, "leaf_dark"), (0.62, -0.08, 4.44, "sack_dark"), (-0.08, -0.02, 4.42, "sack_dark")]
    for (dx, dy, dz, mat) in cocos:
        objs.append(C.uvsphere("coconut", 0.17, (top.x + dx, top.y + dy, dz), mat, segs=12, rings=7, scale=(1.0, 1.0, 1.05)))
    return [C.join_objs(objs, "palm")]


# ===========================================================================
# 3. banana: layered stems, torn leaves, fruit bunch
# ===========================================================================

def _banana_leaf(objs, base, ang, nodes, widths, mat, torn=True, seed=0.0):
    """Broad banana leaf with a curved spine and torn/split lamina panels."""
    ca, sa = math.cos(ang), math.sin(ang)
    side = Vector((-sa, ca, 0.0))
    bx, by, bz = base
    spine = [Vector((bx + ca * r, by + sa * r, bz + z)) for (r, z) in nodes]
    curved_tube(objs, "banana_spine", spine, [0.035, 0.028, 0.022, 0.016, 0.008], "leaf_dark", sides=5)
    n_seg = len(nodes) - 1
    for i in range(n_seg):
        p0, p1 = spine[i], spine[i + 1]
        w0, w1 = widths[i], widths[i + 1]
        for sgn in (-1, 1):
            # split each side into 2 panels with a torn notch between them
            for part in range(2):
                t0 = part * 0.5 + (0.06 if part == 1 else 0.0)
                t1 = (part + 1) * 0.5 - (0.06 if part == 0 else 0.0)
                if torn and hnoise(seed + i * 7 + part * 3 + (0 if sgn > 0 else 1), 2.0) < 0.18:
                    continue
                a = p0.lerp(p1, t0)
                b = p0.lerp(p1, t1)
                wa = (w0 + (w1 - w0) * t0) * (0.92 + 0.12 * hnoise(seed + i + part, 3.0))
                wb = (w0 + (w1 - w0) * t1) * (0.92 + 0.12 * hnoise(seed + i + part + 1, 3.0))
                droop_a = -0.24 * wa
                droop_b = -0.24 * wb
                v = [tuple(a), tuple(a + side * (sgn * wa) + Vector((0, 0, droop_a))),
                     tuple(b + side * (sgn * wb) + Vector((0, 0, droop_b))), tuple(b)]
                objs.append(C.make_obj("banana_lamina", v, [(0, 1, 2, 3)], mat, recalc=False, flat=True))


def build_banana():
    objs = []
    # --- main pseudostem (layered sheaths) + pup stem ---
    for k, (ox, oy, h, r0, r1, mat) in enumerate(((0.0, 0.0, 1.35, 0.20, 0.11, "leaf_dark"),
                                                   (0.03, -0.02, 1.15, 0.17, 0.10, "leaf"),
                                                   (0.36, 0.16, 0.95, 0.13, 0.08, "leaf_dark"))):
        rings = []
        for t in (0.0, 0.25, 0.55, 0.80, 1.0):
            rr = r0 + (r1 - r0) * t
            if t == 0.0:
                rr *= 1.15
            rings.append(C.ellipse_ring(ox + 0.03 * math.sin(t * 3.0 + k), oy, h * t, rr, rr, n=10))
        objs.append(C.loft("stem", rings, mat, cap_start=True, cap_end=True))
    # --- main leaves (7) + pup leaves (3), torn lamina ---
    nodes = [(0.08, 0.02), (0.55, 0.62), (1.05, 0.95), (1.55, 0.90), (1.98, 0.52)]
    widths = [0.10, 0.40, 0.52, 0.42, 0.0]
    for i in range(7):
        ang = i * TAU / 7.0 + 0.35
        mat = ("leaf_light", "leaf", "leaf_light", "leaf", "leaf_light", "leaf", "leaf")[i]
        _banana_leaf(objs, (0.0, 0.0, 1.25), ang, nodes, widths, mat, torn=True, seed=i * 3.0)
    nodes2 = [(0.06, 0.02), (0.40, 0.48), (0.78, 0.70), (1.14, 0.62), (1.42, 0.34)]
    widths2 = [0.08, 0.32, 0.42, 0.32, 0.0]
    for i in range(3):
        ang = i * TAU / 3.0 + 1.1
        _banana_leaf(objs, (0.36, 0.16, 0.88), ang, nodes2, widths2, "leaf_light" if i % 2 == 0 else "leaf",
                     torn=True, seed=20.0 + i * 2.0)
    # --- fruit bunch: stalk + 4 hands of curved bananas + bud (hanging in front of the stem) ---
    stalk_top = Vector((0.10, -0.10, 1.28))
    stalk_bot = Vector((0.20, -0.30, 0.98))
    curved_tube(objs, "bunch_stalk", [stalk_top, (0.15, -0.20, 1.12), stalk_bot], [0.045, 0.040, 0.035], "leaf_dark", sides=6)
    for hand in range(4):
        hz = 1.10 - hand * 0.085
        for b in range(5):
            a = b * TAU / 5.0 + hand * 0.5
            ca, sa = math.cos(a), math.sin(a)
            p0 = Vector((0.18 + ca * 0.05, -0.28 + sa * 0.05, hz))
            p1 = p0 + Vector((ca * 0.14, sa * 0.14, -0.04))
            p2 = p1 + Vector((ca * 0.06, sa * 0.06, -0.17))
            mat = "turmeric" if hand < 2 else ("gold" if hand == 2 else "leaf_light")
            curved_tube(objs, "banana", [p0, p1, p2], [0.032, 0.038, 0.024], mat, sides=6)
    # flower bud hanging below the bunch
    bud_top = Vector((0.20, -0.30, 0.80))
    bud_bot = Vector((0.21, -0.31, 0.54))
    curved_tube(objs, "banana_bud", [bud_top, (0.205, -0.305, 0.67), bud_bot], [0.055, 0.078, 0.015], "terracotta_dark", sides=8)
    return [C.join_objs(objs, "banana")]


# ===========================================================================
# 4. cart_bullock: iron-rimmed spoked wheels, rope ties, grain spilling from sacks
# ===========================================================================

def _cart_sack(objs, loc, s=1.0, rot_z=0.0, open_top=False, spill=False):
    x, y, z = loc
    n = 10
    specs = [(0.0, 0.27, 0.23), (0.12, 0.33, 0.28), (0.28, 0.35, 0.30), (0.44, 0.30, 0.26),
             (0.56, 0.20, 0.17), (0.64, 0.125, 0.11)]
    rings = []
    for k, (zz, rx, ry) in enumerate(specs):
        pts = []
        for i in range(n):
            a = TAU * i / n
            m = 1.0 + (0.025 * math.sin(a * 5.0 + k * 0.8) if 1 <= k <= 3 else 0.0)
            px, py = math.cos(a) * rx * s * m, math.sin(a) * ry * s * m
            px, py = px * math.cos(rot_z) - py * math.sin(rot_z), px * math.sin(rot_z) + py * math.cos(rot_z)
            pts.append((x + px, y + py, z + zz * s))
        rings.append(pts)
    objs.append(C.loft("sack_body", rings, "sack", cap_start=True, cap_end=True))
    objs.append(C.torus("sack_tie", 0.135 * s, 0.026 * s, (x, y, z + 0.64 * s), "sack_dark", major_segs=6, minor_segs=4))
    if open_top or spill:
        objs.append(C.uvsphere("grain_mound", 0.16 * s, (x, y, z + 0.65 * s), "turmeric", segs=8, rings=5, scale=(1.0, 1.0, 0.55)))
        objs.append(C.uvsphere("grain_top", 0.09 * s, (x, y, z + 0.71 * s), "gold", segs=6, rings=4, scale=(1.0, 1.0, 0.6)))
    else:
        objs.append(C.uvsphere("sack_knot", 0.07 * s, (x, y, z + 0.72 * s), "sack_dark", segs=6, rings=4, scale=(1.2, 1.0, 0.85)))
    if spill:
        for k in range(2):
            t = (k + 0.5) / 2.0
            objs.append(C.uvsphere("grain_spill", 0.06 * s, (x + 0.03 * math.sin(t * 4.0), y - (0.30 + 0.12 * t) * s,
                                                             z + (0.60 - 0.60 * t) * s), "turmeric" if k % 2 == 0 else "gold",
                                   segs=6, rings=4, scale=(1.2, 0.8, 0.8)))
        objs.append(C.uvsphere("grain_pool", 0.22 * s, (x, y - 0.42 * s, z + 0.035 * s), "turmeric", segs=6, rings=4,
                               scale=(1.15, 0.85, 0.22)))


def build_cart_bullock():
    objs = []
    # --- big spoked wheels with iron tyres, hubs and caps ---
    for sx in (-1, 1):
        wx = sx * 0.84
        # wooden rim + dark iron tyre
        objs.append(C.ring("wheel_rim", 0.52, 0.64, 0.16, (wx, 0, 0.64), "wood_mid", segs=10, rot=(0, math.pi / 2.0, 0)))
        objs.append(C.ring("wheel_tyre", 0.64, 0.675, 0.18, (wx, 0, 0.64), "iron", segs=10, rot=(0, math.pi / 2.0, 0)))
        # 8 spokes
        for k in range(8):
            a = k * TAU / 8.0
            p0 = (wx, 0.10 * math.cos(a), 0.64 + 0.10 * math.sin(a))
            p1 = (wx, 0.53 * math.cos(a), 0.64 + 0.53 * math.sin(a))
            objs.append(C.beam_box("spoke", p0, p1, 0.075, 0.075, "wood_light", up=(1, 0, 0), bevel=0.0))
        # hub + cap
        objs.append(C.cyl("hub", 0.14, 0.14, 0.26, (wx - sx * 0.13, 0, 0.64), "wood", sides=8, rot=(0, math.pi / 2.0, 0), bevel=0.0))
        objs.append(C.uvsphere("hub_cap", 0.085, (wx + sx * 0.14, 0, 0.64), "turmeric", segs=8, rings=5, scale=(0.6, 1.0, 1.0)))
    # --- axle ---
    objs.append(C.beam_cyl("axle", (-0.95, 0, 0.64), (0.95, 0, 0.64), 0.07, 0.07, "wood", sides=8))
    # --- wooden bed: planks + side rails + end boards ---
    for k in range(4):
        py = -0.41 + k * 0.273
        objs.append(C.box("bed_plank", (1.50, 0.255, 0.10), (0, py, 0.86), "wood_light" if k % 2 == 0 else "wood_mid", bevel=0.012))
    for sx in (-1, 1):
        objs.append(C.box("side_rail", (0.08, 1.10, 0.24), (sx * 0.71, 0, 1.05), "wood", bevel=0.015))
    for sy in (-1, 1):
        objs.append(C.box("end_board", (1.42, 0.08, 0.16), (0, sy * 0.51, 1.01), "wood", bevel=0.015))
    # --- shafts + yoke + rope ties ---
    for sx in (-1, 1):
        objs.append(C.beam_cyl("shaft", (sx * 0.42, -0.52, 0.86), (sx * 0.42, -1.95, 0.74), 0.045, 0.040, "wood", sides=8))
        # rope tie around the shaft near the bed
        objs.append(C.torus("shaft_rope", 0.060, 0.022, (sx * 0.42, -0.70, 0.84), "sack", major_segs=8, minor_segs=4,
                            rot=(math.pi / 2.0, 0, 0)))
    objs.append(C.beam_cyl("yoke", (-0.60, -1.90, 0.74), (0.60, -1.90, 0.74), 0.050, 0.050, "wood", sides=8))
    for sx in (-1, 1):
        objs.append(C.torus("yoke_rope", 0.065, 0.024, (sx * 0.42, -1.90, 0.74), "sack", major_segs=8, minor_segs=4,
                            rot=(0, math.pi / 2.0, 0)))
    objs.append(C.torus("yoke_loop", 0.11, 0.028, (0.0, -1.90, 0.59), "sack", major_segs=8, minor_segs=4,
                        rot=(math.pi / 2.0, 0, 0)))
    # --- sacks on the bed: two bottom, one top open with grain spilling ---
    _cart_sack(objs, (-0.33, 0.02, 0.91), s=0.72, rot_z=0.12)
    _cart_sack(objs, (0.33, 0.02, 0.91), s=0.72, rot_z=-0.10)
    _cart_sack(objs, (0.0, 0.0, 1.27), s=0.66, rot_z=0.30, open_top=True, spill=True)
    return [C.join_objs(objs, "cart_bullock")]


# ===========================================================================
# Registry + main
# ===========================================================================

MODELS = [
    ("banyan", build_banyan, "earth"),
    ("palm", build_palm, "earth"),
    ("banana", build_banana, "earth"),
    ("cart_bullock", build_cart_bullock, "earth"),
]

LIMITS = {"banyan": 12000, "palm": 12000, "banana": 12000, "cart_bullock": 2500}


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
        path = C.export_glb(name, roots, vc_variation=0.12, vc_tint=0.03)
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
            r.location = ((idx - 1.5) * 8.0, 0.0, 0.0)
    C._plane_obj("LibraryGround", 100, 100, (0, 0, -0.02), C._preview_mat("_lib_ground", C.PREVIEW_GROUND))
    C._sun("LibrarySun", 3.2, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35)))
    C._sun("LibraryFill", 0.8, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False)
    cam_data = bpy.data.cameras.new("LibraryCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 32.0
    cam = bpy.data.objects.new("LibraryCamera", cam_data)
    D = 50.0
    cam.location = (0.579 * D, -0.579 * D, 2.0 + 0.574 * D)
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
    C.save_blend(os.path.join(C.BLENDER_DIR, "nature.blend"))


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
    stats_path = os.path.join(C.BLENDER_DIR, "stats_nature.json")
    old = {}
    if only and os.path.exists(stats_path):
        with open(stats_path, "r", encoding="utf-8") as fh:
            old = json.load(fh)
    old.update(stats)
    with open(stats_path, "w", encoding="utf-8") as fh:
        json.dump(old, fh, indent=2)
    if not only:
        build_library_blend()
    print("DONE nature:", ", ".join("%s=%d" % (k, v["tris"]) for k, v in stats.items()))


if __name__ == "__main__":
    main()
