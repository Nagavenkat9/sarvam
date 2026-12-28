"""Verify every exported .glb in game/models (all 53 high-detail models).

Run:  blender --background --factory-startup --python blender/scripts/verify_models.py

For each model:
  * file exists, is larger than 5 KB and smaller than 3 MB
  * GLB JSON has no images / textures (flat colours + vertex colours only)
  * every primitive has a COLOR_0 vertex-colour attribute
  * re-import the .glb into Blender and count triangles from the imported mesh
  * check triangle limit, object names, bounds, and that grain_store has a child
    node called "door"
Writes blender/verify_report.json and prints a table.
"""

import bpy
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C

# High-detail limits: small prop 2,500; character 12,000; house 15,000;
# hero building 25,000; tree 12,000; each .glb < 3 MB.
EXPECTED = [
    # name, triangle limit, kind
    # --- Level 1: records office ---
    ("office", 15000, "house"),
    ("map_table", 2500, "small prop"),
    ("scroll_shelf", 2500, "small prop"),
    ("old_map", 2500, "small prop"),
    # --- Level 2: village houses + hero granary ---
    ("house_tile_a", 15000, "house"),
    ("house_tile_b", 15000, "house"),
    ("porch_avva", 15000, "house front"),
    ("grain_store", 25000, "hero building"),
    # --- Level 2: nature + cart ---
    ("banyan", 12000, "tree"),
    ("palm", 12000, "tree"),
    ("banana", 12000, "tree"),
    ("cart_bullock", 2500, "prop"),
    # --- Level 2: bridges + stepwell ---
    ("bridge_fixed", 15000, "structure"),
    ("bridge_broken", 15000, "structure"),
    ("stepwell", 15000, "structure"),
    # --- Level 3: canal gate ---
    ("canal_gate", 25000, "hero building"),
    ("trench", 15000, "structure"),
    ("trench_props", 15000, "structure"),
    ("clay_gate", 2500, "small prop"),
    ("clay_gate_broken", 2500, "small prop"),
    ("clay_bank", 2500, "small prop"),
    ("water_pot", 2500, "small prop"),
    ("writing_seat", 2500, "small prop"),
    # --- small scenery ---
    ("grass_clump", 2500, "small prop"),
    ("flower_bush", 2500, "small prop"),
    ("rock_a", 2500, "small prop"),
    ("rock_b", 2500, "small prop"),
    ("reeds", 2500, "small prop"),
    ("well_pulley", 2500, "small prop"),
    ("string_cot", 2500, "small prop"),
    ("hen", 2500, "small prop"),
    ("goat", 2500, "small prop"),
    ("resting_bullock", 2500, "small prop"),
    ("clothes_line", 2500, "small prop"),
    ("firewood", 2500, "small prop"),
    ("basket_grain", 2500, "small prop"),
    ("diya_lamp", 2500, "small prop"),
    ("signpost", 2500, "small prop"),
    ("small_boat", 2500, "small prop"),
    ("fence", 2500, "small prop"),
    ("pots", 2500, "small prop"),
    ("haystack", 2500, "small prop"),
    ("market_stall", 2500, "small prop"),
    # --- people ---
    ("hero", 12000, "character"),
    ("farmer", 12000, "character"),
    ("merchant", 12000, "character"),
    ("old_woman", 12000, "character"),
    ("minister", 12000, "character"),
    ("clerk", 12000, "character"),
    ("foreman", 12000, "character"),
    ("builder", 12000, "character"),
    ("old_man", 12000, "character"),
    ("worker", 12000, "character"),
]

MIN_BYTES = 5 * 1024
MAX_BYTES = 3 * 1024 * 1024


def read_glb_json(path):
    with open(path, "rb") as fh:
        magic, version, length = struct.unpack("<4sII", fh.read(12))
        if magic != b"glTF":
            raise ValueError("not a GLB file")
        chunk_len, chunk_type = struct.unpack("<I4s", fh.read(8))
        if chunk_type != b"JSON":
            raise ValueError("first chunk is not JSON")
        return json.loads(fh.read(chunk_len).decode("utf-8"))


