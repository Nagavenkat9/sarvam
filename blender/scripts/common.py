"""Shared helpers for the WHO BROKE YOU high-detail Blender models.

Run with:  blender --background --factory-startup --python blender/scripts/build_<group>.py
           (build_people, build_houses, build_nature, build_canal, build_scenery,
            build_office, build_village_props)

Conventions
-----------
* 1 unit = 1 metre, Blender Z up.
* Model front faces -Y in Blender, which becomes +Z in Godot after glTF export.
* Every model is built with transforms baked into the vertices, so rotation is
  (0, 0, 0) and scale is (1, 1, 1) on every exported object.
* Origin is at the base centre (0, 0, 0) unless a model documents otherwise
  (the bridges use deck-top centre so they sit at ground level in the river).
* Smooth shading + bevels, shared flat palette, no image textures; subtle
  per-vertex colour variation is exported as COLOR_0 (multiplies base colour).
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
        bevel=0.015, smooth=True, bevel_segments=1):
    v, f = box_geo(*size)
    bv = min(bevel, 0.35 * min(size)) if bevel > 0 else 0.0
    return make_obj(name, v, f, mat, loc=loc, rot=rot, parent=parent, obj_loc=obj_loc,
                    bevel=bv, bevel_segments=bevel_segments, smooth=smooth)


def tapered_box(name, sx0, sy0, sx1, sy1, h, loc, mat, rot=(0, 0, 0), off=(0, 0), parent=None,
                bevel=0.015, smooth=True, bevel_segments=1):
    v, f = tapered_box_geo(sx0, sy0, sx1, sy1, h, off)
    bv = min(bevel, 0.35 * min(sx0, sy0, sx1, sy1, h)) if bevel > 0 else 0.0
    return make_obj(name, v, f, mat, loc=loc, rot=rot, parent=parent,
                    bevel=bv, bevel_segments=bevel_segments, smooth=smooth)


def cyl(name, r_bottom, r_top, height, loc, mat, sides=8, rot=(0, 0, 0),
        scale_xy=(1.0, 1.0), cap_bottom=True, cap_top=True, phase=0.0, parent=None,
        bevel=0.012, smooth=True, bevel_segments=1):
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
          bevel=0.012, smooth=True, bevel_segments=1):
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
             bevel=0.01, smooth=True, bevel_segments=1):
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
# High-detail building helpers: curved roof tiles, brick patches, garlands, etc.
# ---------------------------------------------------------------------------

def curved_tile_geo(width, length, sag, thickness=0.03, arc_segs=5, length_segs=1, flare=1.06):
    """Curved barrel tile along +Y (upper end y=0, lower/eave end y=length), convex +Z."""
    R = (width * width / 4.0 + sag * sag) / (2.0 * sag)
    half = math.asin(min(1.0, (width / 2.0) / R))
    zc = -(R - sag)

    def arc_pt(a, y, rad):
        return (rad * math.sin(a), y, zc + rad * math.cos(a))

    outer, inner = [], []
    for j in range(length_segs + 1):
        t = j / length_segs
        y = length * t
        f = 1.0 + (flare - 1.0) * t
        ro, ri = [], []
        for i in range(arc_segs + 1):
            a = -half + 2.0 * half * i / arc_segs
            ro.append(arc_pt(a, y, R * f))
            ri.append(arc_pt(a, y, (R - thickness) * f))
        outer.append(ro)
        inner.append(ri)
    verts = []
    idx_o, idx_i = {}, {}
    for j in range(length_segs + 1):
        for i in range(arc_segs + 1):
            idx_o[(i, j)] = len(verts)
            verts.append(outer[j][i])
    for j in range(length_segs + 1):
        for i in range(arc_segs + 1):
            idx_i[(i, j)] = len(verts)
            verts.append(inner[j][i])
    faces = []
    for j in range(length_segs):
        for i in range(arc_segs):
            faces.append((idx_o[(i, j)], idx_o[(i + 1, j)], idx_o[(i + 1, j + 1)], idx_o[(i, j + 1)]))
            faces.append((idx_i[(i, j)], idx_i[(i, j + 1)], idx_i[(i + 1, j + 1)], idx_i[(i + 1, j)]))
    for j in range(length_segs):
        for i in (0, arc_segs):
            faces.append((idx_o[(i, j)], idx_o[(i, j + 1)], idx_i[(i, j + 1)], idx_i[(i, j)]))
    for j in (0, length_segs):
        for i in range(arc_segs):
            faces.append((idx_o[(i, j)], idx_i[(i, j)], idx_i[(i + 1, j)], idx_o[(i + 1, j)]))
    return verts, faces


def add_curved_tile(objs, name, p_top, p_bottom, width, mat, normal_hint, sag=None,
                    thickness=0.03, arc_segs=5, length_segs=1, flare=1.06):
    """Place one curved barrel tile from p_top (upper end) to p_bottom (lower/eave end)."""
    p_top, p_bottom = Vector(p_top), Vector(p_bottom)
    y_axis = p_bottom - p_top
    L = y_axis.length
    if L < 1e-6:
        return
    y_axis.normalize()
    n = Vector(normal_hint)
    n = n - y_axis * n.dot(y_axis)
    if n.length < 1e-6:
        n = Vector((0, 0, 1))
    n.normalize()
    x_axis = y_axis.cross(n).normalized()
    if sag is None:
        sag = width * 0.42
    v, f = curved_tile_geo(width, L, sag, thickness, arc_segs, length_segs, flare)
    wv = []
    for (lx, ly, lz) in v:
        q = p_top + x_axis * lx + y_axis * ly + n * lz
        wv.append((q.x, q.y, q.z))
    objs.append(make_obj(name, wv, f, mat, smooth=True, recalc=True))


def _tile_mat(r, c, mats=("terracotta", "terracotta", "terracotta_light", "terracotta", "terracotta_light")):
    return mats[(r * 3 + c * 5 + (r * c) % 3) % len(mats)]


def add_tiled_gable_roof(objs, x_half, y_front, y_back, z_eave, z_ridge, rows=5, cols=9,
                         tile_w=None, mats=("terracotta", "terracotta", "terracotta_light", "terracotta", "terracotta_light"),
                         ridge_mat="terracotta_dark", finial_mat="gold", finials=True, finial_scale=1.0,
                         bargeboards=True, rafters=0, deck=True, tile_thick=0.03, arc_segs=4):
    """Gable roof with a base deck, individual curved barrel tiles in rows, ridge tiles,
    bargeboards, rafters and finials."""
    y_ridge = (y_front + y_back) / 2.0
    if tile_w is None:
        tile_w = 2.0 * x_half / cols * 1.10
    for side, y_eave in (("front", y_front), ("back", y_back)):
        dy = y_ridge - y_eave
        dz = z_ridge - z_eave
        L = math.hypot(dy, dz)
        sgn = 1.0 if dy > 0 else -1.0
        n = Vector((0.0, -dz * sgn / L, abs(dy) / L))
        # base deck slab
        if deck:
            a = Vector((-x_half, y_eave, z_eave))
            b = Vector((x_half, y_eave, z_eave))
            c = Vector((x_half, y_ridge, z_ridge))
            d = Vector((-x_half, y_ridge, z_ridge))
            objs.append(slab_quad("roof_deck", a, b, c, d, n, 0.10, "terracotta_dark"))
        # tiles: row 0 at the ridge, row rows-1 at the eave
        for r in range(rows):
            t_top = r / rows
            t_bot = min(1.0, (r + 1) / rows + 0.07)
            off = 0.040 + (rows - 1 - r) * 0.008
            for c in range(cols):
                xc = -x_half + (c + 0.5) * 2.0 * x_half / cols
                p_top = Vector((xc, y_ridge + (y_eave - y_ridge) * t_top, z_ridge + (z_eave - z_ridge) * t_top)) + n * off
                p_bot = Vector((xc, y_ridge + (y_eave - y_ridge) * t_bot, z_ridge + (z_eave - z_ridge) * t_bot)) + n * off
                add_curved_tile(objs, "roof_tile", p_top, p_bot, tile_w, _tile_mat(r, c, mats), n,
                                thickness=tile_thick, arc_segs=arc_segs)
        # bargeboards along the gable ends
        if bargeboards:
            for sx in (-1, 1):
                p0 = Vector((sx * (x_half + 0.01), y_eave, z_eave + 0.02))
                p1 = Vector((sx * (x_half + 0.01), y_ridge, z_ridge + 0.02))
                objs.append(beam_box("bargeboard", p0, p1, 0.09, 0.24, "wood", bevel=0.015))
        # rafters under the eave
        if rafters:
            for k in range(rafters):
                xr = -x_half + 0.25 + (2.0 * x_half - 0.5) * k / max(1, rafters - 1)
                p0 = Vector((xr, y_eave + 0.05, z_eave - 0.10))
                p1 = Vector((xr, y_eave + (y_ridge - y_eave) * 0.22, z_eave + (z_ridge - z_eave) * 0.22 - 0.10))
                objs.append(beam_box("rafter", p0, p1, 0.08, 0.10, "wood", bevel=0.012))
    # ridge tiles along X
    off_ridge = 0.040 + (rows - 1) * 0.008 + 0.015
    n_r = max(2, int(round((2.0 * x_half + 0.16) / 0.55)))
    seg = (2.0 * x_half + 0.16) / n_r
    for k in range(n_r):
        x0 = -x_half - 0.08 + k * seg
        p_top = Vector((x0, y_ridge, z_ridge + off_ridge))
        p_bot = Vector((x0 + seg * 1.08, y_ridge, z_ridge + off_ridge))
        add_curved_tile(objs, "ridge_tile", p_top, p_bot, 0.30, ridge_mat, (0, 0, 1), sag=0.14,
                        thickness=0.035, arc_segs=4)
    if finials:
        for sx in (-1, 1):
            fx = sx * (x_half + 0.06)
            fz = z_ridge + off_ridge + 0.06
            objs.append(cyl("finial_base", 0.11 * finial_scale, 0.09 * finial_scale, 0.10 * finial_scale,
                            (fx, y_ridge, fz), ridge_mat, sides=8, bevel=0.012))
            objs.append(uvsphere("finial_pot", 0.115 * finial_scale, (fx, y_ridge, fz + 0.17 * finial_scale),
                                 ridge_mat, segs=10, rings=6, scale=(1.0, 1.0, 0.85)))
            objs.append(cyl("finial_spike", 0.055 * finial_scale, 0.0, 0.26 * finial_scale,
                            (fx, y_ridge, fz + 0.25 * finial_scale), finial_mat, sides=8, bevel=0.0))


def add_tiled_hipped_roof(objs, x_eave, y_front, y_back, x_ridge, z_eave, z_ridge,
                          rows_front=5, cols_front=9, rows_side=4, cols_side=5,
                          mats=("terracotta", "terracotta", "terracotta_light", "terracotta", "terracotta_light"),
                          ridge_mat="terracotta_dark", finial_mat="gold", finials=True, finial_scale=1.0,
                          fascia=True, tile_thick=0.03, arc_segs=4):
    """Hipped roof with a base deck, individual curved tiles on all four slopes, ridge tiles,
    hip tiles, fascia boards and finials."""
    y_ridge = (y_front + y_back) / 2.0
    # front and back slopes (trapezoids)
    for side, y_eave in (("front", y_front), ("back", y_back)):
        dy = y_ridge - y_eave
        dz = z_ridge - z_eave
        L = math.hypot(dy, dz)
        sgn = 1.0 if dy > 0 else -1.0
        n = Vector((0.0, -dz * sgn / L, abs(dy) / L))
        # deck
        a = Vector((-x_eave, y_eave, z_eave))
        b = Vector((x_eave, y_eave, z_eave))
        c = Vector((x_ridge, y_ridge, z_ridge))
        d = Vector((-x_ridge, y_ridge, z_ridge))
        objs.append(slab_quad("roof_deck", a, b, c, d, n, 0.10, "terracotta_dark"))
        tile_w = 2.0 * x_eave / cols_front * 1.10
        for r in range(rows_front):
            t_top = r / rows_front
            t_bot = min(1.0, (r + 1) / rows_front + 0.07)
            off = 0.040 + (rows_front - 1 - r) * 0.008
            for c in range(cols_front):
                xe = -x_eave + (c + 0.5) * 2.0 * x_eave / cols_front
                xr = xe * (x_ridge / x_eave)
                p_ridge = Vector((xr, y_ridge, z_ridge))
                p_eave = Vector((xe, y_eave, z_eave))
                p_top = p_ridge.lerp(p_eave, t_top) + n * off
                p_bot = p_ridge.lerp(p_eave, t_bot) + n * off
                add_curved_tile(objs, "roof_tile", p_top, p_bot, tile_w, _tile_mat(r, c, mats), n,
                                thickness=tile_thick, arc_segs=arc_segs)
    # side slopes (triangles)
    for sx in (-1, 1):
        dx = x_ridge - x_eave
        dz = z_ridge - z_eave
        L = math.hypot(dx, dz)
        n = Vector((sx * dz / L, 0.0, -dx / L))
        # deck triangle
        a = Vector((sx * x_eave, y_front, z_eave))
        b = Vector((sx * x_eave, y_back, z_eave))
        c = Vector((sx * x_ridge, y_ridge, z_ridge))
        objs.append(make_obj("roof_deck_tri", [tuple(a), tuple(b), tuple(c), tuple(a - n * 0.10), tuple(b - n * 0.10), tuple(c - n * 0.10)],
                             [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "terracotta_dark", smooth=True))
        tile_w = (y_back - y_front) / cols_side * 1.10
        for r in range(rows_side):
            t_top = r / rows_side
            t_bot = min(1.0, (r + 1) / rows_side + 0.08)
            off = 0.040 + (rows_side - 1 - r) * 0.008
            for c in range(cols_side):
                ye = y_front + (c + 0.5) * (y_back - y_front) / cols_side
                p_ridge = Vector((sx * x_ridge, y_ridge, z_ridge))
                p_eave = Vector((sx * x_eave, ye, z_eave))
                p_top = p_ridge.lerp(p_eave, t_top) + n * off
                p_bot = p_ridge.lerp(p_eave, t_bot) + n * off
                add_curved_tile(objs, "roof_tile", p_top, p_bot, tile_w, _tile_mat(r, c + 2, mats), n,
                                thickness=tile_thick, arc_segs=arc_segs)
    # ridge tiles along X
    off_ridge = 0.040 + (rows_front - 1) * 0.008 + 0.015
    n_r = max(2, int(round((2.0 * x_ridge + 0.20) / 0.55)))
    seg = (2.0 * x_ridge + 0.20) / n_r
    for k in range(n_r):
        x0 = -x_ridge - 0.10 + k * seg
        p_top = Vector((x0, y_ridge, z_ridge + off_ridge))
        p_bot = Vector((x0 + seg * 1.08, y_ridge, z_ridge + off_ridge))
        add_curved_tile(objs, "ridge_tile", p_top, p_bot, 0.30, ridge_mat, (0, 0, 1), sag=0.14,
                        thickness=0.035, arc_segs=4)
    # hip tiles from ridge ends to eave corners
    for sx in (-1, 1):
        for sy, y_eave in ((-1, y_front), (1, y_back)):
            p_ridge = Vector((sx * (x_ridge + 0.02), y_ridge, z_ridge + off_ridge + 0.02))
            p_eave = Vector((sx * (x_eave + 0.04), y_eave + sy * 0.04, z_eave + 0.06))
            n_hip = 3
            for k in range(n_hip):
                a = p_ridge.lerp(p_eave, k / n_hip)
                b = p_ridge.lerp(p_eave, (k + 1) / n_hip + 0.03)
                add_curved_tile(objs, "hip_tile", a, b, 0.26, ridge_mat, (sx * 0.5, sy * 0.5, 1.0), sag=0.12,
                                thickness=0.03, arc_segs=4)
    # fascia boards along the eaves
    if fascia:
        for sy, y_eave in ((-1, y_front), (1, y_back)):
            objs.append(beam_box("fascia", (-x_eave - 0.02, y_eave, z_eave - 0.02), (x_eave + 0.02, y_eave, z_eave - 0.02),
                                 0.08, 0.16, "wood", bevel=0.012))
        for sx in (-1, 1):
            objs.append(beam_box("fascia_side", (sx * x_eave, y_front - 0.02, z_eave - 0.02), (sx * x_eave, y_back + 0.02, z_eave - 0.02),
                                 0.08, 0.16, "wood", bevel=0.012))
    if finials:
        for sx in (-1, 1):
            fx = sx * (x_ridge + 0.12)
            fz = z_ridge + off_ridge + 0.06
            objs.append(cyl("finial_base", 0.11 * finial_scale, 0.09 * finial_scale, 0.10 * finial_scale,
                            (fx, y_ridge, fz), ridge_mat, sides=8, bevel=0.012))
            objs.append(uvsphere("finial_pot", 0.115 * finial_scale, (fx, y_ridge, fz + 0.17 * finial_scale),
                                 ridge_mat, segs=10, rings=6, scale=(1.0, 1.0, 0.85)))
            objs.append(cyl("finial_spike", 0.055 * finial_scale, 0.0, 0.26 * finial_scale,
                            (fx, y_ridge, fz + 0.25 * finial_scale), finial_mat, sides=8, bevel=0.0))


def add_brick_patch(objs, corner, width, height, facing="-Y", plaster_mat="limewash", seed=0,
                    courses=4, cols=3, brick_mats=("brick", "terracotta", "brick", "terracotta_light")):
    """Cracked plaster patch showing brick courses. corner = (x, y, z) bottom-centre on the wall."""
    cx, cy, cz = corner
    if facing == "-Y":
        u, n = Vector((1, 0, 0)), Vector((0, -1, 0))
    elif facing == "+X":
        u, n = Vector((0, 1, 0)), Vector((1, 0, 0))
    else:  # -X
        u, n = Vector((0, -1, 0)), Vector((-1, 0, 0))
    base = Vector((cx, cy, cz))
    # dark mortar backing
    bw = width / cols
    bh = height / courses
    back_c = base + Vector((0, 0, height / 2.0)) + n * 0.004
    if facing == "-Y":
        objs.append(box("brick_back", (width * 1.04, 0.02, height * 1.04), tuple(back_c), "terracotta_dark", bevel=0.0))
    else:
        objs.append(box("brick_back", (0.02, width * 1.04, height * 1.04), tuple(back_c), "terracotta_dark", bevel=0.0))
    # individual bricks
    for r in range(courses):
        offset = 0.5 * bw if r % 2 else 0.0
        for c in range(cols + 1):
            h = math.sin((r * 7 + c * 13 + seed * 3) * 1.7) * 43758.5453
            h = h - math.floor(h)
            if h < 0.12:
                continue
            uu = -width / 2.0 + (c + 0.5) * bw - offset * 0.5
            if uu < -width / 2.0 + 0.02 or uu > width / 2.0 - 0.02:
                continue
            ww = bw * (0.86 + 0.08 * h)
            hh = bh * 0.80
            zz = cz + (r + 0.5) * bh
            depth = 0.035 + 0.015 * h
            mat = brick_mats[(r * 3 + c + seed) % len(brick_mats)]
            ctr = base + u * uu + Vector((0, 0, (r + 0.5) * bh - height / 2.0)) + n * (depth / 2.0 + 0.012)
            if facing == "-Y":
                objs.append(box("brick", (ww, depth, hh), tuple(ctr), mat, bevel=0.008))
            else:
                objs.append(box("brick", (depth, ww, hh), tuple(ctr), mat, bevel=0.008))
    # jagged plaster chunks around the edges
    for k in range(5):
        h = math.sin((k * 17 + seed * 5) * 2.3) * 43758.5453
        h = h - math.floor(h)
        h2 = math.sin((k * 29 + seed * 7) * 1.1) * 43758.5453
        h2 = h2 - math.floor(h2)
        uu = (h - 0.5) * width * 1.15
        zz = (h2 - 0.5) * height * 1.15
        cw = 0.10 + 0.10 * h2
        ch = 0.08 + 0.10 * h
        ctr = base + u * uu + Vector((0, 0, zz)) + n * 0.035
        if facing == "-Y":
            objs.append(box("plaster_chunk", (cw, 0.05, ch), tuple(ctr), plaster_mat, rot=(0, 0.3 * (h - 0.5), 0), bevel=0.012))
        else:
            objs.append(box("plaster_chunk", (0.05, cw, ch), tuple(ctr), plaster_mat, rot=(0.3 * (h - 0.5), 0, 0), bevel=0.012))


def add_garland(objs, p0, p1, sag=0.35, leaves=18, flowers=3, leaf_size=0.095, flower_r=0.055,
                leaf_mats=("leaf", "leaf_dark", "leaf_light"), flower_mats=("marigold", "turmeric")):
    """Hanging mango-leaf garland with marigold flowers between p0 and p1."""
    p0, p1 = Vector(p0), Vector(p1)
    n = leaves
    # string
    pts = []
    for i in range(n + 1):
        t = i / n
        p = p0.lerp(p1, t)
        p.z -= sag * math.sin(t * math.pi)
        pts.append(p)
    # thin string ribbon along the swag (2 rows, double-sided)
    sv = []
    for i, p in enumerate(pts):
        sv.append((p.x, p.y, p.z + 0.012))
        sv.append((p.x, p.y, p.z - 0.012))
    sf = []
    for i in range(n):
        a = i * 2
        b = (i + 1) * 2
        sf.append((a, b, b + 1, a + 1))
    objs.append(make_obj("garland_string", sv, sf, "sack_dark", recalc=False, flat=True))
    # leaves (folded quads, double-sided)
    for i in range(n):
        t = (i + 0.5) / n
        p = p0.lerp(p1, t)
        p.z -= sag * math.sin(t * math.pi)
        mat = leaf_mats[i % len(leaf_mats)]
        ang = (i * 2.399) % (2.0 * math.pi)
        # leaf points mostly downward with a slight sideways twist
        dx = math.cos(ang) * 0.35
        dy = -0.25 - 0.15 * math.sin(ang)
        L = leaf_size * (0.85 + 0.3 * ((i * 7) % 5) / 4.0)
        w = L * 0.42
        tip = p + Vector((dx * L, dy * L, -L * 1.15))
        side = Vector((w, 0.02, 0.0))
        mid = p.lerp(tip, 0.45) + Vector((0, -0.02, 0.0))
        v = [tuple(p), tuple(mid + side), tuple(tip), tuple(mid - side), tuple(mid + Vector((0, -0.025, 0.0)))]
        f = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
        objs.append(make_obj("mango_leaf", v, f, mat, recalc=False, flat=True))
    # marigold flowers
    for k in range(flowers):
        t = (k + 0.5) / flowers
        p = p0.lerp(p1, t)
        p.z -= sag * math.sin(t * math.pi) + 0.035
        mat = flower_mats[k % len(flower_mats)]
        objs.append(uvsphere("marigold", flower_r, tuple(p), mat, segs=7, rings=4, scale=(1.0, 1.0, 0.9)))
        objs.append(uvsphere("marigold_top", flower_r * 0.55, tuple(p + Vector((0, -0.02, 0.02))), "gold",
                             segs=5, rings=3))


def add_tulsi(objs, loc, scale=1.0, pot_mat="terracotta", pedestal=True, pedestal_mat="stone_dark"):
    """Tulsi pot on a small stone pedestal with a leafy plant."""
    x, y, z = loc
    s = scale
    if pedestal:
        objs.append(box("tulsi_pedestal", (0.36 * s, 0.36 * s, 0.30 * s), (x, y, z + 0.15 * s), pedestal_mat, bevel=0.03, bevel_segments=1))
        objs.append(box("tulsi_pedestal_top", (0.40 * s, 0.40 * s, 0.05 * s), (x, y, z + 0.32 * s), "stone", bevel=0.015))
        z += 0.345 * s
    # pot (lathe profile)
    specs = [(0.0, 0.13, 0.13), (0.08, 0.20, 0.20), (0.20, 0.23, 0.23), (0.32, 0.18, 0.18), (0.38, 0.17, 0.17), (0.42, 0.20, 0.20)]
    rings = []
    for (zz, rx, ry) in specs:
        rings.append(ellipse_ring(x, y, z + zz * s, rx * s, ry * s, n=14))
    objs.append(loft("tulsi_pot", rings, pot_mat, cap_start=True, cap_end=False))
    objs.append(cyl("tulsi_soil", 0.165 * s, 0.165 * s, 0.03 * s, (x, y, z + 0.39 * s), "wood", sides=12, bevel=0.0))
    # stem + leaves
    top = Vector((x, y, z + 0.95 * s))
    objs.append(capsule("tulsi_stem", (x, y, z + 0.40 * s), top, 0.022 * s, 0.014 * s, "leaf_dark", sides=6, cap_rings=2, body_rings=2))
    for k in range(8):
        a = k * 2.399
        hh = 0.46 + 0.42 * ((k * 5) % 7) / 6.0
        rr = 0.10 + 0.16 * ((k * 3) % 5) / 4.0
        p = Vector((x + math.cos(a) * rr * s, y + math.sin(a) * rr * s, z + hh * s))
        mat = ("leaf", "leaf_light", "leaf_dark")[k % 3]
        objs.append(uvsphere("tulsi_leaf", 0.078 * s, tuple(p), mat, segs=6, rings=4, scale=(1.0, 0.55, 0.85),
                             rot=(0.3 * math.sin(a), 0.3 * math.cos(a), a)))


def add_string_cot(objs, loc, rot_z=0.0, length=1.65, width=0.72, height=0.46, frame_mat="wood",
                   weave_mat="sack", weave_dark="sack_dark", pillow=True, pillow_mat="limewash"):
    """Woven string cot (charpai) with turned legs, frame, woven bed and bolster."""
    lx, ly, lz = loc
    c, s = math.cos(rot_z), math.sin(rot_z)

    def T(px, py, pz):
        return Vector((lx + px * c - py * s, ly + px * s + py * c, lz + pz))

    hl, hw = length / 2.0, width / 2.0
    # legs (4) with slight taper
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (hl - 0.10), sy * (hw - 0.08)
            objs.append(tapered_box("cot_leg", 0.085, 0.085, 0.065, 0.065, height, tuple(T(px, py, 0.0)), frame_mat,
                                    rot=(0, 0, rot_z), bevel=0.015))
            objs.append(uvsphere("cot_leg_cap", 0.055, tuple(T(px, py, height + 0.01)), frame_mat, segs=6, rings=4,
                                 scale=(1.0, 1.0, 0.6)))
    # frame rails
    for sy in (-1, 1):
        objs.append(beam_box("cot_rail", T(-hl, sy * hw, height - 0.04), T(hl, sy * hw, height - 0.04), 0.075, 0.09, frame_mat, bevel=0.015))
    for sx in (-1, 1):
        objs.append(beam_box("cot_rail", T(sx * hl, -hw, height - 0.04), T(sx * hl, hw, height - 0.04), 0.075, 0.09, frame_mat, bevel=0.015))
    # woven bed panel
    objs.append(box("cot_bed", (length - 0.10, width - 0.06, 0.035), tuple(T(0, 0, height - 0.005)), weave_mat,
                    rot=(0, 0, rot_z), bevel=0.012))
    # weave strips (raised bands)
    for k in range(3):
        px = -hl + 0.24 + k * (length - 0.48) / 2.0
        objs.append(box("cot_weave", (0.035, width - 0.08, 0.022), tuple(T(px, 0, height + 0.02)), weave_dark,
                        rot=(0, 0, rot_z), bevel=0.008))
    for k in range(2):
        py = -hw + 0.20 + k * (width - 0.40)
        objs.append(box("cot_weave", (length - 0.14, 0.035, 0.022), tuple(T(0, py, height + 0.022)), weave_dark,
                        rot=(0, 0, rot_z), bevel=0.008))
    if pillow:
        # bolster lying across the cot near one end
        objs.append(capsule("cot_bolster", T(-hl + 0.24, -hw + 0.16, height + 0.10), T(-hl + 0.24, hw - 0.16, height + 0.10),
                            0.095, 0.095, pillow_mat, sides=10, cap_rings=2, body_rings=1))


def add_firewood(objs, loc, rot_z=0.0, rows=(4, 3, 2, 1), log_len=0.62, log_r=0.075, mats=("wood_light", "wood_mid", "wood")):
    """Neat stack of split logs with lighter cut ends."""
    lx, ly, lz = loc
    c, s = math.cos(rot_z), math.sin(rot_z)

    def T(px, py, pz):
        return Vector((lx + px * c - py * s, ly + px * s + py * c, lz + pz))

    for r, count in enumerate(rows):
        z = log_r + r * log_r * 1.72
        for k in range(count):
            py = (k - (count - 1) / 2.0) * (log_r * 2.05)
            mat = mats[(r + k) % len(mats)]
            # log along local X
            p0 = T(-log_len / 2.0, py, z)
            p1 = T(log_len / 2.0, py, z)
            objs.append(beam_cyl("fire_log", p0, p1, log_r, log_r * 0.95, mat, sides=6, cap=True, bevel=0.0))
            # cut ends (lighter discs)
            for sx in (-1, 1):
                pe = T(sx * (log_len / 2.0 + 0.005), py, z)
                objs.append(cyl("fire_end", log_r * 0.82, log_r * 0.82, 0.02, tuple(pe - Vector((0, 0, 0.01))), "sack",
                                sides=6, rot=(0, math.pi / 2.0, rot_z), bevel=0.0))


def add_wall_lamp(objs, loc, facing="-Y", scale=1.0, arm=0.28):
    """Brass wall-mounted oil lamp with a turmeric flame."""
    x, y, z = loc
    s = scale
    if facing == "-Y":
        n = Vector((0, -1, 0))
        u = Vector((1, 0, 0))
    elif facing == "+X":
        n = Vector((1, 0, 0))
        u = Vector((0, 1, 0))
    else:
        n = Vector((-1, 0, 0))
        u = Vector((0, -1, 0))
    base = Vector((x, y, z))
    # backplate
    if facing == "-Y":
        objs.append(box("lamp_plate", (0.14 * s, 0.03 * s, 0.20 * s), tuple(base + n * 0.015 * s), "gold", bevel=0.012))
    else:
        objs.append(box("lamp_plate", (0.03 * s, 0.14 * s, 0.20 * s), tuple(base + n * 0.015 * s), "gold", bevel=0.012))
    # curved arm (two segments)
    p0 = base + n * 0.03 * s + Vector((0, 0, 0.02 * s))
    p1 = base + n * (arm * 0.55 * s) + Vector((0, 0, 0.10 * s))
    p2 = base + n * (arm * s) + Vector((0, 0, 0.04 * s))
    objs.append(capsule("lamp_arm_a", p0, p1, 0.022 * s, 0.020 * s, "gold", sides=8, cap_rings=2, body_rings=1))
    objs.append(capsule("lamp_arm_b", p1, p2, 0.020 * s, 0.018 * s, "gold", sides=8, cap_rings=2, body_rings=1))
    # oil bowl
    bowl_c = p2 + Vector((0, 0, 0.02 * s))
    specs = [(0.0, 0.035, 0.035), (0.03, 0.075, 0.075), (0.07, 0.105, 0.105), (0.095, 0.10, 0.10)]
    rings = []
    for (zz, rx, ry) in specs:
        rings.append(ellipse_ring(bowl_c.x, bowl_c.y, bowl_c.z + zz * s, rx * s, ry * s, n=12))
    objs.append(loft("lamp_bowl", rings, "gold", cap_start=True, cap_end=False))
    # flame (teardrop)
    objs.append(uvsphere("lamp_flame", 0.045 * s, tuple(bowl_c + Vector((0, 0, 0.15 * s))), "turmeric",
                         segs=8, rings=5, scale=(0.75, 0.75, 1.35)))


def add_carved_pillar(objs, x, y, z0, z1, mat="wood", light_mat="wood_light", base_mat="stone_dark",
                      sides=12, capital=True):
    """Lathe-turned wooden pillar on a square stone base with carved rings and capital."""
    h = z1 - z0
    # stone base
    objs.append(box("pillar_plinth", (0.36, 0.36, 0.16), (x, y, z0 + 0.08), base_mat, bevel=0.03, bevel_segments=1))
    objs.append(box("pillar_plinth_top", (0.30, 0.30, 0.06), (x, y, z0 + 0.19), "stone", bevel=0.015))
    zb = z0 + 0.22
    # base mouldings
    objs.append(cyl("pillar_base_lo", 0.15, 0.13, 0.10, (x, y, zb), mat, sides=sides, bevel=0.02))
    objs.append(torus("pillar_ring_lo", 0.125, 0.030, (x, y, zb + 0.11), light_mat, major_segs=10, minor_segs=4))
    # shaft with gentle entasis
    shaft_h = h - 0.22 - 0.42
    specs = [(0.0, 0.105), (0.25, 0.112), (0.55, 0.108), (0.80, 0.098), (1.0, 0.092)]
    rings = []
    for (t, r) in specs:
        rings.append(ellipse_ring(x, y, zb + 0.14 + t * shaft_h, r, r, n=sides))
    objs.append(loft("pillar_shaft", rings, mat, cap_start=True, cap_end=True))
    # neck rings + capital (neck is part of the capital loft)
    zc = zb + 0.14 + shaft_h
    objs.append(torus("pillar_ring_hi", 0.10, 0.028, (x, y, zc + 0.02), light_mat, major_segs=10, minor_segs=4))
    cap_rings = [ellipse_ring(x, y, zc + 0.05, 0.095, 0.095, n=sides),
                 ellipse_ring(x, y, zc + 0.12, 0.115, 0.115, n=sides),
                 ellipse_ring(x, y, zc + 0.17, 0.145, 0.145, n=sides)]
    objs.append(loft("pillar_neck", cap_rings, mat, cap_start=True, cap_end=True))
    if capital:
        objs.append(box("pillar_abacus", (0.34, 0.34, 0.08), (x, y, zc + 0.21), mat, bevel=0.02))
        # small corbel brackets on the sides
        for sx in (-1, 1):
            objs.append(beam_box("pillar_corbel", (x + sx * 0.10, y, zc + 0.10), (x + sx * 0.24, y, zc + 0.24),
                                 0.10, 0.10, light_mat, bevel=0.015))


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
