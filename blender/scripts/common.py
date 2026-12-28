"""Shared helpers for the WHO BROKE YOU Level 2 Blender models.

Run with:  blender --background --factory-startup --python blender/scripts/build_village.py
           blender --background --factory-startup --python blender/scripts/build_people.py

Conventions
-----------
* 1 unit = 1 metre, Blender Z up.
* Model front faces -Y in Blender, which becomes +Z in Godot after glTF export.
* Every model is built with transforms baked into the vertices, so rotation is
  (0, 0, 0) and scale is (1, 1, 1) on every exported object.
* Origin is at the base centre (0, 0, 0) unless a model documents otherwise
  (the bridges use deck-top centre so they sit at ground level in the river).
* Flat colours only, shared palette, no image textures.
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------

SCRIPTS_DIR = os.path.dirname(os.path.abspath(__file__))
BLENDER_DIR = os.path.dirname(SCRIPTS_DIR)
REPO_DIR = os.path.dirname(BLENDER_DIR)
MODELS_DIR = os.path.join(REPO_DIR, "game", "models")
PREVIEWS_DIR = os.path.join(BLENDER_DIR, "previews")

# ---------------------------------------------------------------------------
# Shared palette (flat colours, sRGB hex)
# ---------------------------------------------------------------------------

PALETTE = {
    # roofs and earth
    "terracotta":       "#C2572B",
    "terracotta_dark":  "#8E3B1E",
    "terracotta_light": "#D97A45",
    # warm accents
    "turmeric":         "#E3A72F",
    "gold":             "#E9BC2E",
    "red":              "#B3261E",
    "red_dark":         "#7E1A15",
    # clay (Level 3 models)
    "clay":             "#B58E68",
    "clay_dark":        "#8E6C4E",
    # blues
    "indigo":           "#2F4B8F",
    "indigo_dark":      "#22366A",
    # greens
    "leaf":             "#4F8A3B",
    "leaf_dark":        "#35652B",
    "leaf_light":       "#7FAE4A",
    # whites
    "limewash":         "#F1E7D3",
    "white":            "#FAF6EC",
    # wood
    "wood":             "#4A2E1D",
    "wood_light":       "#7B5230",
    "wood_mid":         "#94663C",
    # stone and water
    "stone":            "#A99B86",
    "stone_dark":       "#7D7263",
    "stone_light":      "#C6B9A3",
    "water":            "#2E86A6",
    "water_light":      "#6FB7C9",
    # sack / hemp
    "sack":             "#C9A46A",
    "sack_dark":        "#9E7B48",
    # people
    "skin":             "#B5723F",
    "skin_dark":        "#8E5530",
    "skin_light":       "#C98A55",
    "hair":             "#1F1A17",
    "hair_brown":       "#3A2A1E",
    "grey":             "#C9C4BA",
    "lip":              "#9E4A3A",
    # high-detail extras
    "iron":             "#4B4E55",
    "iron_light":       "#6E737B",
    "brick":            "#A64B2A",
    "marigold":         "#F08A1C",
}


def _srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(hex_color):
    h = hex_color.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return (_srgb_to_linear(r), _srgb_to_linear(g), _srgb_to_linear(b), 1.0)


def get_mat(name):
    """Return a shared flat-colour material, creating it on first use."""
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    if name not in PALETTE:
        raise KeyError("Unknown palette colour: %s" % name)
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        out = nt.nodes.get("Material Output") or nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(bsdf.outputs[0], out.inputs[0])
    col = hex_to_linear_rgba(PALETTE[name])
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 1.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.0
    mat.diffuse_color = col
    mat.roughness = 1.0
    mat.metallic = 0.0
    # Double-sided in glTF so flat leaves, rangoli and water ripples show from both sides.
    mat.use_backface_culling = False
    return mat


# ---------------------------------------------------------------------------
# Scene management
# ---------------------------------------------------------------------------

def reset_scene():
    """Remove all objects and orphaned meshes, keep shared materials."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    for block in (bpy.data.cameras, bpy.data.lights):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


