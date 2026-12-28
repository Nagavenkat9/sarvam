# WHO BROKE YOU — Level 2 models (Blender)

All Level 2 models are built **by script, headless** (`blender --background --python`), with flat
colours only (no image textures) and a small shared palette. Blender 5.2.0 LTS was used
(`C:\blender\blender.exe`).

## Rebuild everything

```powershell
# 1. Build + export + render previews for the 11 village models (also saves blender/village.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_village.py

# 2. Build + export + render previews for the 4 people (also saves blender/people.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_people.py

# 3. Re-import every .glb in Blender, count triangles, check sizes and the grain_store door child
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\verify_models.py

# 4. Upscale the 480x270 renders x2 with nearest-neighbour and compose blender/previews/all.png
python blender\scripts\make_previews.py
```

Use `-- --only house_tile_a,grain_store` (after `--python script.py --`) to rebuild a subset.
`make_previews.py` needs normal Python with Pillow; the other scripts run inside Blender's Python.

## Files

```
blender/
  scripts/
    common.py           shared palette, mesh builders, export, preview camera/lighting
    build_village.py    houses, grain_store, bridges, cart, banyan, stepwell, porch_avva, palm, banana
    build_people.py     shared 1.7 m body + hero, farmer, merchant, old_woman
    verify_models.py    re-imports every .glb and checks sizes, triangles, door child, limits
    make_previews.py    nearest-neighbour upscale of *_small.png + contact sheet all.png
  previews/
    <name>.png          960x540 normal render, orthographic, 35 deg down, 45 deg turned
    <name>_small.png    480x270 render upscaled x2 nearest (no smoothing) to 960x540
    all.png             contact sheet (normal + 480x270 x2 side by side, with tri counts)
  village.blend         all 11 village models laid out in a grid + camera/lights
  people.blend          all 4 people side by side + camera/lights
  stats_village.json    build stats (tris, bounds)
  stats_people.json     build stats (tris, bounds)
  verify_report.json    result of verify_models.py (sizes, imported tris, door child, bounds)
```

Exports live in `game/models/<name>.glb` (15 files).

## Conventions

- 1 unit = 1 metre. Blender Z up. Front faces **-Y** in Blender → **+Z** in Godot.
- Origin at the **base centre** (0, 0, 0) for every model, except the two bridges: their origin is
  the **deck-top centre** (z = 0) so they sit flush with the banks when placed at y = 0; their posts
  extend to z = -0.55 into the water.
- Rotation and scale are baked into the vertices: every mesh object has rotation (0, 0, 0) and
  scale (1, 1, 1). The only non-zero object translation is the `door` child of `grain_store`.
- Shared palette (26 flat colours, no textures): terracotta / terracotta_dark / terracotta_light,
  turmeric, gold, indigo / indigo_dark, leaf / leaf_dark / leaf_light, limewash, white, wood /
  wood_light / wood_mid, stone / stone_dark / stone_light, water / water_light, sack / sack_dark,
  skin / skin_dark, hair, grey. All materials are double-sided in glTF (flat leaves, rangoli,
  ripples and the stepwell niche need it).

## Models, triangle counts and footprints

Triangle counts below are from **re-importing each `.glb` into Blender** (`verify_report.json`).

