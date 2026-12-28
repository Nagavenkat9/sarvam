# WHO BROKE YOU — High-detail Blender models (Levels 1–3)

All **53 models** are built **by script, headless** (`blender --background --factory-startup --python`),
with **smooth shading, bevels, a shared flat palette and subtle per-vertex colour variation**
(exported as `COLOR_0`), and **no image textures**. Blender 5.2.0 LTS was used
(`C:\blender\blender.exe`).

High-detail style: curved barrel roof tiles in rows, carved pillars and door frames, brass studs and
ring handles, window bars, cracked plaster showing brick courses, tulsi pots, mango-leaf garlands,
string cots, wall lamps, stacked firewood, rounded characters with facial features, fingers, cloth
folds, jewellery and sandals, twisted banyan trunk with many roots and leaf clusters, split palm
fronds with visible coconuts, torn banana leaves with a fruit bunch, and a cart with iron-rimmed
spoked wheels, rope ties and grain spilling from an open sack.

## Rebuild everything

```powershell
# Level 1: records office
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_office.py
# Level 2: houses + hero granary (saves blender/houses.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_houses.py
# Level 2: trees + cart (saves blender/nature.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_nature.py
# Level 2: bridges, stepwell, fence, pots, haystack, market_stall (saves blender/village_props.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_village_props.py
# Level 3: canal gate, trench, clay gate, water pot, writing seat (saves blender/canal.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_canal.py
# small scenery + props (saves blender/scenery.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_scenery.py
# people (saves blender/people.blend)
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\build_people.py

# Re-import every .glb in Blender, count triangles, check sizes, COLOR_0, limits and the grain_store door
& "C:\blender\blender.exe" --background --factory-startup --python blender\scripts\verify_models.py

# Upscale the 480x270 renders x2 with nearest-neighbour and compose blender/previews/all.png
python blender\scripts\make_previews.py
```

Use `-- --only house_tile_a,grain_store` (after `--python script.py --`) to rebuild a subset.
`make_previews.py` needs normal Python with Pillow; the other scripts run inside Blender's Python.
Each build script exports to `game/models/<name>.glb` and renders previews to `blender/previews/`.

## Files

```
blender/
  scripts/
    common.py              shared palette, mesh builders, curved roof tiles, brick patches, garlands,
                           tulsi, string cot, firewood, wall lamp, carved pillar, vertex colours,
                           export, preview camera/lighting
    build_office.py        office, map_table, scroll_shelf, old_map
    build_houses.py        house_tile_a, house_tile_b, porch_avva, grain_store
    build_nature.py        banyan, palm, banana, cart_bullock
    build_village_props.py bridge_fixed, bridge_broken, stepwell, fence, pots, haystack, market_stall
    build_canal.py         canal_gate, trench, trench_props, clay_gate, clay_gate_broken, clay_bank,
                           water_pot, writing_seat
    build_scenery.py       grass_clump, flower_bush, rock_a, rock_b, reeds, well_pulley, string_cot,
                           hen, goat, resting_bullock, clothes_line, firewood, basket_grain, diya_lamp,
                           signpost, small_boat
    build_people.py        hero, farmer, merchant, old_woman, minister, clerk, foreman, builder,
                           old_man, worker
    verify_models.py       re-imports every .glb and checks size, triangles, COLOR_0, door child, limits
    make_previews.py       nearest-neighbour upscale of *_small.png + contact sheet all.png
  previews/
    <name>.png             960x540 normal render, orthographic, 35 deg down, 45 deg turned
    <name>_close.png       960x540 close-up render
    <name>_small.png       480x270 render upscaled x2 nearest (no smoothing) to 960x540
    all.png                contact sheet of all 53 models (normal + 480x270 x2 side by side, tri counts)
  office.blend, houses.blend, nature.blend, village_props.blend, canal.blend, scenery.blend, people.blend
  stats_*.json             build stats per group (tris, bounds)
  verify_report.json       result of verify_models.py (bytes, imported tris, COLOR_0, bounds, door child)
```

Exports live in `game/models/<name>.glb` (53 files).

## Conventions and limits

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
  ripples, cloth and map markings need it).