def purge_all():
    """Full clean used at the start of a build script."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras,
                 bpy.data.lights, bpy.data.images, bpy.data.worlds):
        for item in list(coll):
            if item.users == 0:
                coll.remove(item)


# ---------------------------------------------------------------------------
# Geometry generators (return (verts, faces) in local space)
# ---------------------------------------------------------------------------

def box_geo(sx, sy, sz):
    x, y, z = sx / 2.0, sy / 2.0, sz / 2.0
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
         (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
         (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return v, f


def tapered_box_geo(sx0, sy0, sx1, sy1, h, off=(0.0, 0.0)):
    """Frustum box, base centred at z=0, top at z=h, top shifted by off."""
    x0, y0, x1, y1 = sx0 / 2.0, sy0 / 2.0, sx1 / 2.0, sy1 / 2.0
    ox, oy = off
    v = [(-x0, -y0, 0), (x0, -y0, 0), (x0, y0, 0), (-x0, y0, 0),
         (-x1 + ox, -y1 + oy, h), (x1 + ox, -y1 + oy, h),
         (x1 + ox, y1 + oy, h), (-x1 + ox, y1 + oy, h)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
         (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return v, f


def cyl_geo(r_bottom, r_top, height, sides=8, cap_bottom=True, cap_top=True,
            scale_xy=(1.0, 1.0), phase=0.0):
    """Cylinder / cone / frustum along Z, base at z=0, top at z=height."""
    sx, sy = scale_xy
    v = []
    for i in range(sides):
        a = phase + 2.0 * math.pi * i / sides
        v.append((math.cos(a) * r_bottom * sx, math.sin(a) * r_bottom * sy, 0.0))
    if r_top <= 1e-6:
        v.append((0.0, 0.0, height))
        apex = len(v) - 1
        f = []
        for i in range(sides):
            f.append((i, (i + 1) % sides, apex))
        if cap_bottom:
            f.append(tuple(reversed(range(sides))))
        return v, f
    for i in range(sides):
        a = phase + 2.0 * math.pi * i / sides
        v.append((math.cos(a) * r_top * sx, math.sin(a) * r_top * sy, height))
    f = []
    for i in range(sides):
        j = (i + 1) % sides
        f.append((i, j, sides + j, sides + i))
    if cap_bottom:
        f.append(tuple(reversed(range(sides))))
    if cap_top:
        f.append(tuple(range(sides, 2 * sides)))
    return v, f


def ico_geo(radius=1.0, subdiv=0):
    """Icosphere: subdiv 0 = 20 tris, subdiv 1 = 80 tris."""
    t = (1.0 + 5.0 ** 0.5) / 2.0
    verts = [Vector(p).normalized() for p in [
        (-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0),
        (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
        (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11),
             (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
             (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9),
             (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(subdiv):
        cache = {}
        new_faces = []

        def mid(a, b):
            key = (a, b) if a < b else (b, a)
            if key not in cache:
                m = (verts[a] + verts[b]).normalized()
                verts.append(m)
                cache[key] = len(verts) - 1
            return cache[key]

        for a, b, c in faces:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            new_faces += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        faces = new_faces
    return [tuple(p * radius) for p in verts], faces


def uv_sphere_geo(radius=1.0, segs=8, rings=5):
    """Low-poly UV sphere. segs around, rings latitude bands (>=2)."""
    v = [(0.0, 0.0, radius)]
    for r in range(1, rings):
        phi = math.pi * r / rings
        z = math.cos(phi) * radius
        rr = math.sin(phi) * radius
        for s in range(segs):
            a = 2.0 * math.pi * s / segs
            v.append((math.cos(a) * rr, math.sin(a) * rr, z))
    v.append((0.0, 0.0, -radius))
    bottom = len(v) - 1
    f = []
    for s in range(segs):
        f.append((0, 1 + s, 1 + (s + 1) % segs))
    for r in range(rings - 2):
        a0 = 1 + r * segs
        a1 = 1 + (r + 1) * segs
        for s in range(segs):
            s2 = (s + 1) % segs
            f.append((a0 + s, a1 + s, a1 + s2, a0 + s2))
    last = 1 + (rings - 2) * segs
    for s in range(segs):
        f.append((bottom, last + (s + 1) % segs, last + s))
    return v, f


def torus_geo(major_r, minor_r, major_segs=10, minor_segs=5,
              arc_start=0.0, arc_end=2.0 * math.pi, scale_minor=(1.0, 1.0)):
    """Torus around Z in the XY plane. Open arcs get end caps."""
    full = abs((arc_end - arc_start) - 2.0 * math.pi) < 1e-5
    n_major = major_segs if full else major_segs + 1
    v = []
    for i in range(n_major):
        a = arc_start + (arc_end - arc_start) * i / major_segs
        ca, sa = math.cos(a), math.sin(a)
        for j in range(minor_segs):
            b = 2.0 * math.pi * j / minor_segs
            rr = major_r + math.cos(b) * minor_r * scale_minor[0]
            v.append((ca * rr, sa * rr, math.sin(b) * minor_r * scale_minor[1]))
    f = []
    for i in range(major_segs):
        i2 = (i + 1) % n_major if full else i + 1
        for j in range(minor_segs):
            j2 = (j + 1) % minor_segs
            f.append((i * minor_segs + j, i2 * minor_segs + j,
                      i2 * minor_segs + j2, i * minor_segs + j2))
    if not full:
        f.append(tuple(reversed(range(minor_segs))))
        f.append(tuple((n_major - 1) * minor_segs + j for j in range(minor_segs)))
    return v, f


def ring_prism_geo(r_in, r_out, width, segs=12, arc_start=0.0, arc_end=2.0 * math.pi):
    """Flat ring / arc in the XY plane, thickness `width` along Z (centred)."""
    full = abs((arc_end - arc_start) - 2.0 * math.pi) < 1e-5
    n = segs if full else segs + 1
    z0, z1 = -width / 2.0, width / 2.0
    v = []
    for i in range(n):
        a = arc_start + (arc_end - arc_start) * i / segs
        ca, sa = math.cos(a), math.sin(a)
        v.append((ca * r_out, sa * r_out, z0))   # 0 outer bottom
        v.append((ca * r_out, sa * r_out, z1))   # 1 outer top
        v.append((ca * r_in, sa * r_in, z0))     # 2 inner bottom
        v.append((ca * r_in, sa * r_in, z1))     # 3 inner top
    f = []
    for i in range(segs):
        i2 = (i + 1) % n if full else i + 1
        a, b = i * 4, i2 * 4
        f.append((a + 0, b + 0, b + 1, a + 1))   # outer wall
        f.append((a + 2, a + 3, b + 3, b + 2))   # inner wall
        f.append((a + 1, b + 1, b + 3, a + 3))   # top
        f.append((a + 0, a + 2, b + 2, b + 0))   # bottom
    if not full:
        a = 0
        f.append((a + 0, a + 1, a + 3, a + 2))
        b = (n - 1) * 4
        f.append((b + 0, b + 2, b + 3, b + 1))
    return v, f


def prism_geo(poly_xy, depth, centered=False):
    """Extrude a convex 2D polygon along Z."""
    n = len(poly_xy)
    z0 = -depth / 2.0 if centered else 0.0
    z1 = depth / 2.0 if centered else depth
    v = [(x, y, z0) for x, y in poly_xy] + [(x, y, z1) for x, y in poly_xy]
    f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        f.append((i, j, n + j, n + i))
    return v, f


def regular_poly(n, radius, phase=0.0, scale_xy=(1.0, 1.0)):
    return [(math.cos(phase + 2.0 * math.pi * i / n) * radius * scale_xy[0],
             math.sin(phase + 2.0 * math.pi * i / n) * radius * scale_xy[1])
            for i in range(n)]


# ---------------------------------------------------------------------------
# Object creation
# ---------------------------------------------------------------------------

def _transform_verts(verts, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    sx, sy, sz = scale
    if rot == (0, 0, 0):
        rmat = None
    else:
        rmat = Euler(rot, "XYZ").to_matrix()
    out = []
    lx, ly, lz = loc
    for (x, y, z) in verts:
        x, y, z = x * sx, y * sy, z * sz
        if rmat is not None:
            p = rmat @ Vector((x, y, z))
            x, y, z = p.x, p.y, p.z
        out.append((x + lx, y + ly, z + lz))
    return out


def _bevel_mesh(mesh, width, segments=2, angle_limit=0.5):
    """Bevel sharp edges of a mesh in place (bmesh)."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.edges.ensure_lookup_table()
    edges = []
    for e in bm.edges:
        if len(e.link_faces) == 2:
            try:
                ang = e.calc_face_angle(0.0)
            except Exception:
                ang = 0.0
            if ang > angle_limit:
                edges.append(e)
        elif len(e.link_faces) == 1:
            edges.append(e)
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=width, offset_type="OFFSET", segments=segments,
                        profile=0.5, affect="EDGES", clamp_overlap=True)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def make_obj(name, verts, faces, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1),
             recalc=True, parent=None, obj_loc=(0, 0, 0), flat=False,
             bevel=0.0, bevel_segments=2, bevel_angle=0.5, smooth=False):
    """Create a mesh object. Geometry is baked in model space; object transform is identity
    unless obj_loc is given (used for the sliding grain-store door).

    bevel > 0 bevels sharp edges (2 segments by default); smooth=True enables smooth shading.
    """
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(_transform_verts(verts, loc, rot, scale), [], faces)
    mesh.validate(verbose=False)
    mesh.update()
    if recalc and not flat:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
    if bevel > 0.0 and not flat:
        _bevel_mesh(mesh, bevel, bevel_segments, bevel_angle)
    if smooth and not flat:
        for p in mesh.polygons:
            p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.materials.append(get_mat(mat) if isinstance(mat, str) else mat)
    obj.location = obj_loc
    if parent is not None:
        obj.parent = parent
    return obj