def import_and_count(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    tris = 0
    for o in meshes:
        for p in o.data.polygons:
            tris += len(p.vertices) - 2
    objs = []
    for o in bpy.context.scene.objects:
        objs.append({
            "name": o.name,
            "type": o.type,
            "parent": o.parent.name if o.parent else None,
            "location": [round(v, 3) for v in o.location],
            "rotation": [round(v, 4) for v in o.rotation_euler],
            "scale": [round(v, 4) for v in o.scale],
            "tris": sum(len(p.vertices) - 2 for p in o.data.polygons) if o.type == "MESH" else 0,
        })
    # Bounds in Godot axes (x, y=up, z=-blender_y) from imported world-space vertices
    pts = []
    for o in meshes:
        mw = o.matrix_world
        for v in o.data.vertices:
            pts.append(mw @ v.co)
    if pts:
        lo = (min(p.x for p in pts), min(p.z for p in pts), min(-p.y for p in pts))
        hi = (max(p.x for p in pts), max(p.z for p in pts), max(-p.y for p in pts))
        godot_bounds = [[round(v, 3) for v in lo], [round(v, 3) for v in hi]]
    else:
        godot_bounds = None
    mats = sorted({m.name for o in meshes for m in o.data.materials if m})
    return tris, objs, godot_bounds, mats


def main():
    report = {"min_bytes": MIN_BYTES, "max_bytes": MAX_BYTES, "models": {}, "ok": True}
    print("=" * 100)
    print("%-18s %9s %6s %6s %-6s %-28s %s" % ("model", "bytes", "tris", "limit", "check", "objects", "notes"))
    print("-" * 100)
    for name, limit, kind in EXPECTED:
        path = os.path.join(C.MODELS_DIR, name + ".glb")
        entry = {"kind": kind, "limit": limit, "ok": True, "errors": []}
        if not os.path.exists(path):
            entry["ok"] = False
            entry["errors"].append("missing file")
            report["models"][name] = entry
            report["ok"] = False
            print("%-18s MISSING" % name)
            continue
        size = os.path.getsize(path)
        entry["bytes"] = size
        if size <= MIN_BYTES:
            entry["ok"] = False
            entry["errors"].append("file is %d bytes (<= 5 KB)" % size)
        if size >= MAX_BYTES:
            entry["ok"] = False
            entry["errors"].append("file is %d bytes (>= 3 MB)" % size)
        # GLB JSON checks
        try:
            gltf = read_glb_json(path)
            entry["gltf_nodes"] = [n.get("name") for n in gltf.get("nodes", [])]
            entry["gltf_meshes"] = len(gltf.get("meshes", []))
            entry["gltf_materials"] = [m.get("name") for m in gltf.get("materials", [])]
            entry["gltf_images"] = len(gltf.get("images", []))
            entry["gltf_textures"] = len(gltf.get("textures", []))
            if entry["gltf_images"] or entry["gltf_textures"]:
                entry["ok"] = False
                entry["errors"].append("contains image/texture data")
            # Vertex colours (COLOR_0) must survive export on every primitive
            prims = [pr for m in gltf.get("meshes", []) for pr in m.get("primitives", [])]
            entry["gltf_primitives"] = len(prims)
            entry["color0_primitives"] = sum(1 for pr in prims if "COLOR_0" in pr.get("attributes", {}))
            entry["has_color0"] = bool(prims) and entry["color0_primitives"] == len(prims)
            if not entry["has_color0"]:
                entry["ok"] = False
                entry["errors"].append("COLOR_0 missing on %d/%d primitives" % (
                    len(prims) - entry["color0_primitives"], len(prims)))
            if name == "grain_store":
                nodes = gltf.get("nodes", [])
                by_name = {n.get("name"): i for i, n in enumerate(nodes)}
                door_idx = by_name.get("door")
                root_idx = by_name.get("grain_store")
                entry["door_node_index"] = door_idx
                entry["door_parent_is_root"] = (
                    door_idx is not None and root_idx is not None
                    and door_idx in nodes[root_idx].get("children", [])
                )
                if door_idx is None:
                    entry["ok"] = False
                    entry["errors"].append("no node named 'door'")
                elif not entry["door_parent_is_root"]:
                    entry["ok"] = False
                    entry["errors"].append("'door' is not a child of 'grain_store'")
                if door_idx is not None and "mesh" not in nodes[door_idx]:
                    entry["ok"] = False
                    entry["errors"].append("'door' node has no mesh")
        except Exception as exc:
            entry["ok"] = False
            entry["errors"].append("GLB JSON parse failed: %r" % (exc,))
        # Blender re-import + triangle count
        try:
            tris, objs, gb, mats = import_and_count(path)
            entry["tris"] = tris
            entry["objects"] = objs
            entry["godot_bounds"] = gb
            entry["materials"] = mats
            if tris > limit:
                entry["ok"] = False
                entry["errors"].append("triangles %d > limit %d" % (tris, limit))
            if name == "grain_store":
                door = next((o for o in objs if o["name"] == "door"), None)
                root = next((o for o in objs if o["name"] == "grain_store"), None)
                entry["door_imported"] = door
                entry["door_child_of_root"] = bool(door and root and door["parent"] == root["name"])
                if not entry["door_child_of_root"]:
                    entry["ok"] = False
                    entry["errors"].append("imported 'door' is not a child of 'grain_store'")
                if not door or door["tris"] <= 0:
                    entry["ok"] = False
                    entry["errors"].append("imported 'door' has no triangles")
            # Mesh objects should have identity rotation/scale (door may have a translation)
            for o in objs:
                if o["type"] != "MESH":
                    continue
                if any(abs(r) > 1e-3 for r in o["rotation"]) or any(abs(s - 1.0) > 1e-3 for s in o["scale"]):
                    entry["ok"] = False
                    entry["errors"].append("object %s has unapplied rotation/scale" % o["name"])
        except Exception as exc:
            entry["ok"] = False
            entry["errors"].append("Blender import failed: %r" % (exc,))
        if not entry["ok"]:
            report["ok"] = False
        report["models"][name] = entry
        objs_txt = ",".join(o["name"] for o in entry.get("objects", []))
        print("%-18s %9d %6s %6d %-6s %-28s %s" % (
            name, size, entry.get("tris", "?"), limit, "OK" if entry["ok"] else "FAIL",
            objs_txt, "; ".join(entry["errors"])))
    # Extra .glb files in game/models?
    actual = sorted(f[:-4] for f in os.listdir(C.MODELS_DIR) if f.lower().endswith(".glb"))
    expected_names = sorted(n for n, _, _ in EXPECTED)
    extra = [n for n in actual if n not in expected_names]
    missing = [n for n in expected_names if n not in actual]
    report["extra_glb"] = extra
    report["missing_glb"] = missing
    if extra or missing:
        report["ok"] = False
    print("-" * 100)
    print("glb files:", len(actual), "| extra:", extra, "| missing:", missing)
    print("RESULT:", "ALL CHECKS PASSED" if report["ok"] else "FAILURES PRESENT")
    out = os.path.join(C.BLENDER_DIR, "verify_report.json")
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=2)
    print("Report written to", out)
    if not report["ok"]:
        sys.exit(1)


if __name__ == "__main__":
    main()
