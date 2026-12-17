# Truong Giang home animation: real upload first, baked fallback

Date: 2026-12-14
Status: Approved by user (hybrid approach)

## Goal

When the player picks Truong Giang in the character-select carousel, the preview
character plays `Cough_ShoulderRest` from
`Characters/Giang_Prime/Animation/TruongGiang_Home.blend` once (97 frames at
24 fps, about 4 s, no loop), then returns to the rest pose. No other character
changes behaviour.

## Context

- A baked-Lua version already exists and was verified in a Studio playtest:
  `src/shared/animations/TruongGiangHome.lua` holds per-joint Motor6D
  transforms, and `src/client/HomeAnimation.lua` registers them as a
  `KeyframeSequence` and plays it through the preview rig's `Animator`.
- The code reviewer did not confirm that version. Three defects to fix
  regardless of path:
  1. `ShowcaseChamber.playHomeAnimation` can play on the wrong rig if the
     player picks another character while the animation data is still loading
     (missing `shownKey == key` guard).
  2. `PreviewRig._stopTrack` stops but never destroys animation tracks, so
     tracks accumulate on the cached rigs.
  3. `HomeAnimation` caches registered sequences by the Blender action name
     (`data.name`), so two characters baked from the same action would share
     one sequence. Cache by the data table instead.
- The signed-in account returned `403 "User is moderated"` when uploading an
  image through Studio. Open Cloud asset scopes (`asset:read`, `asset:write`)
  were not granted when probed earlier. Either may block a real upload.

## Approaches considered

- **A. Real uploaded Animation asset.** Export an FBX from Blender with bones
  named as R15 joints, upload via Open Cloud (`POST /assets/v1/assets`,
  `assetType = "Animation"`), store the returned `rbxassetid://…` in the
  catalog, play with `Animator:LoadAnimation`. Standard and permanent, but
  may be blocked by the moderated account or missing scopes, and FBX
  retargeting onto the dummy must be verified.
- **B. Baked Lua only.** Works today with no upload. Costs a 62 KB generated
  data module and runtime sequence registration.
- **C. Hybrid (chosen).** Try A first. If the upload succeeds and the asset
  verifiably plays on the Studio dummy, delete the baked module and use the
  asset ID. If Roblox blocks the upload, keep B with the three reviewer fixes
  applied. The trigger point in `ShowcaseChamber.showCharacter` is the same
  either way.

## Design (hybrid)

### Blender export (Approach A input)

Headless Blender CLI, read-only on the `.blend` (never save it). Export only
the `FluidControllers` action `Cough_ShoulderRest` as FBX:

- Armature bones renamed to the 15 R15 joint names plus `HumanoidRootPart`
  root, using the mapping verified during the bake (`hip` → `LowerTorso`,
  `uppertorso` → `UpperTorso`, `head` → `Head`, `upperarm.l/r` →
  `Left/RightUpperArm`, `lowerarm.l/r` → `Left/RightLowerArm`, `wrist.l/r` →
  `Left/RightHand`, `R15upperleg.l/r` → `Left/RightUpperLeg`,
  `R15lowerleg.l/r` → `Left/RightLowerLeg`, `R15foot.l/r` →
  `Left/RightFoot`).
- Animation baked at 24 fps, frames 1–97, no meshes, no shape keys.
- Verify by re-importing the FBX headless and comparing bone names and a
  mid-cough pose (left hand near the head around frame 25) against the
  original file.

### Upload

Open Cloud `POST /assets/v1/assets` with `assetType = "Animation"`, display
name `TruongGiangHome_CoughShoulderRest`, `creationContext.creator` set to the
signed-in user's ID, the FBX as `fileContent`, scopes `asset:read` and
`asset:write`. Poll the returned operation until done; capture the asset ID.
A `403` (moderated account) or missing-scope error means Approach A is
blocked: stop, keep the baked path, and report exactly which permission or
account state is needed.

### Catalog and playback

- `CharacterCatalog`: add optional `homeAnimationId: string?`
  (`rbxassetid://…`). Truong Giang gets it when the upload succeeds;
  `homeAnimation` (module name) remains for the baked fallback.
- `HomeAnimation.play(rig, ref)` accepts either: an asset ID string plays via
  a plain `Animation` instance; baked data keeps the `KeyframeSequence` path.
  Same settings both ways: priority `Action`, fade-in 0.15 s, no loop.
- `ShowcaseChamber`: unchanged trigger (play when the rig shows), plus the
  `shownKey == key` guard before playing (reviewer fix 1).
- `PreviewRig._stopTrack`: `Stop(0)` then `Destroy()` (reviewer fix 2).
- `HomeAnimation` cache: keyed by the data table, not `data.name`
  (reviewer fix 3).
- If the asset path verifies in Studio, delete
  `src/shared/animations/TruongGiangHome.lua` and the baked branch.

### Error handling

- Upload blocked → baked fallback, no behaviour change for the player.
- Animation load failure at runtime → existing `pcall` + `warn`, character
  stays in rest pose.
- Wrong-rig race → guarded by `shownKey == key`.

## Testing

- `lune run tests/run.luau` passes (catalog count/fields updated if
  `homeAnimationId` is added).
- Studio playtest (automated where possible): pick Truong Giang → one track
  playing, left hand reaches the mouth mid-clip, right hand ends at the
  shoulder, clip ends at rest pose at 4 s. Pick another character during the
  load window → no animation plays on that rig. Re-pick Truong Giang →
  exactly one playing track.
- Fresh Deepseek Flash review subagent after the change, loop until it says
  CONFIRM (per `AGENTS.md`). Blender work is excluded from that review gate
  per the updated rule; ask the user before re-reviewing the bake/export.

## Out of scope

- Portrait/photo icon (parked; the pixel-embed files stay unwired).
- Face shape keys and the badminton racket prop (not part of the 15 joints).
- Replacing the blue R15 dummy with the Blender mesh.