def box(name, size, loc, mat, rot=(0, 0, 0), parent=None, obj_loc=(0, 0, 0),
        bevel=0.015, smooth=True, bevel_segments=2):
    v, f = box_geo(*size)
    bv = min(bevel, 0.35 * min(size)) if bevel > 0 else 0.0
    return make_obj(name, v, f, mat, loc=loc, rot=rot, parent=parent, obj_loc=obj_loc,
                    bevel=bv, bevel_segments=bevel_segments, smooth=smooth)


def tapered_box(name, sx0, sy0, sx1, sy1, h, loc, mat, rot=(0, 0, 0), off=(0, 0), parent=None,
                bevel=0.015, smooth=True, bevel_segments=2):
    v, f = tapered_box_geo(sx0, sy0, sx1, sy1, h, off)
    bv = min(bevel, 0.35 * min(sx0, sy0, sx1, sy1, h)) if bevel > 0 else 0.0
    return make_obj(name, v, f, mat, loc=loc, rot=rot, parent=parent,
                    bevel=bv, bevel_segments=bevel_segments, smooth=smooth)


def cyl(name, r_bottom, r_top, height, loc, mat, sides=8, rot=(0, 0, 0),
        scale_xy=(1.0, 1.0), cap_bottom=True, cap_top=True, phase=0.0, parent=None,
        bevel=0.012, smooth=True, bevel_segments=2):
    v, f = cyl_geo(r_bottom, r_top, height, sides, cap_bottom, cap_top, scale_xy, phase)
    radii = [r for r in (r_bottom, r_top) if r > 1e-6]
    bv = min(bevel, 0.3 * min(min(radii), height)) if bevel > 0 and radii else 0.0
    return make_obj(name, v, f, mat, loc=loc, rot=rot, parent=parent,
                    bevel=bv, bevel_segments=bevel_segments, smooth=smooth)


