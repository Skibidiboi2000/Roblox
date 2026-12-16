# BattleGround map makeover (Cell Games look)

Date: 2026-12-16
Status: Draft, waiting for user approval

## Why

The user thinks the current BattleGround map looks ugly. The target is the
reference picture the user supplied: a Dragon Ball Z "Cell Games"-style
arena. It shows a raised square stone-tile platform with four tall, smooth,
dark indigo needle spires on its corners, set in a wide, sunny, open green
valley with brown dirt patches, a few large rounded rocks, flat-topped cliffs
and clear distant mountains. There are very few trees.

Players fight on the platform and keep fighting on the grass if they are
knocked off (no ring-out). The whole valley is the play area.

## Where the map lives

- Place: **BattleGround**, placeId `138371446255513`, cloud-saved, edited in
  Studio through the Roblox Studio MCP. The map is **not** in the repo or in
  Rojo (`default.project.json` only syncs scripts), so all work happens in
  Studio.
- Folder: `Workspace.BattleGroundMap` with `Arena`, `Spires`, `Decor` and
  `ArenaSpawn`. Terrain is `Workspace.Terrain`.
- Code contract: `src/server/init.server.lua` teleports confirmed players to
  `Workspace.BattleGroundMap.ArenaSpawn`. That name and path must keep
  working, and the spawn must stay on top of the platform.
- The place has had other people in live edit sessions. Big edits should be
  done while nobody else is editing the map.

## Current state (measured 2026-12-16)

| Thing | Now | Problem |
|---|---|---|
| Platform | `BaseSlab` 200 x 7 x 160 at (0, 3.5, -1000), top at y = 7; 300 `Tile` parts 8.8 x 0.3 x 9.1 in random Cadet blue / Light lilac / Light bluish green Concrete; dark `Trim*` rim; `StepLow`/`StepHigh` pairs in the middle of each side | Not square; tiles read as pastel ice, not stone |
| Spires | 4 Models at (+/-112, -908) and (+/-112, -1092), 87 studs tall; each is 15 stacked `SpikeSeg` cylinders + `Collar` + `Pedestal` + `Plinth`, slate blue Metal | Visible telescope steps instead of a smooth needle; they stand 12 studs off the platform corners at ground level |
| Trees | 42 `Tree` Models, each a wood cylinder with 5 Grass balls; spread evenly over the valley | Lollipop look, far too many |
| Rocks | 131 `Boulder` blocks (Slate, grey) + 70 `Pebble` blocks | Read as broken concrete slabs, cluttered |
| Bushes | 25 `Bush` | Clutter |
| Ground | Terrain grass, one flat green; a sand strip around the platform | No dirt patches |
| Valley | Terrain spans about x -500..500, z -1500..-500. The north, east and west sides rise into hills of 90-150 studs. **The south end is a ridge about 40-50 studs high at z ~ -500 with nothing beyond it (void)** | Players can walk off into the void |
| Lighting | ClockTime 14.2, Atmosphere density 0.2, haze 0.7, FogEnd 1150, ColorGrading + Bloom, no Sky object | Mountains wash out into a grey wall |

Total BaseParts in Workspace: 869. StreamingEnabled is off.

## Goals

1. **Square platform.** 200 x 200 studs, centred at (0, -1000) (so it
   covers z -1100..-900), top still at y = 7. Even light-grey stone tiles with
   visible dark grout lines (no pastel colours) and a dark, slightly raised
   rim around the edge. Keep a two-step stair in the middle of each side so
   fighters can climb back up. Steps move outward with the new edges.
2. **Spires.** Four smooth, tapering, needle-like spires, one on each corner
   of the platform rim (inside the platform's footprint, as in the picture),
   in dark indigo / navy with a slight sheen. Each has a short stepped base
   and a ring near the bottom like the picture. No visible stacked segments.
   About the same height as now (~85 studs). They must not block the floor.
3. **Few, good trees.** Remove all 42 old trees and all 25 bushes. Place
   about 6-10 full, nice-looking 3D model trees in 2-4 small clumps, near
   the valley edges and well away from the platform.
4. **Rocks and cliffs.** Remove all 131 old boulders and 70 pebbles. Place
   roughly 10-20 large, rounded, natural 3D rock models, plus 2-4
   flat-topped cliff (mesa) formations near the valley edges, like the
   picture.
5. **Ground.** Keep grass as the main ground and paint several large, soft,
   brown dirt patches across the valley, plus the dirt ring around the
   platform. Low hills and ridges are welcome; the area right around the
   platform stays flat.
6. **Clear sky.** Bright, sunny, mid-afternoon. Distant mountains must be
   clearly visible and saturated, not a grey haze.
7. **Fightable valley.** Every tree, rock and cliff has collision so it
   works as cover. Nothing taller than a pebble within about 60 studs of the
   platform edge. Players cannot fall off the south edge into the void.

## Non-goals

- No change to scripts in `src/` unless the spawn's path has to change (it
  should not).