- Vertex colours: every mesh carries a `Col` colour attribute with subtle procedural variation
  (multiplies the base colour). It is exported as `COLOR_0` on every primitive and the base colour
  stays in `baseColorFactor` (unlinked Base Color), so both survive in Godot.
- **Triangle limits:** small prop 2,500; character 12,000; house 15,000; hero building 25,000;
  tree 12,000. Every `.glb` is **< 3 MB** (largest: `grain_store.glb`, ~590 KB).

## Models, triangle counts and footprints

Triangle counts and bytes below are from **re-importing each `.glb` into Blender**
(`verify_report.json`). All 53 pass: size 5 KB–3 MB, no images/textures, `COLOR_0` on every
primitive, triangles within limit, identity rotation/scale, `grain_store` door child present.

### Level 1 — records office

| Model | Kind | Tris | Limit | Bytes | Footprint / notes |
|---|---|---:|---:|---:|---|
| `office` | house | 14,992 | 15,000 | 411,656 | 7.0 x 2.8 plinth, roof 7.6 x 3.4 (7.93 x 4.13 overall), ridge 5.7 m. Open front with 4 carved pillars, curved-tile gable roof, terracotta tile floor, barred side window + gable vent, cracked plaster showing brick (side + back wall), mango-leaf garland across the shelf, scroll shelves with tied palm-leaf scrolls, turned-leg desk with manuscript/ink pot/brass lamp, hanging sign. |
| `map_table` | small prop | 2,422 | 2,500 | 89,384 | 2.2 x 1.2, top 0.85 m. Turned legs, hemmed canal plan with canal + branch, crop-row plots, compass rose, layered red wax seal with ribbons, ink pot, scroll, brass dividers. |
| `scroll_shelf` | small prop | 2,184 | 2,500 | 90,292 | 2.0 x 0.55 x 1.9 (2.11 with top scrolls/lamp). Carved shelf with label plates, tied scrolls, leaf stacks, brass lamp. |
| `old_map` | small prop | 1,386 | 2,500 | 60,336 | Cloth 2.2 x 1.68 hanging from turned rods (2.64 x 0.35 x 2.42 overall). Folded cloth, hems, stitched patch, twisted cords, river + glint, regions, dashed route, compass, fort icon, seal. |

### Level 2 — houses and hero granary