def ico(name, radius, loc, mat, subdiv=0, scale=(1, 1, 1), rot=(0, 0, 0), parent=None, smooth=True):
    v, f = ico_geo(radius, subdiv)
    return make_obj(name, v, f, mat, loc=loc, rot=rot, scale=scale, parent=parent, smooth=smooth)


def uvsphere(name, radius, loc, mat, segs=8, rings=5, scale=(1, 1, 1), rot=(0, 0, 0), parent=None,
             smooth=True):
    v, f = uv_sphere_geo(radius, segs, rings)
    return make_obj(name, v, f, mat, loc=loc, rot=rot, scale=scale, parent=parent, smooth=smooth)


def torus(name, major_r, minor_r, loc, mat, major_segs=10, minor_segs=5,
          rot=(0, 0, 0), scale=(1, 1, 1), arc_start=0.0, arc_end=2.0 * math.pi,
          scale_minor=(1.0, 1.0), parent=None, smooth=True):
    v, f = torus_geo(major_r, minor_r, major_segs, minor_segs, arc_start, arc_end, scale_minor)
    return make_obj(name, v, f, mat, loc=loc, rot=rot, scale=scale, parent=parent, smooth=smooth)


def ring(name, r_in, r_out, width, loc, mat, segs=12, rot=(0, 0, 0),
         arc_start=0.0, arc_end=2.0 * math.pi, parent=None, smooth=True):
    v, f = ring_prism_geo(r_in, r_out, width, segs, arc_start, arc_end)
    return make_obj(name, v, f, mat, loc=loc, rot=rot, parent=parent, smooth=smooth)


def prism(name, poly_xy, depth, loc, mat, rot=(0, 0, 0), centered=False, parent=None,
          bevel=0.012, smooth=True, bevel_segments=2):
    v, f = prism_geo(poly_xy, depth, centered)
    xs = [p[0] for p in poly_xy]
    ys = [p[1] for p in poly_xy]
    bv = min(bevel, 0.3 * min(max(xs) - min(xs), max(ys) - min(ys), depth)) if bevel > 0 else 0.0
    return make_obj(name, v, f, mat, loc=loc, rot=rot, parent=parent,
                    bevel=bv, bevel_segments=bevel_segments, smooth=smooth)


def flat_poly(name, pts, z, mat, parent=None):
    """Flat polygon in the XY plane at height z (double-sided material)."""
    v = [(x, y, z) for x, y in pts]
    f = [tuple(range(len(pts)))]
    return make_obj(name, v, f, mat, recalc=False, flat=True, parent=parent)


