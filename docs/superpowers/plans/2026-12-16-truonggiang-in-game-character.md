# Giang_Prime (Truong Giang) in-game character — implementation plan

> **For agentic workers:** Steps use checkbox (`- [ ]`) syntax for tracking. Inspect the Blender file with Blender MCP; change Studio state with Roblox Studio MCP (use the `studio_id` from `list_roblox_studios`).

**Goal:** After a player picks **Giang_Prime** in the selection showcase and confirms, they spawn in the BattleGround arena **as the Blender character** (instead of a default Roblox avatar), with locomotion animations from Blender, correct R15 physics, working respawn, and other players seeing the same character.

**Architecture:** The character template is the existing place-only R15 rig `ReplicatedStorage.TruongGiangCharacter`. A new server module clones and prepares it as the player's `Character` at Confirm (and on later respawns) when the picked catalog entry names a `characterModelName`. Locomotion clips are baked from the Blender actions into `src/shared/animations/` (same KeyframeSequence path as `TruongGiangHome`), played by a new client controller, and delivered to other clients either as uploaded Animation assets or per-client playback of the baked data (Task 6 decides). The selection preview keeps its current code path.

---

## 1. What exists today (verified 2026-12-16)

### Blender — `Characters/Giang_Prime/Animation/TruongGiang.blend` (newest, saved Dec 15 18:03)

- Rig `FluidControllers`, custom property `tg_facing == "+Y"` (correct per `AGENTS.md`), 24 fps, scene range 1–15. Do not save this file; treat as read-only.
- Render-visible mesh set is **identical** to `TruongGiang_Home.blend` (same vertex counts and materials for `Head`, `TG_Hair`, `SM_BadmintonRacket` and all 14 `R15-*` meshes): the Studio model already matches the latest art, so no re-export/re-upload is needed.
- Visible export set ≈ 23,890 tris: `Head` 1,062 (Subsurf), `TG_Hair` 5,840, `SM_BadmintonRacket` 15,000, 14 `R15-*` body parts 62–268 each. The file also contains hidden workshop/face-rig junk (`Armature`, `ClassicFaceControls`, shape helpers) — never export it.
- 7 actions on `FluidControllers` (112 fcurves each):

| Action | Frames | Length | Loop? (first pose vs last pose) | State in game |
|---|---|---|---|---|
| `Cough_ShoulderRest` | 1–97 | 4.00 s | one-shot (diff 1.87) | Baked → `src/shared/animations/TruongGiangHome.lua`, used as showcase home animation |
| `Walk_Smash_Lean` | 1–144 | 5.96 s | one-shot (diff 2.91) | Not used |
| `Run_Forward` | 1–15 | 0.58 s | **seamless loop** (diff 0.0000) | Not used |
| `Walk_Backward` | 1–21 | 0.83 s | **seamless loop** | Not used |
| `Walk_Left` | 1–21 | 0.83 s | **seamless loop** | Not used |
| `Walk_Right` | 1–21 | 0.83 s | **seamless loop** | Not used |
| `Walk_Slow` | 1–21 | 0.83 s | **seamless loop** | Not used |

- There is **no** idle, jump, fall or land action in the file.

### Roblox Studio — place **BattleGround** (placeId 138371446255513, Edit)