| Model | Kind | Tris | Limit | File bytes | Footprint / notes |
|---|---|---:|---:|---:|---|
| `house_tile_a` | house | 1,068 | 2,000 | 70,032 | 5.0 x 4.0 body, roof 5.6 x 4.6, gable Mangalore roof, porch with 2 pillars, indigo door, white rangoli, side window + gable vent |
| `house_tile_b` | house | 1,328 | 2,000 | 84,760 | 5.0 x 4.0 body, roof 5.6 x 4.6, hipped Mangalore roof, turmeric walls, arched indigo door, white rangoli, side window |
| `grain_store` | hero building | 3,702 | 4,000 | 214,900 | body 8.0 x 4.5, roof 8.8 x 5.1, walls 5.2 m, ridge 8.0 m (8.9 m with finials). Root empty `grain_store` → children `body` (3,330 tris) and `door` (372 tris). **Double door is centred** (2.6 x 3.1 m, opening z 0.5-3.6), base at z = 0.5, origin at its base centre, local position (0, -2.38, 0.5) in Blender = (0, 0.5, 2.38) in Godot. Slide it up 3.1 m to clear the opening (matches the game's `open_store` tween). Thick stone base + 2 steps, 2 shuttered windows, hanging weighing scales, hanging grain sheaf, 11 outside sacks + 5 inside, 4 grain pots. |
| `bridge_broken` | structure | 484 | 2,000 | 30,216 | 2.4 x 3.0, origin at deck-top centre. Two stubs (north 1.2 m, south 0.8 m), 1.0 m gap with hanging planks, broken rail, leaning post, dangling rope. Posts to z = -0.55. |
| `bridge_fixed` | structure | 432 | 2,000 | 27,436 | 2.4 x 3.0, same footprint/posts as broken; full 8-plank deck, 6 posts, top/mid rails, braces. Origin at deck-top centre. |
| `cart_bullock` | prop | 857 | 1,000 | 48,672 | body 1.5 x 1.1, wheels at x = ±0.84 (radius 0.64, 8 spokes), shafts/yoke to z = +1.95 in Godot (front = +Z). No animal. |
| `banyan` | tree | 1,256 | 2,000 | 90,920 | crown 7.0 x 5.9, height 5.6, octagonal 2-tier stone platform, thick trunk + buttress roots, 14 hanging roots, offering pot |
| `stepwell` | structure | 482 | 2,000 | 31,112 | 4.4 x 4.0, height 0.9. Low rim walls (0.72) with corner posts to 0.9; two step rings on **all four sides** descending to a central 2.02 x 1.62 water pool. |
| `porch_avva` | house front | 1,358 | 2,000 | 87,480 | 5.0 x 3.5 body, roof 5.2 x 3.7, porch with 2 pillars, bench, door, window, table + diya, **coiled rope on a peg** on the front wall (x = +1.15), side window + gable vent |
| `palm` | small prop | 249 | 300 | 18,988 | coconut palm, 5.4 m tall, curved trunk, 9 fronds, 3 coconuts |
| `banana` | small prop | 244 | 300 | 16,556 | 2.0 m tall, 2 stems, 9 broad leaves, 5-banana bunch |
| `hero` | character | 688 | 1,500 | 47,804 | 1.70 m, indigo kurta + turmeric trim, white dhoti trousers, shoulder bag on left hip, tilak, friendly face, no moustache |
| `farmer` | character | 816 | 1,500 | 52,296 | 1.70 m, slim, bare chest, turmeric headcloth, white dhoti, turmeric shoulder cloth, moustache |
| `merchant` | character | 1,160 | 1,500 | 75,180 | 1.70 m body + big indigo/turmeric/gold turban (2.06 m total), round belly, gold chain + pendant, indigo vest, sash + gold buckle, curled moustache |
| `old_woman` | character | 760 | 1,500 | 51,684 | 1.68 m with slight stoop, white saree with indigo border, saree veil over the head, white/grey hair in a bun, round soft face, bindi, walking stick |

All 15 `.glb` files are larger than 5 KB (smallest: `banana.glb`, 16,556 bytes). `grain_store.glb`
is 214,900 bytes and contains nodes `grain_store` (empty root) → `body`, `door`; the `door` node is a
child of `grain_store` with a mesh (372 tris) and no images/textures in any `.glb`.

## Integration notes for the Godot scene

- **grain_store**: the root is an empty node `grain_store` with mesh children `body` and `door`.
  `find_child("door")` (or `get_node("grain_store/door")` after instancing) gives the sliding double
  door. Its origin is at its base centre; tween `position.y` from 0.5 to 3.6 (+3.1) to open.
  The store is now **8.0 m wide** (was 7.0) and the **door is centred** at local x = 0 (was at
  x = +2.0), so move the `npc_dhanraj` marker to the centre of the store front if needed. The
  building body stays within 8.0 x 4.5; the roof is 8.8 x 5.1; the two stone steps end at the plaza
  edge (local z = 2.5). The hanging scales and the two door-side pots protrude ~0.1-0.3 m past the
  plaza edge (the scales hang at 2.4-3.9 m height, above the hero).
- **bridges**: origin is the deck-top centre; place at ground level (y = 0) at the span centre
  (village local x = 0, z = 11.5). `bridge_broken` and `bridge_fixed` share the same 2.4 x 3.0
  footprint and post positions, so they swap cleanly.
- **cart_bullock**: front (shafts/yoke) faces +Z in Godot per the convention. The crossing tween
  moves toward -Z, so rotate the cart 180° around Y when it crosses (or flip the model if you prefer
  shafts toward -Z).
- **people**: single mesh each, no bones, no fingers, origin at base centre, facing +Z in Godot.
  The shared body is 1.70 m; the merchant's turban reaches 2.06 m, the old woman stoops to 1.68 m.
- **stepwell**: 4.4 x 4.0 footprint, 0.9 m high, steps on all four sides around a central pool.
- **porch_avva**: rope coil is on the front wall at local x = +1.15 (clear of the right pillar in
  the 3/4 view), table + diya below it.

## Preview camera

`common.render_previews` uses an orthographic camera **tilted 35° down and turned 45°** (camera at
the front-right, looking toward the back-left and down; `rotation_euler = (55°, 0, 45°)` in
Blender). Each model is rendered at 960x540 and again at 480x270 (the game's internal resolution),
then the 480x270 render is upscaled x2 with nearest-neighbour (no smoothing) to 960x540.
`blender/previews/all.png` shows both side by side for all 15 models.

## Improvement rounds

1. **First build + look**: fixed the grain_store export (children were not selected, producing an
   empty 180-byte `.glb`), removed stray gable walls from the hipped-roof house, fixed the porch
   beam poking through the roof, made the bridge rails visible from the front, enlarged the cart
   wheels, reworked the dormer ridge, redesigned the sacks from onion-shaped spheres to tied barrel
   sacks, and made the stepwell steps readable.
2. **Review fixes**: rebuilt `grain_store` as a clearly larger granary (8.0 x 4.5 body, 5.2 m walls,
   8.0 m ridge, thick stone base, centred 2.6 x 3.3 m double door, 11 + 5 sacks, 4 grain pots,
   hanging weighing scales, hanging grain sheaf, gable walls, side window + vent); rebuilt the
   stepwell with steps on all four sides around a central pool; softened all faces (small dark
   eyes, smaller ears, thin brows, small nose, gentle smile, hero clean-shaven); redesigned
   `old_woman` (rounder face, veil set back so no beard shape, white/grey hair bun, slight stoop);
   added side windows/gable vents to the houses and porch; moved the previews to the 35° down /
   45° turned game angle.
3. **Final pass**: pulled the stepwell corner caps inside the 4.4 x 4.0 footprint, pulled the
   door-side grain pots closer to the wall, set the grain-store door/opening height to 3.1 m so the
   game's existing +3.1 m `open_store` tween clears the opening exactly, re-ran `verify_models.py`
   (all 15 pass) and rebuilt the contact sheet.

## What still looks weak

- The people are deliberately simple, faceted low-poly figures; at 480x270 they read by silhouette
  and colour, but faces are only a few pixels. The hero's shoulder bag is a large boxy satchel.
- The old woman's white saree veil reads a little like a bonnet from some angles; the bun is only
  visible from the back/top.
- The cart's spoked wheels are edge-on in the front-on view (the grey-box orientation has the cart
  travelling along Z); they show clearly in the 45° turned preview and when the cart turns.
- The grain store is now 8.0 m wide and its door is centred, so the old grey-box `npc_dhanraj`
  marker at local x = -1.5 is no longer in front of the door; the scene marker should be moved.
- The hanging scales and door-side pots slightly overhang the plaza edge (the scales are above
  head height).
- The stepwell is low (0.9 m, matching the grey box), so the water pool is shallow and the steps
  are two rings rather than a deep well.
- `palm` and `banana` are close to their 300-triangle limits; the palm's coconuts are mostly hidden
  under the crown.