def beam_box(name, p0, p1, w0, h0, mat, w1=None, h1=None, up=(0, 0, 1), parent=None,
             bevel=0.01, smooth=True, bevel_segments=2):
    """Tapered box beam from p0 to p1. w = width across, h = thickness along `up`."""
    if w1 is None:
        w1 = w0
    if h1 is None:
        h1 = h0
    p0, p1 = Vector(p0), Vector(p1)
    y_axis = (p1 - p0)
    if y_axis.length < 1e-8:
        raise ValueError("beam_box: zero length")
    L = y_axis.length
    y_axis.normalize()
    upv = Vector(up)
    x_axis = y_axis.cross(upv)
    if x_axis.length < 1e-6:
        x_axis = y_axis.cross(Vector((0, 1, 0)))
    x_axis.normalize()
    z_axis = x_axis.cross(y_axis).normalized()
    v = []
    for p, w, h in ((p0, w0, h0), (p1, w1, h1)):
        for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            q = p + x_axis * (sx * w / 2.0) + z_axis * (sz * h / 2.0)
            v.append((q.x, q.y, q.z))
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
         (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    bv = min(bevel, 0.3 * min(w0, h0, w1, h1, L)) if bevel > 0 else 0.0
    return make_obj(name, v, f, mat, parent=parent, bevel=bv, bevel_segments=bevel_segments, smooth=smooth)


def beam_cyl(name, p0, p1, r0, r1, mat, sides=6, cap=True, parent=None, bevel=0.0, smooth=True):
    """Tapered cylinder from p0 to p1."""
    p0, p1 = Vector(p0), Vector(p1)
    y_axis = (p1 - p0)
    L = y_axis.length
    if L < 1e-8:
        raise ValueError("beam_cyl: zero length")
    y_axis.normalize()
    ref = Vector((0, 0, 1)) if abs(y_axis.z) < 0.95 else Vector((1, 0, 0))
    x_axis = y_axis.cross(ref).normalized()
    z_axis = x_axis.cross(y_axis).normalized()
    v = []
    for p, r in ((p0, r0), (p1, r1)):
        for i in range(sides):
            a = 2.0 * math.pi * i / sides
            q = p + x_axis * (math.cos(a) * r) + z_axis * (math.sin(a) * r)
            v.append((q.x, q.y, q.z))
    f = []
    for i in range(sides):
        j = (i + 1) % sides
        f.append((i, j, sides + j, sides + i))
    if cap:
        f.append(tuple(reversed(range(sides))))
        f.append(tuple(range(sides, 2 * sides)))
    bv = min(bevel, 0.3 * min(r0, r1, L)) if bevel > 0 else 0.0
    return make_obj(name, v, f, mat, parent=parent, bevel=bv, smooth=smooth)


def slab_quad(name, a, b, c, d, normal, thickness, mat, parent=None, bevel=0.0, smooth=True):
    """Closed slab from a top quad (a,b,c,d) extruded against `normal` by thickness."""
    a, b, c, d = Vector(a), Vector(b), Vector(c), Vector(d)
    n = Vector(normal).normalized() * thickness
    top = [a, b, c, d]
    bot = [p - n for p in top]
    v = [tuple(p) for p in top] + [tuple(p) for p in bot]
    f = [(0, 1, 2, 3), (4, 7, 6, 5),
         (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    return make_obj(name, v, f, mat, parent=parent, bevel=bevel, smooth=smooth)


# ---------------------------------------------------------------------------
# High-detail primitives: capsules, lofts, rings
# ---------------------------------------------------------------------------

def capsule_geo(r0, r1, length, sides=10, cap_rings=3, body_rings=1):
    """Capsule along Z from z=0 to z=length with rounded ends (radii r0 at bottom, r1 at top)."""
    rings = []
    # bottom hemisphere (pole at z=0, centre at z=r0)
    for k in range(1, cap_rings):
        phi = (math.pi / 2.0) * k / cap_rings
        rings.append((r0 * math.sin(phi), r0 * (1.0 - math.cos(phi))))
    rings.append((r0, r0))
    # body rings
    body_len = max(0.0, length - r0 - r1)
    for k in range(1, body_rings + 1):
        t = k / (body_rings + 1.0)
        rings.append((r0 + (r1 - r0) * t, r0 + body_len * t))
    # top hemisphere (centre at z=length-r1)
    for k in range(cap_rings):
        phi = (math.pi / 2.0) * k / cap_rings
        rings.append((r1 * math.cos(phi), (length - r1) + r1 * math.sin(phi)))
    v = []
    for (r, z) in rings:
        for i in range(sides):
            a = 2.0 * math.pi * i / sides
            v.append((math.cos(a) * r, math.sin(a) * r, z))
    bottom_pole = len(v)
    v.append((0.0, 0.0, 0.0))
    top_pole = len(v)
    v.append((0.0, 0.0, length))
    f = []
    n_rings = len(rings)
    for i in range(sides):
        j = (i + 1) % sides
        f.append((bottom_pole, j, i))
    for r in range(n_rings - 1):
        a0 = r * sides
        a1 = (r + 1) * sides
        for i in range(sides):
            j = (i + 1) % sides
            f.append((a0 + i, a0 + j, a1 + j, a1 + i))
    last = (n_rings - 1) * sides
    for i in range(sides):
        j = (i + 1) % sides
        f.append((top_pole, last + i, last + j))
    return v, f


def capsule(name, p0, p1, r0, r1, mat, sides=10, cap_rings=3, body_rings=1, parent=None):
    """Smooth capsule from p0 to p1 (rounded ends)."""
    p0, p1 = Vector(p0), Vector(p1)
    axis = p1 - p0
    L = axis.length
    if L < 1e-8:
        raise ValueError("capsule: zero length")
    axis.normalize()
    ref = Vector((0, 0, 1)) if abs(axis.z) < 0.95 else Vector((1, 0, 0))
    x_axis = axis.cross(ref).normalized()
    z_axis = x_axis.cross(axis).normalized()
    v, f = capsule_geo(r0, r1, L, sides, cap_rings, body_rings)
    wv = []
    for (lx, ly, lz) in v:
        q = p0 + x_axis * lx + z_axis * ly + axis * lz
        wv.append((q.x, q.y, q.z))
    return make_obj(name, wv, f, mat, parent=parent, smooth=True)


def loft_geo(rings, cap_start=True, cap_end=True):
    """Loft through a list of rings (each a list of (x,y,z) points, same count)."""
    n = len(rings[0])
    v = [p for ring in rings for p in ring]
    f = []
    for r in range(len(rings) - 1):
        a0 = r * n
        a1 = (r + 1) * n
        for i in range(n):
            j = (i + 1) % n
            f.append((a0 + i, a0 + j, a1 + j, a1 + i))
    if cap_start:
        f.append(tuple(reversed(range(n))))
    if cap_end:
        base = (len(rings) - 1) * n
        f.append(tuple(base + i for i in range(n)))
    return v, f


def loft(name, rings, mat, cap_start=True, cap_end=True, parent=None, smooth=True):
    v, f = loft_geo(rings, cap_start, cap_end)
    return make_obj(name, v, f, mat, parent=parent, smooth=smooth)


def ellipse_ring(cx, cy, cz, rx, ry, n=16, phase=0.0, mod=None):
    """Ring of n points around (cx, cy) at height cz. mod(angle) -> radial multiplier."""
    pts = []
    for i in range(n):
        a = phase + 2.0 * math.pi * i / n
        m = mod(a) if mod is not None else 1.0
        pts.append((cx + math.cos(a) * rx * m, cy + math.sin(a) * ry * m, cz))
    return pts


def add_vertex_colors(obj, variation=0.10, tint=0.025, seed=0.0):
    """Add a 'Col' colour attribute with subtle procedural variation (multiplies base colour)."""
    mesh = obj.data
    if "Col" in mesh.color_attributes:
        return
    ca = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    verts = mesh.vertices
    for poly in mesh.polygons:
        # per-face hash for gentle patchiness
        fh = math.sin((poly.index + 1) * 12.9898 + seed * 7.13) * 43758.5453
        fh = fh - math.floor(fh)
        for li in poly.loop_indices:
            v = verts[mesh.loops[li].vertex_index].co
            low = 0.5 + 0.5 * math.sin(v.x * 2.1 + v.y * 1.7 + v.z * 1.3 + seed * 3.1)
            low2 = 0.5 + 0.5 * math.sin(v.x * 3.3 - v.y * 2.4 + v.z * 2.7 + seed * 5.3 + 1.7)
            low3 = 0.5 + 0.5 * math.sin(v.x * 1.3 + v.y * 3.1 - v.z * 2.2 + seed * 2.7 + 3.9)
            bright = 1.0 - variation * (0.45 * low + 0.35 * fh + 0.20 * low2)
            r = min(1.0, max(0.0, bright * (1.0 + tint * (low2 - 0.5) * 2.0)))
            g = min(1.0, max(0.0, bright * (1.0 + tint * (low3 - 0.5) * 2.0)))
            b = min(1.0, max(0.0, bright * (1.0 - tint * (low - 0.5) * 2.0)))
            ca.data[li].color = (r, g, b, 1.0)


# ---------------------------------------------------------------------------
# Joining, counting, bounds
# ---------------------------------------------------------------------------

def join_objs(objs, name):
    objs = [o for o in objs if o is not None]
    if not objs:
        raise ValueError("join_objs: no objects")
    if len(objs) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active if len(objs) > 1 else objs[0]
    obj.name = name
    obj.data.name = name
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)
    obj.scale = (1, 1, 1)
    return obj


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def world_verts(objs):
    bpy.context.view_layer.update()
    pts = []

    def collect(obj):
        if obj.type == "MESH":
            mw = obj.matrix_world
            for v in obj.data.vertices:
                pts.append(mw @ v.co)
        for ch in obj.children:
            collect(ch)

    for obj in objs:
        collect(obj)
    return pts


def bounds(objs):
    pts = world_verts(objs)
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))