- `ReplicatedStorage.TruongGiangCharacter` (place-only, not in `src/`, protected by `$ignoreUnknownInstances` in `default.project.json`):
  - `Humanoid` (RigType R15, HipHeight 1.683, WalkSpeed 16, JumpPower 50, UseJumpPower true, AutomaticScalingEnabled true) + `Animator`.
  - 15 R15 `MeshPart`s + `Head` (MeshPart) + `TG_Hair` + `SM_BadmintonRacket` + `HumanoidRootPart` (Part 2×2×1, Transparency 1) + hidden `LowerTorso` (Transparency 1) + `LowerTorsoCover` (Part, welded to LowerTorso, same navy colour).
  - 15 `Motor6D`s (`Root`, `Waist`, `Neck`, `Left/RightShoulder/Elbow/Wrist/Hip/Knee/Ankle`), identity-rotation C0/C1 at the Blender joint pivots. Hair welded to Head, racket welded to RightHand.
  - Texture IDs are the v4 hires set (UpperTorso `122491825391947`, LeftArm `92127710848974`, RightArm `116818509868967`, LeftLeg `117760727045441`, RightLeg `126903877279015`, Head `112873558293449`, racket `135807244456202`).
  - Stored pose: pivot (0, 102.683, 30), identity rotation; root is 2.683 studs above the soles; bounding box ≈ 4.24 × 5.48 × 4.12 studs (racket included). Model `PrimaryPart = HumanoidRootPart`.
  - Template collision is preview-only: only `UpperTorso` has `CanCollide = true`; everything else is false. Stock R15 has `HumanoidRootPart`, `UpperTorso`, `LowerTorso`, `Head` colliding (limbs false).
- `StarterCharacterScripts` is **empty**. A server-cloned rig gets no engine `Animate` script, no character sounds.
- `Workspace.BattleGroundMap.ArenaSpawn` is the only SpawnLocation, at (0, 7.35, -950), size 8×0.2×8.

### Code today

- `src/client/PreviewRig.lua` clones the template into `ShowcaseChamber`, anchors the root, turns it 180° (face toward the show camera), rests it on floor y = 0, plays via `HomeAnimation`.
- `src/client/HomeAnimation.lua` turns baked data (or an asset-id string) into a `KeyframeSequence`, registers it with `KeyframeSequenceProvider:RegisterKeyframeSequence`, plays it through the rig Animator. Hardcodes `Loop = false`, `Priority = Action`, and `holdLastPose` for one-shots. Cache is keyed by the data table.
- `src/shared/CharacterCatalog.lua` first entry: `id = "truonggiang"`, `name = "Giang_Prime"`, skins `"Uniform"` / `"Casual"` (labels + accent colour only — no visual difference), `homeAnimation = "TruongGiangHome"`, `previewModelName = "TruongGiangCharacter"`, no `userId`/`gamepassId`/`portraitModule`.
- `src/server/init.server.lua` `ConfirmSelection`: validates the pick and entitlement, sets player attributes `chosenCharacter`, `chosenSkin`, teleports the player's **default Roblox avatar** to `ArenaSpawn.CFrame * CFrame.new(0, 3.5, 0)`, sets `enteredBattleGround = true`. Nothing in the game uses `chosenCharacter` beyond that — the player still plays as their own Roblox avatar.
- `src/client/ScreenSetup.lua` hides and freezes the engine-spawned avatar during the showcase (`hideCharacter`) and on `enteredBattleGround` restores the **current** `player.Character` in `exitShowcase()` by running `showDescendant` on every descendant, unanchoring the root, restoring `WalkSpeed` and switching the camera to `Custom` with `CameraSubject = humanoid`.
- `src/shared/portraits/TruongGiang.lua` exists (128×128 pixel data) but is unwired; `tests/catalog_test.luau` asserts `portraitModule == nil` ("image APIs are blocked"). `EditableImage` path untested since.
- Tests: `lune run tests/run.luau` (pure modules only, see `tests/shim.luau`). `tests/catalog_test.luau` asserts the current `truonggiang` fields and count 37.

## 2. Gaps to close

1. **No playable in-game body.** Confirming a pick spawns the player's default Roblox avatar. The character exists only inside the selection showcase.
2. **No live-rig physics setup.** The template's collision flags are for the anchored preview; `Humanoid.AutomaticScalingEnabled` is true; nothing prepares a clone for walking/physics.
3. **No locomotion animations.** 6 of 7 Blender actions are un-baked; there is no idle/jump/fall. The baked path also always plays non-looping `Action`-priority tracks.
4. **No character controller client-side.** Nothing drives walk/run/idle/jump on a live custom character, and the engine's default `Animate` script is not present on a server-built rig.
5. **Server has no respawn handling for custom rigs.** After a Reset/respawn the engine spawns the default avatar again.
6. **`ScreenSetup` would break the rig's hidden LowerTorso.** `exitShowcase` restores every descendant even if it was never hidden: for parts with no saved `originalState` it sets `Transparency = 0`, which would reveal `LowerTorso`'s hidden mesh (the old skin-coloured look) over `LowerTorsoCover`.
7. **Cross-client animation replication is unsolved.** Locally registered KeyframeSequence ids only play on the client that registered them; other players would see a sliding, non-animated character unless animations are real uploaded assets or every client drives playback (Task 6).
8. **Polish gaps:** `Casual` skin is visually identical to `Uniform`; portrait module parked; `Walk_Smash_Lean` unused; no character sounds.

