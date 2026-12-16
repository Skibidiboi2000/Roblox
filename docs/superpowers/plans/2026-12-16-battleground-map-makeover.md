# BattleGround Map Makeover Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn `Workspace.BattleGroundMap` into the Cell Games look from the reference picture: a square grey-tile platform with four smooth indigo needle spires on its corners, in an open, sunny, fightable grass valley with dirt patches, a few good 3D trees, rounded rocks and mesas.

**Architecture:** All positions and sizes come from one pure Luau module, `tools/map/MapLayout.luau`, tested under `lune` like `RiftLayout`. Each build step is a standalone Luau script in `tools/map/` that is run in Roblox Studio with the MCP `execute_luau` tool (Edit DataModel). The scripts `require` the layout from a ModuleScript copy in `ServerStorage.MapTools`. `tools/map/verify.luau` is the Studio-side test: it runs named checks and errors if any check it is asked for fails.

**Tech Stack:** Luau, lune (tests), Roblox Studio MCP (`execute_luau`, `insert_asset`, `search_asset`, `screen_capture`, `start_stop_play`, `save_place`), Creator Store assets.

**Spec:** `docs/superpowers/specs/2026-12-16-battleground-map-makeover-design.md`

## Global Constraints

- Studio target: place **BattleGround**, placeId `138371446255513`. Get the current `studio_id` from `list_roblox_studios` (it changes when Studio reconnects).
- `Workspace.BattleGroundMap.ArenaSpawn` must keep that exact name and path and stay at (0, 7.3, -950), on top of the platform (read by `src/server/init.server.lua:24`).
- Platform: 200 x 200 studs, centre (0, -1000), top surface at y = 7.
- Spires: centred at (+/-94, -906) and (+/-94, -1094); visual needle uses `SpecialMesh` FileMesh `rbxassetid://1033714` with `CanCollide = false`; about 85 studs tall.
- Nothing taller than a pebble within 60 studs of the platform edge.
- Every tree, rock and mesa is anchored and collidable (tree canopies may be non-collidable; trunks must collide).
- No `Script`, `LocalScript` or `ModuleScript` inside any inserted Creator Store model.
- Workspace BasePart count stays at or below about 1,000 (it is 869 today).
- Trees: "Yasu's Stylized Tree Pack", asset `79689531752352` by `mvyasu`. Never the re-upload `92359136552395`.
- Every build script is idempotent: it destroys the folder it owns and rebuilds it, so running it twice gives the same result.
- Do not save or publish the place until the user approves the final screenshots.
- Commit only the files this plan creates. The working tree has unrelated uncommitted changes on `feat/character-select`; never `git add -A` or `git add .`.

## Review Focus

1. **Models floating or buried on slopes.** The valley floor rises toward the hills, so a fixed Y is wrong. Expected: every tree, rock and mesa rests on the terrain. `verify.luau` check `grounded` raycasts under each placed model (Task 6).
2. **Hidden scripts in free models.** Expected: none survive. Check `noScripts` (Task 5), re-run in Task 8.
3. **Running a build script twice.** Expected: same part count, no duplicates. Each build task runs its script twice and compares counts.
4. **Arena rebuild destroying `ArenaSpawn`.** Expected: the spawn survives untouched. Check `spawn` (Task 3).
5. **Walking off the world edge.** Expected: walls stop the player on all four sides. Check `bounds` (Task 7) and the playtest in Task 8.

---

## File Structure

| File | Responsibility |
|---|---|
| `tools/map/MapLayout.luau` | Pure data and math: arena, tiles, steps, spires, scatter positions, dirt patches, walls. No Roblox APIs. |
| `tests/map_test.luau` | lune tests for `MapLayout`. |
| `tests/run.luau` | Add `require("./map_test")`. |
| `tools/map/install_layout.luau` | Template: (re)creates `ServerStorage.MapTools.MapLayout` from the file's source. |
| `tools/map/backup_and_clear.luau` | Copies the old map to `ServerStorage.BattleGroundMap_Backup`, then empties `Arena`, `Spires`, `Decor`. |
| `tools/map/build_arena.luau` | Builds the platform into `BattleGroundMap.Arena`. |
| `tools/map/build_spires.luau` | Builds the four spires into `BattleGroundMap.Spires`. |
| `tools/map/prepare_assets.luau` | Strips scripts from inserted models in `ServerStorage.MapAssets`, anchors them, and checks templates exist. |
| `tools/map/scatter.luau` | Places trees, rocks and mesas into `BattleGroundMap.Decor`. |
| `tools/map/terrain_and_bounds.luau` | Paints dirt and builds `BattleGroundMap.Bounds` walls. |
| `tools/map/lighting.luau` | Sets Lighting, Atmosphere, ColorGrading and Bloom. |
| `tools/map/verify.luau` | Studio-side named checks. |