def godot_bounds(objs):
    """Bounds expressed in Godot axes (x, y=up, z=-blender_y)."""
    lo, hi = bounds(objs)
    return (lo[0], lo[2], -hi[1]), (hi[0], hi[2], -lo[1])


# ---------------------------------------------------------------------------
# Export
# ---------------------------------------------------------------------------

def collect_hierarchy(objs):
    """Return objs plus all descendants (children, grandchildren, ...)."""
    out = []

    def rec(o):
        out.append(o)
        for ch in o.children:
            rec(ch)

    for o in objs:
        rec(o)
    return out


def export_glb(name, objs, vc_variation=0.10, vc_tint=0.025):
    os.makedirs(MODELS_DIR, exist_ok=True)
    path = os.path.join(MODELS_DIR, name + ".glb")
    # Select the whole hierarchy: parents and every child (e.g. grain_store -> body, door).
    all_objs = collect_hierarchy(objs)
    # Every mesh gets a 'Col' vertex colour attribute (procedural variation, exported as COLOR_0).
    for o in all_objs:
        if o.type == "MESH":
            add_vertex_colors(o, variation=vc_variation, tint=vc_tint, seed=len(o.name) * 0.37)
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = all_objs[0]
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=False,
        export_normals=True,
        export_vertex_color="ACTIVE",
        export_cameras=False,
        export_lights=False,
        export_animations=False,
        export_skins=False,
        export_morph=False,
        export_extras=False,
    )
    size = os.path.getsize(path)
    if size > 3 * 1024 * 1024:
        print("WARNING: %s is %.2f MB (> 3 MB)" % (path, size / (1024.0 * 1024.0)))
    return path