## 3. Decisions needed before/within implementation

- **Missing clips (Idle/Jump/Fall/Land):** recommended path — idle holds the rest pose (no track), airborne keeps the rest pose or last ground clip; authoring proper Blender actions is a follow-up task (Task 8). Confirm this is acceptable for the first playable version.
- **Which loop is "moving":** the game currently has one speed (`StarterPlayer.CharacterWalkSpeed`, 16) and no sprint input. Recommended — normal ground movement plays `Walk_Slow` (speed-matched via `AdjustSpeed`), and a new LeftShift sprint (WalkSpeed 24, `Run_Forward`) is optional polish. Simplest alternative if no new input is wanted: play `Run_Forward` for all ground movement and keep `Walk_Slow` for later.
- **Skins:** keep both skins identical for now (no work), or produce a `Casual` texture set in Blender + uploads (extra art/upload work; the account previously returned moderation 403 on image uploads). Recommended: defer.
- **Task 6 route:** attempt real Animation asset uploads first; fall back to all-clients baked playback if upload is blocked or retargets badly (same hybrid stance as the home-animation spec).

## 4. File structure

| File | Status | Responsibility |
|---|---|---|
| `tools/character/bake_actions.py` | new | Blender Python: bake named `FluidControllers` actions from `TruongGiang.blend` to Lua data modules (reuses the joint mapping/scale proven in `TruongGiangHome.lua`) |
| `src/shared/animations/TruongGiangWalkSlow.lua`, `TruongGiangRunForward.lua`, optional `TruongGiangWalkBackward/Left/Right`, `TruongGiangSmashLean` | new (generated) | Baked joint tracks, `loop = true`, `priority = "Movement"` (SmashLean: loop false, Action) |
| `src/client/HomeAnimation.lua` | modify | Respect `data.loop` and `data.priority`; keep `holdLastPose` only for non-loops |
| `src/shared/CharacterCatalog.lua` | modify | New optional `characterModelName` + validation; set `"TruongGiangCharacter"` on `truonggiang` |
| `src/shared/CharacterAnimationSets.lua` | new | Pure data: character id → `{ walk = moduleName, run = moduleName, emote? }` |
| `src/server/CharacterRigs.lua` | new | Clone/prepare/assign a live R15 rig, respawn replacement |
| `src/server/init.server.lua` | modify | Confirm handler spawns the rig when `characterModelName` is set; respawn hook |
| `src/client/ScreenSetup.lua` | modify | Restore only parts that were hidden; re-attach camera on later characters after exit |
| `src/client/CharacterAnimator.lua` | new | Plays baked walk/run loops on custom-rig characters from Humanoid state |
| `src/client/init.client.lua` | modify | Start `CharacterAnimator` |
| `tests/catalog_test.luau`, new `tests/animations_test.luau`, `tests/run.luau` | modify/new | Cover new catalog field and baked animation modules |

---

### Task 1: Bake the Blender actions into shared animation modules

**Files:** create `tools/character/bake_actions.py`; generate `src/shared/animations/TruongGiangWalkSlow.lua`, `src/shared/animations/TruongGiangRunForward.lua` (and optionally `TruongGiangWalkBackward.lua`, `TruongGiangWalkLeft.lua`, `TruongGiangWalkRight.lua`, `TruongGiangSmashLean.lua`).