| Model | Kind | Tris | Limit | Bytes | Footprint / notes |
|---|---|---:|---:|---:|---|
| `house_tile_a` | house | 13,252 | 15,000 | 356,496 | 5.0 x 4.0 body, roof 5.6 x 4.6 (5.93 x 5.06 overall). Curved-tile gable roof, carved porch pillars, panelled door with brass studs/ring, barred windows, cracked plaster showing brick, tulsi pot, garland, string cot, wall lamp, firewood. |
| `house_tile_b` | house | 14,288 | 15,000 | 381,628 | 5.0 x 4.0 body, roof 5.6 x 4.6 (6.45 x 5.12 overall). Hipped curved-tile roof, turmeric walls, arched indigo door, carved round pillars, brick patches, tulsi pots, garland, cot, lamp. |
| `porch_avva` | house front | 13,904 | 15,000 | 365,000 | 5.0 x 3.5 body, roof 5.2 x 3.7 (5.49 x 4.22 overall). Porch with carved pillars, bench, door, window, table + diya, coiled rope on a peg, tulsi, garland, brick patch. |
| `grain_store` | hero building | 23,262 | 25,000 | 589,600 | Body 8.0 x 4.5, roof 8.8 x 5.1, walls 5.2 m, ridge 8.0 m (8.94 m with finials). Root empty `grain_store` → children `body` and `door`. **Double door is centred** (2.6 x 3.1 m, opening z 0.5–3.6), base at z = 0.5, origin at its base centre, local position (0, -2.38, 0.5) in Blender = (0, 0.5, 2.38) in Godot. Slide it up 3.1 m to clear the opening (matches the game's `open_store` tween). Thick stone base + 2 steps, curved-tile roof with dormer, shuttered windows, hanging weighing scales, hanging grain sheaf, 11 outside sacks + 5 inside, 4 grain pots, garland, wall lamp. |

### Level 2 — nature and cart

| Model | Kind | Tris | Limit | Bytes | Footprint / notes |
|---|---|---:|---:|---:|---|
| `banyan` | tree | 7,570 | 12,000 | 387,440 | Crown 7.75 x 6.43, height 5.83. Twisted fluted trunk, 7 buttress roots + rootlets, 42 curved hanging roots, 14 leaf clusters + 620 leaf cards, carved octagonal 2-tier stone platform, tulsi. |
| `palm` | tree | 3,002 | 12,000 | 186,972 | 6.24 x 6.24, height 5.89. Curved ringed trunk, 11 split fronds with overlapping leaflets, 2 dry hanging fronds, 6 visible coconuts. |
| `banana` | tree | 1,696 | 12,000 | 81,916 | 3.84 x 3.85, height 2.22. Layered pseudostem + pup, 10 torn leaves, fruit bunch (4 hands of 5 bananas) + hanging bud. |
| `cart_bullock` | prop | 2,252 | 2,500 | 70,380 | 2.06 x 2.63, height 1.81. Iron-rimmed spoked wheels with hubs/caps, plank bed, shafts + yoke, rope ties, 3 sacks (top one open with grain spilling). Front (shafts/yoke) faces +Z in Godot. |

### Level 2 — bridges and stepwell

| Model | Kind | Tris | Limit | Bytes | Footprint / notes |
|---|---|---:|---:|---:|---|
| `bridge_fixed` | structure | 5,672 | 15,000 | 164,848 | 2.4 x 3.0, origin at deck-top centre. Beveled planks with iron nails, strapped stringers, bolted cross beams, 6 posts with rope lashings/collars/pyramid caps + gold finials, bolted top/mid rails, braces, rope handrail swags. Posts to z = -0.55. |
| `bridge_broken` | structure | 5,154 | 15,000 | 162,856 | 2.4 x 3.0, same footprint/posts as fixed. Two stubs (north 1.2 m, south 0.8 m), splintered stringers, 3 broken planks hanging into the gap, snapped left middle post, leaning snapped right middle post, broken rail, dangling rope. |
| `stepwell` | structure | 6,174 | 15,000 | 195,008 | 4.4 x 4.0, height 0.9. Stone-block rim walls with cap joints, carved corner posts with collars/caps/medallions, two slab-built step rings on all four sides with dark nosings, central 2.02 x 1.62 water pool with ripples, lotus pads + marigolds, brass diya, moss. |

### Level 3 — canal gate

| Model | Kind | Tris | Limit | Bytes | Footprint / notes |
|---|---|---:|---:|---:|---|
| `canal_gate` | hero building | 10,644 | 25,000 | 271,516 | 8.0 x 3.2 water base, 8.52 x 6.64 overall. Two stone towers with quoins, arched barred windows, medallions, flags; iron-hinged wooden double gate with brass studs/rings; curved-tile gallery roof; winch; damp wet crack + puddle. |
| `trench` | structure | 2,954 | 15,000 | 101,164 | 6.0 x 2.0 x 0.85 earth block with a 5.2 x 1.1 pit, layered soil strata, embedded stones, roots, rim clods, cracks on walls and rim. |
| `trench_props` | structure | 5,644 | 15,000 | 166,512 | Same earth block + shoring posts/planks on both walls and ends, cross beams with rope lashings, diagonal braces, plank walkway, safety flag, wall lantern. |
| `clay_gate` | small prop | 1,098 | 2,500 | 40,144 | 0.8 m wide clay gate on a flat stone: clay water strip, two lumpy towers with crenellations, gate + lintel, wet crack, tiny flag. |
| `clay_gate_broken` | small prop | 1,288 | 2,500 | 44,256 | Snapped/leaning clay towers, collapsed chunks, broken lintel + planks, spreading puddle, cracks across the stone base. |
| `clay_bank` | small prop | 1,652 | 2,500 | 76,476 | Soft clay mound with lumps, thumb scoops, wet sheen and crumbs. |
| `water_pot` | small prop | 966 | 2,500 | 37,420 | Round terracotta pot with turmeric band, rim, water surface + glint. |
| `writing_seat` | small prop | 1,864 | 2,500 | 76,428 | Low slatted wooden seat with turned legs, open ledger with page lines, ribbon, ink pot + reed pen, brass paper weight. |

### Small scenery and props

| Model | Kind | Tris | Limit | Bytes | Footprint / notes |
|---|---|---:|---:|---:|---|
| `grass_clump` | small prop | 376 | 2,500 | 23,648 | 4 clumps of grass blades + 4 seed stalks. |
| `flower_bush` | small prop | 1,328 | 2,500 | 74,356 | Leafy mound, 44 leaf cards, 11 marigold flowers with petal rings. |
| `rock_a` | small prop | 764 | 2,500 | 38,108 | Deformed boulder + top boulder, side/small rocks, chips, flat moss. |
| `rock_b` | small prop | 656 | 2,500 | 31,820 | Standing stone + leaning stone, flat rock, small rock, moss, grass tuft. |
| `reeds` | small prop | 1,188 | 2,500 | 45,928 | 12 stalks with blade leaves and cattail heads. |
| `well_pulley` | small prop | 2,456 | 2,500 | 78,468 | Stone well wall with protruding blocks, rim, water, wooden frame, pulley wheel + crank, rope, hanging bucket. |
| `string_cot` | small prop | 1,012 | 2,500 | 50,812 | Woven string cot with turned frame, pillow, folded blanket. |
| `hen` | small prop | 1,924 | 2,500 | 76,872 | Hen with comb, wattle, beak, eyes, wings, tail feathers, legs + toes. |
| `goat` | small prop | 2,124 | 2,500 | 104,420 | Goat with curved horns, beard, ears, eyes, hooves, tail, collar + bell. |
| `resting_bullock` | small prop | 2,464 | 2,500 | 125,880 | Resting bullock with hump, folded legs, curved horns, ears, eyes, tilak, tail, collar + bell. |
| `clothes_line` | small prop | 1,712 | 2,500 | 61,532 | Two forked poles on stone bases, sagging rope, 5 hanging cloths with folds and borders, pegs. |
| `firewood` | small prop | 872 | 2,500 | 30,104 | Stacked split logs with cut ends, two stakes, rope loop, 2 loose logs. |
| `basket_grain` | small prop | 1,754 | 2,500 | 51,484 | Woven basket with bands/rim, grain mound + kernels, wooden scoop, spilled kernels. |
| `diya_lamp` | small prop | 1,426 | 2,500 | 72,708 | Standing brass lamp with knops, oil bowl, spout, flame, arch, tray with 2 terracotta diyas. |
| `signpost` | small prop | 1,280 | 2,500 | 40,788 | Post on stone base with 3 arrow boards (grain, water, fort symbols) and iron nails. |
| `small_boat` | small prop | 1,507 | 2,500 | 51,120 | Round woven coracle with bands, rim, seat plank, rope coil, paddle. |
| `fence` | small prop | 1,242 | 2,500 | 44,388 | 2.0 m post-and-rail segment: 3 pointed posts on stone bases, 2 rails with nails, rope lashings, diagonal brace, grass. |
| `pots` | small prop | 1,696 | 2,500 | 71,280 | Round water pot with water/glint and painted dots, tulsi pot with leafy plant, small lidded pot. |
| `haystack` | small prop | 1,200 | 2,500 | 62,756 | 3 ragged straw tiers, 44 straw strands, rope bands, leaning pitchfork, ground straw. |
| `market_stall` | small prop | 2,432 | 2,500 | 81,292 | 4 posts, striped awning with scalloped valance, bamboo frame, table with draped cloth, grain baskets, mangoes, spice pots, hanging brass scale, marigold garland, sacks. |

### People (characters)

| Model | Kind | Tris | Limit | Bytes | Height / notes |
|---|---|---:|---:|---:|---|
| `hero` | character | 9,786 | 12,000 | 242,376 | 1.76 m. Indigo kurta + turmeric trim, white dhoti trousers, shoulder bag on left hip, tilak, friendly face, natural side-parted hair, no moustache. |
| `farmer` | character | 9,536 | 12,000 | 236,888 | 1.77 m. Slim, bare chest, turmeric headcloth, white dhoti, continuous curved turmeric shoulder drape, moustache. |
| `merchant` | character | 11,452 | 12,000 | 298,896 | 2.12 m with big indigo/turmeric/gold turban. Round belly, gold chain + pendant, indigo vest, sash + gold buckle, curled moustache. |
| `old_woman` | character | 10,490 | 12,000 | 282,636 | 1.67 m with slight stoop. White saree with indigo border, saree veil over the head, white/grey hair bun, round soft face, bindi, walking stick. |
| `minister` | character | 11,428 | 12,000 | 305,136 | 2.39 m with tall indigo/gold cap. Long indigo coat with gold hem, placket and buttons, gold belt, gold necklace/medallion, grey moustache, rolled scroll in left hand, shoes. |
| `clerk` | character | 9,622 | 12,000 | 238,836 | 1.74 m. Green kurta with turmeric trim, white dhoti trousers, shoulder bag with indigo flap and scroll, tilak. |
| `foreman` | character | 10,244 | 12,000 | 256,644 | 1.88 m. Bare-chested with strong arms, indigo wrapped headcloth, white dhoti with turmeric trim, digging spade in right hand, moustache. |
| `builder` | character | 10,926 | 12,000 | 310,708 | 1.71 m. Grey beard, receding grey hair, limewash kurta with indigo trim, indigo sash + gold buckle, banded measuring rod in right hand, shoes, slight stoop. |
| `old_man` | character | 10,008 | 12,000 | 250,352 | 1.69 m. Stooped, receding grey hair, gold round glasses, limewash kurta with indigo trim, turmeric shawl with terracotta stripe and gold fringe, indigo trousers. |
| `worker` | character | 9,792 | 12,000 | 238,832 | 1.78 m. Bare-chested, limewash dhoti with turmeric trim, limewash wrapped headcloth, pickaxe resting on right shoulder, moustache. |

All 53 `.glb` files are larger than 5 KB (smallest: `grass_clump.glb`, 23,648 bytes) and smaller
than 3 MB (largest: `grain_store.glb`, 589,600 bytes). `grain_store.glb` contains nodes
`grain_store` (empty root) → `body`, `door`; the `door` node is a child of `grain_store` with a mesh
and no images/textures in any `.glb`.

## Integration notes for the Godot scene

- **grain_store**: the root is an empty node `grain_store` with mesh children `body` and `door`.
  `find_child("door")` (or `get_node("grain_store/door")` after instancing) gives the sliding double
  door. Its origin is at its base centre; tween `position.y` from 0.5 to 3.6 (+3.1) to open.
  The store is **8.0 m wide** and the **door is centred** at local x = 0, so the `npc_dhanraj`
  marker should sit in front of the centre of the store. The building body stays within 8.0 x 4.5;
  the roof is 8.8 x 5.1; the two stone steps end at the plaza edge (local z = 2.5). The hanging
  scales and door-side pots protrude ~0.1–0.3 m past the plaza edge (the scales hang at 2.4–3.9 m
  height, above the hero).
- **bridges**: origin is the deck-top centre; place at ground level (y = 0) at the span centre
  (village local x = 0, z = 11.5). `bridge_broken` and `bridge_fixed` share the same 2.4 x 3.0
  footprint and post positions, so they swap cleanly.
- **cart_bullock**: front (shafts/yoke) faces +Z in Godot per the convention. The crossing tween
  moves toward -Z, so rotate the cart 180° around Y when it crosses (or flip the model if you prefer
  shafts toward -Z).
- **people**: single mesh each, no bones, origin at base centre, facing +Z in Godot. Heights range
  from 1.67 m (old woman, stooped) to 2.39 m (minister with turban).
- **stepwell**: 4.4 x 4.0 footprint, 0.9 m high, steps on all four sides around a central pool.
- **office**: 7.0 x 2.8 plinth, open front facing +Z in Godot; the roof overhang hides the hanging
  sign from the 35° game camera, so the sign reads from lower/front angles.
- **small props**: `pots`, `haystack`, `market_stall`, `fence` are loaded by name from
  `res://models/` when present (the procedural fallbacks in `decor.gd` are no longer needed for
  these names).

## Preview camera

`common.render_previews` uses an orthographic camera **tilted 35° down and turned 45°** (camera at
the front-right, looking toward the back-left and down; `rotation_euler = (55°, 0, 45°)` in
Blender). Each model is rendered at 960x540, again at 480x270 (the game's internal resolution), and
a close-up at 960x540 (`<name>_close.png`). The 480x270 render is upscaled x2 with
nearest-neighbour (no smoothing) to 960x540. `blender/previews/all.png` shows normal + upscaled
small side by side for all 53 models (4 columns x 14 rows).

## Improvement rounds

1. **High-detail toolkit**: added bevels + smooth shading to every mesh helper, capsule/loft
   builders, vertex colours (`COLOR_0`), curved barrel roof tiles in rows, brick patches, garlands,
   tulsi, string cot, firewood, wall lamp and carved pillar helpers to `common.py`.
2. **People**: rebuilt all 10 characters with rounded heads, facial features, fingers, cloth folds,
   jewellery and sandals; fixed hero hair (natural side-parted, no brim), shortened sandals/shoes
   to just past the toes, and made the farmer's shoulder cloth one continuous curved drape.
3. **Houses + grain_store**: curved-tile roofs, carved pillars/door frames, brass studs/rings,
   window bars, cracked plaster showing brick, tulsi pots, garlands, string cots, wall lamps,
   firewood; cut roof tile segments to fit the 15,000 limit (house_tile_a 13,252, house_tile_b
   14,288, porch_avva 13,904, grain_store 23,262).
4. **Trees + cart**: banyan twisted trunk/buttress roots/42 hanging roots/leaf clusters + cards;
   palm split fronds + coconuts; banana torn leaves + fruit bunch; cart iron rims, rope ties and
   spilling grain.
5. **Canal gate group**: stone towers with quoins/windows/medallions/flags, iron-hinged gate,
   curved-tile gallery roof, winch, damp crack + puddle; wider 1.1 m trench with layered strata,
   cracks, roots, stones; shoring, walkway, flag and lantern; rebuilt clay gate/broken/bank, water
   pot and writing seat.
6. **Small scenery**: 16 props (grass, flower bush, rocks, reeds, well, string cot, hen, goat,
   resting bullock, clothes line, firewood, basket, diya lamp, signpost, small boat) plus fence,
   pots, haystack and market stall, all under 2,500 tris.
7. **Office group**: curved-tile roof, carved pillars, tile floor, barred window, gable vent,
   brick patches, garland, scroll shelves, turned-leg desk with manuscript/ink pot/brass lamp,
   hanging sign; map table with turned legs/hemmed plan/seal/dividers; carved scroll shelf; folded
   hanging cloth map with markings hugging the folds.
8. **Bridges + stepwell**: beveled planks with nails, strapped stringers, bolted cross beams, posts
   with rope lashings/collars/pyramid caps + gold finials, bolted rails, braces, rope swags;
   splintered broken bridge; stone-block stepwell with slab steps, lotus pads/marigolds, diya, moss.
9. **Final pass**: updated `verify_models.py` to all 53 models with the new limits, `< 3 MB` and
   `COLOR_0` checks (all pass), regenerated `previews/all.png` (53 models, 4 x 14 grid), removed the
   obsolete `build_village.py` / `village.blend` / `stats_village.json`, and updated this README.

## What still looks weak

- Characters are still single rigid meshes (no bones, no finger rig); at 480x270 faces read by
  silhouette and colour. Hands have modelled fingers but they are small.
- `office` is 8 triangles under its 15,000 limit, so adding detail there needs trimming elsewhere
  first. Its hanging sign is hidden by the roof overhang from the 35° game camera.
- `market_stall` (2,432), `well_pulley` (2,456), `resting_bullock` (2,464) and `map_table` (2,422)
  are close to the 2,500 small-prop limit.
- `haystack` reads as a smooth layered cone with straw slivers rather than individual stalks; the
  pitchfork is simple.
- `rock_a` / `rock_b` are smooth deformed boulders with flat moss discs; cracks were removed because
  glued-on strips looked like sticks.
- `old_map` markings are flat polygons floating ~1.4 cm in front of the cloth; they follow the folds
  but do not wrap around them.
- Some models have geometry slightly below z = 0 (brick patches at the base of the houses, deformed
  rocks, ground straw, the foreman's tool) — it is buried in the ground and does not affect
  placement.
- The grain store is 8.0 m wide with a centred door, so the old grey-box `npc_dhanraj` marker at
  local x = -1.5 is no longer in front of the door; the scene marker should be moved.
- The cart's spoked wheels are edge-on in the front-on view (the cart travels along Z); they show
  clearly in the 45° turned preview and when the cart turns.