- No new gameplay (no ring-out, no hazards, no destructible scenery).
- No change to the character-select showcase chamber.

## Anti-goals (failure even if it "works")

- The spires still look like stacked cylinders, or still stand off the
  corners.
- The valley still feels cluttered or still has lollipop trees.
- The floor tiles still look like ice or pastel colours.
- `ArenaSpawn` is missing, moved off the platform, or renamed, which breaks
  the teleport.
- Free models bring in scripts (free models from the Creator Store can hide
  malicious scripts).
- The game gets noticeably laggier because of huge meshes or thousands of
  parts.

## Decided by the user

- Trees and rocks are real 3D models, not shapes built from parts.
- Players fight on the platform.
- Getting knocked off is not a loss; the fight continues on the grass.

## My calls (the user can override)

- **Asset source:** free Creator Store models first, Roblox mesh generation
  only for anything that can't be found.
  - Trees: **"Yasu's Stylized Tree Pack"** by `mvyasu`, asset
    `79689531752352` (20 trees, 3 bushes, recolourable leaves). Do **not** use
    the re-upload `92359136552395` by another account (spam tags).
  - Rocks: pick from the free "low poly rock formation" results after
    looking at their thumbnails, for example `96437269007056` (one 100 x 57 x
    96 mesh, tan stone, good for a mesa). Choose earthy brown/grey rounded
    rocks that match the picture.
- **Spires** are built in Studio (smooth cone meshes or a few parts that
  read as one smooth taper), not taken from the store, because they must
  match the picture exactly.
- **Platform size** 200 x 200, keeping the current centre and height, so
  `ArenaSpawn` at (0, 7.3, -950) stays on it without moving.
- **Valley boundary:** invisible, collidable walls along the top of the
  valley rim (at least the south edge), tall enough that players can't jump
  over them.
- **Lighting targets:** keep ClockTime around 14; cut Atmosphere haze to
  near 0 and lower the density so the mountains are crisp; tune ColorGrading
  and Bloom so the grass is vivid green, not grey-green. Exact numbers are
  the builder's call, judged by screenshots against the reference picture.
- **Safety copy:** before deleting anything, move a copy of the current
  `BattleGroundMap` into `ServerStorage` as `BattleGroundMap_Backup` so the
  old map can be restored. Save the place only when the user approves the
  result.

## Settled during the builder check (my calls)

The builder-check subagent failed twice with a provider API error, so the
check was done by hand. Nothing came up that only the user can answer; these
were settled as my calls:

- **Spire shape:** Roblox's built-in cone mesh `rbxassetid://1033714` on a
  `SpecialMesh` gives a smooth, step-free taper (tested in Studio on
  2026-12-16; at `Scale = (3, 42.5, 3)` it is about 85 studs tall). The visual
  cone has `CanCollide = false`; a thin invisible cylinder inside it handles
  collision so nobody can stand on an invisible box around the needle.
- **Spire placement:** centred 6 studs in from each platform corner, at
  (+/-94, -906) and (+/-94, -1094), standing on the rim.
- **Tiles:** 20 x 20 grid of 10-stud tiles with 0.3-stud grout gaps over a
  dark slab (400 parts). Together with removing ~790 old parts, the total
  stays near today's count.
- **Dirt:** default terrain `Ground` material painted into the top layer
  with an elliptical mask (no change to terrain height).
- **Boundary:** the terrain ends at about x = +/-500 and z = -1500 / -500
  with void beyond on **all four sides**, so invisible walls go on all four
  sides, just inside those edges, up to y = 400.
- **Rebuildable:** every build step is a Luau script kept in the repo under
  `tools/map/` and run in Studio through the MCP, so the map can be rebuilt
  and reviewed. Positions come from one pure layout module that runs under
  `lune` tests like the other layout modules.
- **Live edit:** another person has joined live edit sessions in this place.
  The user should make sure nobody else is editing the map during the build.

## Left to the builder

- Exact tree species and clump positions, rock choices, mesa shapes and
  positions, dirt-patch shapes.
- The spire base and ring proportions, as long as the needle stays smooth
  and matches the picture.
- Exact lighting values.

## How to check it's done

- Screenshots from the same three cameras used in the analysis on
  2026-12-16 (oblique `(150, 60, -780) -> (0, 5, -1000)`, spire close-up
  `(80, 25, -870) -> (112, 30, -908)` adjusted to the new corner, wide
  `(0, 140, -600) -> (0, 0, -1050)`) plus one matching the reference
  picture's angle, compared side by side with the reference.
- `Workspace.BattleGroundMap.ArenaSpawn` exists and sits on the platform.
- No `Script`, `LocalScript` or `ModuleScript` anywhere inside inserted
  models.
- Workspace BasePart count does not go far above today's 869.
- A playtest: spawn on the platform, walk off each side onto the grass, walk
  to the south edge and confirm you can't fall into the void.