**Details:**
- Script runs against `Characters/Giang_Prime/Animation/TruongGiang.blend` read-only (via Blender MCP `execute_blender_code` injecting the file text, or headless Blender). First assert `FluidControllers["tg_facing"] == "+Y"` (per `AGENTS.md`). Never save the `.blend`; at the end restore the action to `Run_Forward` and frame 1.
- For each requested action: set `FluidControllers.animation_data.action` and its slot, evaluate frames `frame_start..frame_end` at 24 fps, and for each of the 15 joints (`LowerTorso`←`HumanoidRootPart` as in `TruongGiangHome.lua`'s `joints` list) compute the same local joint transform the existing bake used (`Motor6D.Transform` flat 7 numbers/frame: x, y, z, qx, qy, qz, qw; studs; parent-first `joints` list unchanged).
- Module format: identical to `TruongGiangHome.lua` plus two new header fields — `loop = true` for the five cyclic clips, `loop = false` for `Walk_Smash_Lean`; `priority = "Movement"` for the locomotion clips (SmashLean `"Action"`). Leave `TruongGiangHome.lua` untouched; `HomeAnimation` defaults missing `loop`/`priority` to false/Action.
- Expected outputs: `Walk_Slow` 21 frames, `Run_Forward` 15 frames, `Walk_Backward/Left/Right` 21 frames, `Walk_Smash_Lean` 144 frames. Loops already verified mathematically constant between first and last frame (see §1).
- Do not touch face rigs, shape keys, or the hidden helper objects; only sample `FluidControllers` pose bones.

**Verify:**
- [ ] `Run_Forward` and `Walk_Slow` modules parse under lune and have 15/21 frames, 15 joints, 7 values per joint per frame.
- [ ] Sample a mid-frame (e.g. `Walk_Slow` frame 11) joint transforms and compare against Blender's evaluated pose (4-decimal agreement, same method as the earlier home-animation check).
- [ ] Loop seam: frame 1 and frame N transforms identical.

### Task 2: Loop/priority support in `src/client/HomeAnimation.lua`

**Files:** modify `src/client/HomeAnimation.lua`.

**Details:**
- `buildSequence(data)`: `sequence.Loop = data.loop == true`; priority from `data.priority` — `"Movement"` → `Enum.AnimationPriority.Movement`, otherwise `Enum.AnimationPriority.Action` (current behaviour). `sequence.Priority` is set at build time; the existing `registeredByData` table-keyed cache stays valid because each module has a fixed priority.
- `play(rig, ref)`: for baked data, `track.Looped = data.loop == true`; call `holdLastPose(track)` only when not looping. For string (`rbxassetid://`) refs keep today's behaviour (non-looping, Action priority) unless a string clip needs overrides later.
- No change to the preview path: `ShowcaseChamber` still calls `rig:play(loadAnimation(character.homeAnimation))` with `TruongGiangHome` (loop absent → false, priority absent → Action).

**Verify:**
- [ ] Showcase regression: picking Giang_Prime still plays the 4 s cough once and holds the shoulder-rest pose.
- [ ] A looping module played on the preview rig loops seamlessly and is not frozen by `holdLastPose`.

### Task 3: Catalog field + animation set data + tests

**Files:** modify `src/shared/CharacterCatalog.lua`, `tests/catalog_test.luau`, `tests/run.luau`; create `src/shared/CharacterAnimationSets.lua`, `tests/animations_test.luau`.

**Details:**
- `CharacterCatalog`: add optional `characterModelName: string?` to `CharacterDef` and `CharacterSpec`, pass through in `character()`, validate exactly like `previewModelName` (non-empty string when present). Set `characterModelName = "TruongGiangCharacter"` on the `truonggiang` entry. Keep `previewModelName` as-is so the showcase is untouched.
- New `src/shared/CharacterAnimationSets.lua` (pure table, no Roblox APIs, lune-loadable):
  ```lua
  return {
      truonggiang = {
          walk = "TruongGiangWalkSlow",
          run = "TruongGiangRunForward",
          -- emote = "TruongGiangSmashLean", -- optional, Task 8
      },
  }
  ```
  plus a `validate()` that checks every value is a non-empty string.
- Tests: in `tests/catalog_test.luau`, assert `characters[1].characterModelName == "TruongGiangCharacter"`, others nil, and `validate` rejects an empty `characterModelName`. New `tests/animations_test.luau`: require `CharacterAnimationSets`, `validate()`, then for every referenced module name require `../src/shared/animations/<name>` and assert it has `fps`, `frameCount`, 15 joints, matching tracks, and (for locomotion loops) `loop == true`, `priority == "Movement"`. Register it in `tests/run.luau`.

**Verify:**
- [ ] `lune run tests/run.luau` passes.

### Task 4: Server — spawn the rig as the player's character

**Files:** create `src/server/CharacterRigs.lua`; modify `src/server/init.server.lua`.

**Details:**
- `CharacterRigs.lua` (server ModuleScript):
  - `getTemplate(name)`: `ReplicatedStorage:FindFirstChild(name)` cached; error/return nil when missing.
  - `ROOT_TO_SOLE = 2.683` (root 102.683 → soles 100.000 in template space). Spawn placement `spawnCFrame * CFrame.new(0, ROOT_TO_SOLE + 0.15, 0)` via `model:PivotTo(...)` (template rotation is identity, so soles parallel the spawn surface); tune offset in playtest so feet rest on the platform without sinking or bobbing.
  - `prepare(model, characterId)` — live-play property parity on the clone (never mutate the ReplicatedStorage template):
    - All `BasePart`s `Anchored = false`.
    - Collision parity with stock R15: `HumanoidRootPart.CanCollide = true` (stays transparent), `UpperTorso.CanCollide = true`, `LowerTorso.CanCollide = true` (invisible collider; `LowerTorsoCover` stays `CanCollide = false`, `Massless = true`, welded), `Head.CanCollide = true`; limbs stay `CanCollide = false`.
    - `TG_Hair` and `SM_BadmintonRacket`: `CanCollide = false`, `Massless = true` (already true in template).
    - `Humanoid`: `AutomaticScalingEnabled = false`; keep `RigType = R15`, `HipHeight = 1.683` (expected match: root center 2.683 − root half-height 1 ≈ standing height; adjust only if playtest shows float/sink), `WalkSpeed = 16`, `JumpPower = 50`, `UseJumpPower = true`.
    - `model:SetAttribute("characterId", characterId)` (client animator lookup key); `model.PrimaryPart = model:FindFirstChild("HumanoidRootPart")`.
  - `assign(player, characterDef): Model?`: clone template, `model.Name = player.Name`, `prepare`, place at ArenaSpawn (`Workspace.BattleGroundMap.ArenaSpawn`; warn + return nil when missing), `model.Parent = workspace`, then `player.Character = model` and destroy the old character. (Roblox custom-character pattern; confirm in playtest whether the client fires `CharacterAdded` for manual assignment and adapt `CharacterAnimator`/`ScreenSetup` to also watch `GetPropertyChangedSignal("Character")` if not.)
- `init.server.lua` `ConfirmSelection` handler:
  - Keep validation, entitlement and the `enteredBattleGround` one-way guard exactly as now.
  - After setting `chosenCharacter` / `chosenSkin`: if `found.characterModelName` then `CharacterRigs.assign(player, found)`; on success set `enteredBattleGround = true`; on failure (template/ArenaSpawn missing) warn and fall through to the existing `teleportToBattleGround(player)` default-avatar path so the game still works.
  - Else unchanged existing teleport path.
- Respawn: in `onPlayerAdded`, connect `player.CharacterAdded`. If `player:GetAttribute("enteredBattleGround")` is true, the picked catalog entry has `characterModelName`, and the new character is not the rig we just assigned (track via weak map / check `character:GetAttribute("characterId") == nil`), swap: destroy the engine-spawned default avatar and `CharacterRigs.assign(player, found)`, placing at `ArenaSpawn` (the engine's respawn point). Guard so assigning our rig never re-enters the swap.

**Verify:**
- [ ] Pick Giang_Prime → Confirm: player is the rig at ArenaSpawn, controllable, camera follows.
- [ ] Pick Detective → Confirm: default behaviour unchanged.
- [ ] Esc → Reset Character as Giang_Prime: respawns as the rig at the arena, repeatable.
- [ ] Replayed Confirm does nothing extra (`enteredBattleGround` guard).
- [ ] Template in ReplicatedStorage still has its preview flags/transparency after playtests.

### Task 5: Client — ScreenSetup fixes + locomotion animator

**Files:** modify `src/client/ScreenSetup.lua`, `src/client/init.client.lua`; create `src/client/CharacterAnimator.lua`.

**Details:**
- `ScreenSetup.lua`:
  - `showDescendant`: if `originalState[descendant] == nil`, leave the part/detail untouched instead of forcing `Transparency = 0` (only `HumanoidRootPart` may be forced invisible). This keeps `LowerTorso` (original Transparency 1) hidden and avoids touching parts of a rig that was never hidden.
  - `exitShowcase`: restore only descendants that have saved state; then for the current `player.Character` unanchor `HumanoidRootPart`, set `camera.CameraType = Custom` and `camera.CameraSubject = humanoid`, and restore `WalkSpeed` if it was zeroed. Add a post-exit `player.CharacterAdded` hook (replacing the disconnected showcase one) that re-points `camera.CameraSubject` to the new humanoid so replaced/respawned characters keep the follow camera. Don't depend on the rig being the old default avatar.
- New `src/client/CharacterAnimator.lua`, started from `init.client.lua`:
  - Binds to `player.Character` and `CharacterAdded` (and if needed `GetPropertyChangedSignal("Character")`). Only acts on characters carrying a `characterId` attribute whose id has an entry in `CharacterAnimationSets`.
  - Loads each module named in the set via the shared animations folder (reuse `HomeAnimation.play(character, data)` for looped Movement-priority tracks; state transitions only call it, never per frame).
  - Each frame (or on Humanoid state change): planar speed from `HumanoidRootPart.AssemblyLinearVelocity` (XZ) and `grounded = humanoid.FloorMaterial ~= Enum.Material.Air`. States: idle → stop tracks (rest pose holds); grounded & moving → play `run` when speed ≥ run threshold else `walk`, optional `AdjustSpeed(speed / referenceSpeed)` to avoid foot sliding; airborne → stop or hold (no clip yet); dead → stop and clean up tracks on `CharacterRemoving`.
  - Only the local player's character is driven here when Task 6 route A succeeds; route B extends the same controller to every character in Workspace.
- Keep the selection preview unaffected (`PreviewRig`/`ShowcaseChamber` untouched).

**Verify:**
- [ ] After Confirm, moving plays the walk loop, stopping returns to rest pose, no animation tracks accumulate across state changes.
- [ ] After exitShowcase the navy `LowerTorsoCover` band is visible and the hidden LowerTorso mesh is not (no skin-coloured band).
- [ ] During the showcase the avatar stays hidden and the preview + home animation behave as before.

### Task 6: Cross-client animation delivery (risk gate)

**Problem:** `KeyframeSequenceProvider:RegisterKeyframeSequence` gives a id valid only on the registering client. Tracks played from it on the local character do not replicate to other clients; the server-built rig also has no engine `Animate` script, so nothing plays for other players. Choose and verify one route before calling the character done:

- **Route A (try first) — real Animation assets.**
  - Export each R15-joint action from Blender as FBX containing only a 16-bone armature named with the standard R15 joint names (`HumanoidRootPart` + of the 15 parts' names), baked 24 fps, no meshes/shape keys. Upload via Roblox Studio MCP Open Cloud (`open_cloud_invoke`, `POST /assets/v1/assets`, `assetType = "Animation"`, scopes `asset:read` + `asset:write`) and poll moderation.
  - Put the returned `rbxassetid://…` in `CharacterAnimationSets` and let `HomeAnimation`/the animator load it as a plain `Animation` (`Looped = true`, `Priority = Movement`).
  - Verify on the Studio rig by pausing at sampled frames and comparing joint rotations against Blender (same method used for the home clip), then two-client Local Server test: second client sees limbs move.
  - Historical caveat: earlier upload `127895529626640` retargeted onto the wrong rig because it was produced against the auto-setup avatar; our rig is the verified manual R15 rig. If 403/moderation or retargeting is wrong again → Route B.
- **Route B (fallback) — per-client playback of baked KeyframeSequences.**
  - Each client runs `CharacterAnimator` for every custom-rig character in Workspace (own + others). State comes from replicated Humanoid properties (`MoveDirection`, `FloorMaterial`, root velocity); no animation replication is used. Local Animator playback on non-owned characters stays local to that client.
  - Verify two-client Local Server: both clients play the same loops on each other's rig; no double-play on the local character.

**Verify:**
- [ ] Chosen route documented (append result to this plan or a short spec note) and tested with a 2-player Local Server run.

### Task 7: Full verification, review and save

**Files:** none new; checklist.

- [ ] `lune run tests/run.luau` passes.
- [ ] Studio playtest checklist:
  - Showcase regression (pick Giang_Prime → model shows, cough home animation plays once).
  - Confirm as Giang_Prime → rig at ArenaSpawn; walk/run/idle transitions; feet on platform (no sink/float); collision with platform, arena edges, rocks/mesas; jump works; racket stays in right hand and swings with the arm; hair attached; LowerTorsoCover visible; no detached parts.
  - Reset Character → respawns as rig, repeatable.
  - Other character picks unchanged; Confirm replay safe.
  - 2-player Local Server: other client sees the rig and its animations.
  - ReplicatedStorage template unchanged afterwards.
- [ ] Save/publish the place (Studio MCP) once verified; remember `TruongGiangCharacter` is place-only and survives Rojo sync only via `$ignoreUnknownInstances`.
- [ ] Per `AGENTS.md`: fresh Opencode Deepseek v4.1 Flash subagent review of any code changes, looping until it says CONFIRM (new session each round). Blender art/export verification is excluded from that gate — ask the user if they want a Blender re-check.

### Task 8: Polish (after the playable character works)

- [ ] **Skins:** currently `Uniform` and `Casual` look identical. Decide with the user: leave identical, or author a Casual texture set in Blender + upload, applied server-side when building the rig from `chosenSkin` (client/other players must see it too, so apply on the server).
- [ ] **Missing clips:** author Idle (loop), Jump, Fall, Land actions in Blender, bake with `bake_actions.py`, add to `CharacterAnimationSets` and the animator; until then idle is rest pose and airborne holds pose.
- [ ] **Sprint (optional):** LeftShift → `WalkSpeed = 24` + `Run_Forward` loop; normal speed 16 uses `Walk_Slow`. If skipped, switch the walking mapping so normal movement uses whichever clip looks right at 16 studs/s.
- [ ] **Emote (optional):** bake `Walk_Smash_Lean` (144 frames, one-shot) as `TruongGiangSmashLean` and trigger from an input (use the Input Action System per Roblox best practices) or as an alternate preview clip.
- [ ] **Portrait:** `src/shared/portraits/TruongGiang.lua` exists; test whether `AssetService:CreateEditableImage` works in this place now and, if so, set `portraitModule = "TruongGiang"` and update `tests/catalog_test.luau` (currently asserts nil).
- [ ] **Character sounds:** add jump/land sounds (engine `RbxCharacterSounds` doesn't attach to server-built rigs).

## 5. Out of scope

- Face rig / shape-key facial animation and the hidden face-rig armatures in the `.blend` (do not export them).
- Re-exporting/re-uploading meshes or textures (verified identical to the existing v4 model).
- Custom rigs for the other 36 catalog characters (they stay default avatars).
- Saving the chosen character across server sessions (attributes are session-only today).
- A gamepass for `truonggiang` (free).
- Using the character as the player's default spawn before Confirm (showcase flow unchanged).