# ---------------------------------------------------------------------------
# Preview rendering (EEVEE, orthographic, game camera)
# ---------------------------------------------------------------------------

PREVIEW_GROUND = "#C9B08A"
PREVIEW_WATER = "#3B8FA8"
PREVIEW_SKY = "#EAD8BC"


def _preview_mat(name, hex_color):
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_linear_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.0
    return mat


def _plane_obj(name, sx, sy, loc, mat):
    v, f = box_geo(sx, sy, 0.02)
    return make_obj(name, v, f, mat, loc=loc, recalc=True)


def _sun(name, energy, color, rot, shadow=True, angle=0.09):
    data = bpy.data.lights.new(name, "SUN")
    data.energy = energy
    data.color = color
    data.angle = angle
    data.use_shadow = shadow
    obj = bpy.data.objects.new(name, data)
    obj.rotation_euler = rot
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _preview_vc_on():
    """Temporarily multiply each palette material by the 'Col' vertex colours for previews."""
    saved = []
    for mat in bpy.data.materials:
        if mat.name.startswith("_") or mat.node_tree is None:
            continue
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf is None:
            continue
        base = tuple(bsdf.inputs["Base Color"].default_value)
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        mix.inputs[1].default_value = base
        nt.links.new(attr.outputs["Color"], mix.inputs[2])
        nt.links.new(mix.outputs[0], bsdf.inputs["Base Color"])
        saved.append((mat, base, attr, mix))
    return saved


def _preview_vc_off(saved):
    for mat, base, attr, mix in saved:
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        for link in list(bsdf.inputs["Base Color"].links):
            nt.links.remove(link)
        bsdf.inputs["Base Color"].default_value = base
        nt.nodes.remove(attr)
        nt.nodes.remove(mix)