How to run a Studio script: read the file and pass its full text as `code` to `execute_luau` with `datamodel_type = "Edit"`. `install_layout.luau` contains the marker `--[[LAYOUT_SOURCE]]`; replace it with the full text of `MapLayout.luau` wrapped in a Luau long string (`[==[ ... ]==]`) before sending.

`verify.luau` reads the global `CHECKS` (a list of check names). Prepend `CHECKS = {"spawn", "arena"}` (for example) to the code before sending. It returns one `PASS name` / `FAIL name: reason` line per check, and errors at the end if any failed.

---

### Task 1: MapLayout module with lune tests

**Files:**
- Create: `tools/map/MapLayout.luau`
- Create: `tests/map_test.luau`
- Modify: `tests/run.luau` (add `require("./map_test")` before the final print)

**Interfaces:**
- Produces (all coordinates in studs, world space; `y` only where stated):
  - `MapLayout.ARENA = { centerX = 0, centerZ = -1000, size = 200, top = 7, tileSize = 10, grout = 0.3, rimWidth = 3, rimHeight = 0.6 }`
  - `MapLayout.SPAWN = { x = 0, y = 7.3, z = -950 }`
  - `MapLayout.VALLEY = { minX = -490, maxX = 490, minZ = -1490, maxZ = -510 }`
  - `MapLayout.CLEAR_MARGIN = 60`
  - `MapLayout.TREE_VARIANTS = 3`, `MapLayout.ROCK_VARIANTS = 3`, `MapLayout.MESA_VARIANTS = 1`
  - `MapLayout.tiles(): { {x: number, z: number} }`: tile centres
  - `MapLayout.steps(): { {name: string, x: number, z: number, sizeX: number, sizeZ: number, height: number} }`: 8 entries, `StepHigh_N`/`StepLow_N` and so on for N, S, E, W
  - `MapLayout.spires(): { {name: string, x: number, z: number} }`: names `Spire_NE`, `Spire_NW`, `Spire_SE`, `Spire_SW`
  - `MapLayout.scatter(seed: number): { trees: {Item}, rocks: {Item}, mesas: {Item}, dirt: {Patch} }` where `Item = {x, z, yaw, scale, variant, radius}` and `Patch = {x, z, rx, rz}`
  - `MapLayout.distanceToArena(x: number, z: number): number`: 0 inside the platform, otherwise the distance to the nearest edge
  - `MapLayout.walls(): { {name: string, x: number, z: number, sizeX: number, sizeZ: number} }`: 4 entries
  - `MapLayout.DEFAULT_SEED = 1216`

- [ ] **Step 1: Write the failing test `tests/map_test.luau`**

Assertions, using `local L = require("../tools/map/MapLayout")`:

```lua
local A = L.ARENA
local half = A.size / 2
-- tiles
local tiles = L.tiles()
assert(#tiles == 400, "tile count")
local seen = {}
for _, t in tiles do
	assert(math.abs(t.x - A.centerX) <= half - A.tileSize / 2 + 1e-9, "tile x inside")
	assert(math.abs(t.z - A.centerZ) <= half - A.tileSize / 2 + 1e-9, "tile z inside")
	local key = t.x .. "," .. t.z
	assert(not seen[key], "duplicate tile") ; seen[key] = true
end
-- spawn on the platform
assert(L.distanceToArena(L.SPAWN.x, L.SPAWN.z) == 0 and L.SPAWN.y == 7.3, "spawn on platform")
-- spires: 4, 6 studs in from each corner
local spires = L.spires()
assert(#spires == 4, "spire count")
for _, s in spires do
	assert(math.abs(math.abs(s.x - A.centerX) - (half - 6)) < 1e-9, s.name .. " x")
	assert(math.abs(math.abs(s.z - A.centerZ) - (half - 6)) < 1e-9, s.name .. " z")
end
-- steps sit outside the platform, touching its edge, 2 per side
assert(#L.steps() == 8, "step count")
-- scatter
local s = L.scatter(L.DEFAULT_SEED)
assert(#s.trees >= 6 and #s.trees <= 10, "tree count")
assert(#s.rocks >= 10 and #s.rocks <= 20, "rock count")
assert(#s.mesas >= 2 and #s.mesas <= 4, "mesa count")
assert(#s.dirt >= 4 and #s.dirt <= 8, "dirt count")
local V = L.VALLEY
for kind, list in { trees = s.trees, rocks = s.rocks, mesas = s.mesas } do
	for i, it in list do
		assert(L.distanceToArena(it.x, it.z) >= L.CLEAR_MARGIN + it.radius, kind .. i .. " too close to arena")
		assert(it.x - it.radius >= V.minX and it.x + it.radius <= V.maxX, kind .. i .. " outside valley x")
		assert(it.z - it.radius >= V.minZ and it.z + it.radius <= V.maxZ, kind .. i .. " outside valley z")
		assert(it.variant >= 1, kind .. " variant")
	end
end
for _, it in s.trees do assert(it.variant <= L.TREE_VARIANTS, "tree variant") end
for _, it in s.rocks do assert(it.variant <= L.ROCK_VARIANTS, "rock variant") end
for _, it in s.mesas do assert(it.variant <= L.MESA_VARIANTS, "mesa variant") end
-- nothing overlaps: any two items are at least the sum of their radii apart
local all = {}
for _, list in { s.trees, s.rocks, s.mesas } do for _, it in list do table.insert(all, it) end end
for i = 1, #all do for j = i + 1, #all do
	local a, b = all[i], all[j]
	assert(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) >= a.radius + b.radius, "overlap " .. i .. "/" .. j)
end end
-- trees come in clumps: every tree has another tree within 30 studs
for i, a in s.trees do
	local near = false
	for j, b in s.trees do
		if i ~= j and math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) <= 30 then near = true end
	end
	assert(near, "tree " .. i .. " is not in a clump")
end
-- deterministic
local again = L.scatter(L.DEFAULT_SEED)
assert(again.rocks[3].x == s.rocks[3].x and again.trees[2].yaw == s.trees[2].yaw, "deterministic")
assert(L.scatter(L.DEFAULT_SEED + 1).rocks[3].x ~= s.rocks[3].x, "seed changes layout")
-- walls enclose the valley
local walls = L.walls()
assert(#walls == 4, "wall count")
print("map ok")
```

- [ ] **Step 2: Run it and see it fail**

Run: `lune run tests/map_test.luau`
Expected: FAIL, module `tools/map/MapLayout` not found.

- [ ] **Step 3: Implement `tools/map/MapLayout.luau`**

Pure Luau, no Roblox globals. Reuse `RiftLayout`'s seeded generator pattern (Park-Miller, modulus 2147483647, multiplier 48271). Values:
- Tiles: 20 x 20 grid, centres at `centerX - 95 + 10*i`, `centerZ - 95 + 10*j`.
- Steps: copy today's proportions. Each side has `StepHigh` (height 4.7, 5 deep, 28 wide) centred 2.5 studs outside the edge and `StepLow` (height 2.3, 5 deep, 28 wide) centred 7.5 outside. N is the -Z side (z = -1100), S is +Z (z = -900).
- Spires: corners 6 studs in; N = -Z, E = +X.
- Scatter: 3 tree clumps of 2-4 trees (8 trees total), clump centres picked from candidate spots near the valley edges, trees within 12-25 studs of their clump centre. Tree `radius = 8 * scale`, scale 0.9-1.3. 14 rocks, `radius = 6 * scale`, scale 0.8-2.0. 3 mesas, `radius = 45`, scale 1. Yaw 0-360. Use rejection sampling (max 200 tries per item) against `distanceToArena`, the valley bounds and existing items; error if an item can't be placed.
- Dirt: 6 ellipses, `rx`/`rz` 25-70, anywhere in the valley (they may overlap the arena's surroundings).
- `distanceToArena`: distance from the point to the 200 x 200 square (0 inside).
- Walls: 4 slabs along x = +/-495 and z = -1495 / -505, 10 thick, long enough to overlap at the corners.

- [ ] **Step 4: Run the tests and see them pass**

Run: `lune run tests/map_test.luau` and then `lune run tests/run.luau`
Expected: `map ok`, then `ALL TESTS PASSED`.

- [ ] **Step 5: Commit**

```bash
git add tools/map/MapLayout.luau tests/map_test.luau tests/run.luau docs/superpowers/specs/2026-12-16-battleground-map-makeover-design.md docs/superpowers/plans/2026-12-16-battleground-map-makeover.md
git commit -m "feat(map): pure layout module for the battleground makeover"
```

`tests/run.luau` already has unrelated uncommitted edits. Stage only the one-line addition with `git add -p tests/run.luau`. If the hunks can't be split, leave `run.luau` out of this commit and say so in the task report.

---

### Task 2: Verify script, layout install, backup and clear

**Files:**
- Create: `tools/map/verify.luau`
- Create: `tools/map/install_layout.luau`
- Create: `tools/map/backup_and_clear.luau`

**Interfaces:**
- Consumes: `MapLayout` (Task 1).
- Produces: `ServerStorage.MapTools.MapLayout` (ModuleScript); `ServerStorage.BattleGroundMap_Backup` (Folder copy of the old map); empty `BattleGroundMap.Arena`, `.Spires`, `.Decor` folders; `ArenaSpawn` untouched. Check names in `verify.luau`: `backup`, `cleared`, `spawn`, `arena`, `spires`, `noScripts`, `assets`, `decor`, `grounded`, `clearZone`, `dirt`, `bounds`, `partBudget`.

- [ ] **Step 1: Write `verify.luau` with all checks**

Each check is a function returning `true` or `false, reason`. Exact rules:
- `backup`: `ServerStorage.BattleGroundMap_Backup` exists and has at least 900 descendants.
- `cleared`: `Arena`, `Spires`, `Decor` exist under `BattleGroundMap` (used only right after Task 2, before rebuilds).
- `spawn`: `BattleGroundMap.ArenaSpawn` is a `SpawnLocation` within 0.5 studs of (0, 7.3, -950).
- `arena`: `Arena` has 400 parts named `Tile`, a `BaseSlab` whose top is at y = 7 +/- 0.05 and whose X/Z size is 200 +/- 0.1, 4 rim parts, 8 steps; no tile is pastel (each tile's R, G and B differ by less than 0.06, so it is grey).
- `spires`: 4 Models named as in `MapLayout.spires()`, each within 1 stud of its XZ; each has a part with a `SpecialMesh` whose `MeshId` is `rbxassetid://1033714` and `CanCollide == false`; the model is 80-90 studs tall.
- `noScripts`: no `LuaSourceContainer` under `ServerStorage.MapAssets` or `BattleGroundMap.Decor`.
- `assets`: `ServerStorage.MapAssets` has Models `Tree_1..Tree_3`, `Rock_1..Rock_3`, `Mesa_1`.
- `decor`: `Decor` child counts equal `#scatter(DEFAULT_SEED)` trees, rocks and mesas; names `Tree`, `Rock`, `Mesa`.
- `grounded`: for every Decor model, a terrain-only raycast down from 5 studs above its bounding-box bottom centre hits within 6 studs of that bottom.
- `clearZone`: no Decor model's bounding box comes within 60 studs of the platform edge (use `distanceToArena` on the 4 bottom corners and the centre).
- `dirt`: at each dirt patch centre, a terrain raycast hits `Enum.Material.Ground`.
- `bounds`: `BattleGroundMap.Bounds` has 4 parts, `Transparency == 1`, `CanCollide == true`, `Anchored`, top at y >= 400.
- `partBudget`: BaseParts in Workspace <= 1000.

- [ ] **Step 2: Write `install_layout.luau`**

It destroys `ServerStorage.MapTools.MapLayout` if present, creates `ServerStorage.MapTools` (Folder) if missing, creates a fresh ModuleScript `MapLayout` with `Source = [==[--[[LAYOUT_SOURCE]]]==]`, then `require`s it and returns `#MapLayout.tiles()`. The module is recreated fresh every time because `require` caches by instance.

- [ ] **Step 3: Install the layout in Studio**

Send `install_layout.luau` with the marker replaced by the full text of `MapLayout.luau`.
Expected: returns `400`.

- [ ] **Step 4: Run verify (should fail)**

Send `verify.luau` with `CHECKS = {"backup"}` prepended.
Expected: `FAIL backup: ...` (no backup yet).

- [ ] **Step 5: Write `backup_and_clear.luau`**

If `ServerStorage.BattleGroundMap_Backup` already exists, do not overwrite it; skip the copy and continue. Otherwise clone `Workspace.BattleGroundMap` into it. Then `:ClearAllChildren()` on `Arena`, `Spires`, `Decor`. Never touch `ArenaSpawn`. Return the counts before and after.

- [ ] **Step 6: Run it twice in Studio, then verify**

Send `backup_and_clear.luau` twice. The second run must not change the backup.
Then send verify with `CHECKS = {"backup", "cleared", "spawn"}`.
Expected: 3 `PASS` lines.

- [ ] **Step 7: Commit**

```bash
git add tools/map/verify.luau tools/map/install_layout.luau tools/map/backup_and_clear.luau
git commit -m "feat(map): studio verify checks, layout install and backup of the old map"
```

---

### Task 3: Square stone-tile platform

**Files:**
- Create: `tools/map/build_arena.luau`

**Interfaces:**
- Consumes: `MapLayout.ARENA`, `.tiles()`, `.steps()` via `require(game.ServerStorage.MapTools.MapLayout)`.
- Produces: `BattleGroundMap.Arena` containing `BaseSlab`, `RimN/S/E/W`, 400 `Tile`, 8 steps named from `steps()`.

- [ ] **Step 1: Run verify (should fail)**

`CHECKS = {"arena", "spawn"}`. Expected: `FAIL arena`, `PASS spawn`.

- [ ] **Step 2: Write `build_arena.luau`**

Clear `Arena`, then build:
- `BaseSlab`: 200 x 7 x 200, centre (0, 3.5, -1000), Slate, colour RGB(52, 56, 64) (dark, so the grout reads as dark lines).
- `Tile` x 400: size `(10 - 0.3) x 0.3 x (10 - 0.3)`, centre at y = 7.15 so it sits on the slab (tile top at 7.3), Material `Slate`, colour a light grey picked per tile from RGB(178, 180, 184) to RGB(196, 198, 202) using the tile index (a deterministic tiny variation, never a hue shift).
- Rim: 4 parts 3 wide x 0.6 high along the outer edge, on top of the tiles, colour RGB(40, 42, 48).
- Steps: from `steps()`, Slate, colour RGB(120, 124, 130).
- All anchored. `CastShadow = false` on tiles (400 shadow casters cost frame time for no visible benefit).

- [ ] **Step 3: Run it twice in Studio, then verify**

Expected: the same Arena descendant count after each run; `PASS arena`, `PASS spawn`.

- [ ] **Step 4: Screenshot**

`screen_capture` from (150, 60, -780) looking at (0, 5, -1000). Expected: square, even grey tiles with dark lines and a dark rim, no pastel colours.

- [ ] **Step 5: Commit**

```bash
git add tools/map/build_arena.luau
git commit -m "feat(map): square grey stone-tile arena"
```

---

### Task 4: Smooth indigo spires on the corners

**Files:**
- Create: `tools/map/build_spires.luau`

**Interfaces:**
- Consumes: `MapLayout.spires()`, `MapLayout.ARENA.top`.
- Produces: 4 Models under `BattleGroundMap.Spires`, each with `Base` (stepped, 2-3 parts), `Ring`, `Needle` (visual cone) and `Collider`.

- [ ] **Step 1: Run verify (should fail)**

`CHECKS = {"spires"}`. Expected: `FAIL spires`.

- [ ] **Step 2: Write `build_spires.luau`**

For each spire, standing on y = 7:
- `Base`: two stacked square blocks, 9 x 2 x 9 then 7 x 2 x 7, Slate, RGB(34, 36, 70).
- `Ring`: Cylinder 1.2 high, diameter 6, about 3 studs above the base, Metal, RGB(30, 32, 64).
- `Needle`: Part 6 x 80 x 6, `CanCollide = false`, `CanQuery = false`, Material `SmoothPlastic`, colour RGB(38, 40, 86), `Reflectance = 0.08`, with a `SpecialMesh` FileMesh `rbxassetid://1033714`, `Scale = (2.4, 40, 2.4)`. The mesh is about 2 studs per scale unit, so this gives a 4.8-stud base and an 80-stud height. Its bottom sits on top of the base.
- `Collider`: invisible (`Transparency = 1`) Cylinder, diameter 3, height 40, from the base up; anchored and collidable.
- Set the Model's `PrimaryPart` to `Base`.

- [ ] **Step 3: Run it twice in Studio, then verify**

Expected: `PASS spires`; 4 models after both runs.

- [ ] **Step 4: Screenshot and compare with the reference**

From (60, 25, -860) looking at (94, 40, -906). Expected: one smooth needle, no visible steps, dark indigo, standing on the platform corner. If it looks too thick or thin next to the reference, adjust only `Scale.X/Z` and record the new value in the script.

- [ ] **Step 5: Commit**

```bash
git add tools/map/build_spires.luau
git commit -m "feat(map): smooth indigo needle spires on the arena corners"
```

---

### Task 5: Tree, rock and mesa templates from the Creator Store

**Files:**
- Create: `tools/map/prepare_assets.luau`

**Interfaces:**
- Produces: `ServerStorage.MapAssets` with Models `Tree_1`, `Tree_2`, `Tree_3`, `Rock_1`, `Rock_2`, `Rock_3`, `Mesa_1`, each with `PrimaryPart` set, every part anchored, no scripts.

- [ ] **Step 1: Run verify (should fail)**

`CHECKS = {"assets", "noScripts"}`. Expected: `FAIL assets`.

- [ ] **Step 2: Insert the tree pack**

Create the Folder `ServerStorage.MapAssets` with `execute_luau`. Then call `insert_asset` with `assetId = "79689531752352"`, `assetName = "YasuTreePack"`, `assetType = "Model"` and `parentPath = "game.ServerStorage.MapAssets"`.

- [ ] **Step 3: Choose and insert rocks and a mesa**

`search_asset` (`scope = "creator_store"`, `priceFilter = "free"`) for rounded natural boulders and flat-topped cliffs. Look at the thumbnails (`thumbnailUrl`) and pick earthy brown or grey rounded shapes that match the reference. The starting candidate for the mesa is `96437269007056`. Insert each into `ServerStorage.MapAssets`. If an insert fails, try the next result.

- [ ] **Step 4: Write and run `prepare_assets.luau`**

It destroys every `LuaSourceContainer` under `MapAssets` and returns their full names, so the report shows what was removed. It anchors every BasePart. It also returns the names, sizes and part counts of the pack's tree Models. Then, in the same script or a follow-up call: pick 3 full, broadleaf, round-canopy trees (the reference has dark, dense clumps, not pines). Move them to `MapAssets` as `Tree_1..3`, scale each to about 22 studs tall with `Model:ScaleTo`, and tint leaf parts dark green around RGB(46, 92, 40). Rename the chosen rocks `Rock_1..3` (about 8 studs across at scale 1) and the mesa `Mesa_1` (about 90 across, 40-60 tall). Set `PrimaryPart` on each, then destroy the leftover pack contents.

- [ ] **Step 5: Verify**

`CHECKS = {"assets", "noScripts"}`. Expected: 2 `PASS` lines.

- [ ] **Step 6: Commit**

```bash
git add tools/map/prepare_assets.luau
git commit -m "feat(map): prepare script-free tree, rock and mesa templates"
```

In the commit body, record the asset IDs used for the rocks and the mesa.

---

### Task 6: Scatter trees, rocks and mesas

**Files:**
- Create: `tools/map/scatter.luau`

**Interfaces:**
- Consumes: `MapLayout.scatter(MapLayout.DEFAULT_SEED)`; templates from Task 5.
- Produces: `BattleGroundMap.Decor` with Models named `Tree`, `Rock`, `Mesa`.

- [ ] **Step 1: Run verify (should fail)**

`CHECKS = {"decor", "grounded", "clearZone", "noScripts"}`. Expected: `FAIL decor`.

- [ ] **Step 2: Write `scatter.luau`**

Clear `Decor`. For each item: clone the `<Kind>_<variant>` template, `ScaleTo(item.scale)`, and raycast down from y = 600 at (x, z) against `workspace.Terrain` only. Then `PivotTo` it so the bounding-box bottom sits at the hit point, rotated by `item.yaw` about Y. Sink trees 1 stud, rocks 20% of their height and mesas 15% so nothing hovers on slopes. Keep trunk and rock collision on; set tree canopy parts to `CanCollide = false`. If a raycast misses, error with the item's kind and index (the layout says it is in the valley, so a miss is a bug).

- [ ] **Step 3: Run it twice in Studio, then verify**

Expected: same Decor counts after both runs; 4 `PASS` lines.

- [ ] **Step 4: Screenshot**

The wide view from (0, 140, -600) looking at (0, 0, -1050). Expected: open valley, trees in a few clumps near the edges, rocks and mesas spread out, nothing near the platform.

- [ ] **Step 5: Commit**

```bash
git add tools/map/scatter.luau
git commit -m "feat(map): place clumped trees, rounded rocks and mesas"
```

---

### Task 7: Dirt patches and world boundary

**Files:**
- Create: `tools/map/terrain_and_bounds.luau`

**Interfaces:**
- Consumes: `MapLayout.scatter(DEFAULT_SEED).dirt`, `MapLayout.walls()`, `MapLayout.ARENA`.
- Produces: terrain `Ground` patches; `BattleGroundMap.Bounds` with 4 invisible walls.

- [ ] **Step 1: Run verify (should fail)**

`CHECKS = {"dirt", "bounds"}`. Expected: 2 `FAIL`.

- [ ] **Step 2: Write `terrain_and_bounds.luau`**

- Dirt: for each patch, `ReadVoxels` the grid-aligned box around the ellipse (resolution 4, y from -20 to 160). For each column inside the ellipse, change the top 2 solid voxels from `Grass` or `Sand` to `Ground`, then `WriteVoxels`. Occupancy stays the same, so the height doesn't change. Do the same for the band 0-16 studs outside the platform edge (it replaces today's sand strip with dirt). Process one patch per call to stay inside the 4-resolution region limit, and `task.wait()` between patches.
- Bounds: clear `Bounds`, then create 4 anchored parts from `walls()`, from y = -50 to y = 400, `Transparency = 1`, `CanCollide = true`, `CastShadow = false`.

- [ ] **Step 3: Run it twice in Studio, then verify**

Expected: `PASS dirt`, `PASS bounds`. The second run is harmless (Ground is not re-converted).

- [ ] **Step 4: Commit**

```bash
git add tools/map/terrain_and_bounds.luau
git commit -m "feat(map): dirt patches and invisible valley walls"
```

---

### Task 8: Clear sunny lighting, full verification and handoff

**Files:**
- Create: `tools/map/lighting.luau`

- [ ] **Step 1: Write and run `lighting.luau`**

Starting values, tuned only by comparing screenshots with the reference:
- `ClockTime = 14`, `Brightness = 2.6`, `FogEnd = 100000`.
- Atmosphere: `Density = 0.25`, `Offset = 0.1`, `Haze = 0`, `Glare = 0`, `Color = RGB(199, 222, 238)`, `Decay = RGB(110, 145, 175)`.
- ColorGrading: raise saturation slightly, about +0.15 over its current value. Read the current values first and record them in the script header so they can be restored.
- Bloom: `Intensity <= 0.4`, `Threshold >= 1.5`, so the grass doesn't glow.

- [ ] **Step 2: Run the full verify**

`CHECKS = {"spawn", "arena", "spires", "noScripts", "assets", "decor", "grounded", "clearZone", "dirt", "bounds", "partBudget"}`.
Expected: 11 `PASS` lines.

- [ ] **Step 3: Screenshots against the reference**

Take the 3 analysis cameras, the spire close-up, and one view matching the reference angle: low, from the south-west corner, looking across the platform toward the north-east. The mountains must be clear and green or brown, not a grey wall.

- [ ] **Step 4: Playtest**

`start_stop_play` to start. Spawn on the platform, walk off each side onto the grass, climb back up by a step, and walk to the south wall and confirm you can't pass it. Check `get_console_output` for errors from `src/` scripts. Then stop the playtest.

- [ ] **Step 5: Code review per AGENTS.md**

Dispatch a fresh reviewer subagent on the Opencode DeepSeek v4.1 Flash model, as the project's `AGENTS.md` requires, over `tools/map/` and `tests/map_test.luau`. Repeat with a new session after fixes until it confirms. If that model is not available, tell the user and ask which reviewer to use.

- [ ] **Step 6: User approval, then save**

Show the user the screenshots. Only after they approve: `save_place`. If they reject, fix and repeat from the affected task. `ServerStorage.BattleGroundMap_Backup` stays until the user says to delete it.

- [ ] **Step 7: Commit**

```bash
git add tools/map/lighting.luau
git commit -m "feat(map): clear sunny lighting for the cell games look"
```