def render_previews(name, objs, ground="earth", margin=1.12, closeup=True):
    """Render <name>.png at 960x540, <name>_small.png at 480x270 (raw; upscaled later)
    and <name>_close.png at 960x540 (zoomed close-up).

    Camera: orthographic, tilted 35 degrees down and turned 45 degrees (the game
    camera angle), looking at the model from the front-right.
    """
    os.makedirs(PREVIEWS_DIR, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    try:
        scene.eevee.taa_render_samples = 32
    except Exception:
        pass
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "None"
    except Exception as exc:
        print("view transform note:", exc)
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.resolution_percentage = 100

    # World: warm dust-coloured ambient.
    world = bpy.data.worlds.get("PreviewWorld") or bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = hex_to_linear_rgba(PREVIEW_SKY)
    bg.inputs[1].default_value = 0.55
    scene.world = world

    rig = []
    earth = _preview_mat("_preview_ground", PREVIEW_GROUND)
    water = _preview_mat("_preview_water", PREVIEW_WATER)
    if ground == "earth":
        rig.append(_plane_obj("_pv_ground", 80, 80, (0, 0, -0.01), earth))
    elif ground == "bridge":
        # River runs along X between y=-1.5 and y=+1.5 (Blender); banks at z=0.
        rig.append(_plane_obj("_pv_water", 80, 3.0, (0, 0, -0.41), water))
        rig.append(_plane_obj("_pv_bank_n", 80, 30, (0, 1.5 + 15.0, -0.01), earth))
        rig.append(_plane_obj("_pv_bank_s", 80, 30, (0, -1.5 - 15.0, -0.01), earth))
    elif ground == "none":
        pass

    # Warm late-afternoon key from front-right (the side the camera sees), soft fill from front-left.
    rig.append(_sun("_pv_key", 3.4, (1.0, 0.86, 0.68), (math.radians(50), 0, math.radians(35))))
    rig.append(_sun("_pv_fill", 0.9, (0.85, 0.90, 1.0), (math.radians(55), 0, math.radians(-55)), shadow=False))

    # Camera framing from projected vertices.
    # Game angle: orthographic, tilted 35 degrees down and turned 45 degrees
    # (camera at front-right, looking toward back-left and down).
    pts = world_verts(objs)
    elev = math.radians(35.0)
    yaw = math.radians(45.0)
    ce, se = math.cos(elev), math.sin(elev)
    cy, sy = math.cos(yaw), math.sin(yaw)
    fwd = Vector((-sy * ce, cy * ce, -se))
    right = Vector((cy, sy, 0.0))
    up = Vector((-se * sy, se * cy, ce))
    us = [p.dot(right) for p in pts]
    vs = [p.dot(up) for p in pts]
    umin, umax, vmin, vmax = min(us), max(us), min(vs), max(vs)
    width, height = umax - umin, vmax - vmin
    aspect = 16.0 / 9.0
    ortho = max(width, height * aspect) * margin
    # Centre the projected bbox.
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    c = Vector(((min(xs) + max(xs)) / 2.0, (min(ys) + max(ys)) / 2.0, (min(zs) + max(zs)) / 2.0))
    u_c, v_c = (umin + umax) / 2.0, (vmin + vmax) / 2.0
    du = u_c - c.dot(right)
    dv = v_c - c.dot(up)
    target = c + right * du + up * dv
    cam_data = bpy.data.cameras.new("_pv_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 200.0
    cam = bpy.data.objects.new("_pv_cam", cam_data)
    cam.location = target - fwd * 40.0
    cam.rotation_euler = (math.radians(55.0), 0.0, yaw)
    scene.collection.objects.link(cam)
    scene.camera = cam
    rig.append(cam)

    saved_vc = _preview_vc_on()
    # Normal size 960x540.
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.filepath = os.path.join(PREVIEWS_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    # Small size 480x270 (the game's internal resolution), upscaled later with nearest.
    scene.render.resolution_x = 480
    scene.render.resolution_y = 270
    scene.render.filepath = os.path.join(PREVIEWS_DIR, name + "_small.png")
    bpy.ops.render.render(write_still=True)
    # Close-up 960x540: zoomed in, centred slightly above the model centre.
    if closeup:
        scene.render.resolution_x = 960
        scene.render.resolution_y = 540
        cam_data.ortho_scale = ortho * 0.55
        close_target = target + up * (0.08 * height)
        cam.location = close_target - fwd * 40.0
        scene.render.filepath = os.path.join(PREVIEWS_DIR, name + "_close.png")
        bpy.ops.render.render(write_still=True)
    _preview_vc_off(saved_vc)

    # Clean up the rig so it never leaks into the .blend library.
    for o in rig:
        data = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        if data is not None and data.users == 0:
            if isinstance(data, bpy.types.Mesh):
                bpy.data.meshes.remove(data)
            elif isinstance(data, bpy.types.Camera):
                bpy.data.cameras.remove(data)
            elif isinstance(data, bpy.types.Light):
                bpy.data.lights.remove(data)
    scene.camera = None


def save_blend(path):
    bpy.ops.wm.save_as_mainfile(filepath=path, check_existing=False)
    print("Saved", path)
