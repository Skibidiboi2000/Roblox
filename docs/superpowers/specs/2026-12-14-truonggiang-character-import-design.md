# Truong Giang whole-character import (preview)

Date: 2026-12-14
Status: Approved by user (racket included, preview use only)

## Goal

Picking Truong Giang in the character-select showcase shows his actual
Blender character (body meshes, head, hair, badminton racket in his right
hand) playing `Cough_ShoulderRest`, instead of the default blue R15 dummy.
Spawn behaviour does not change.

## Source

`Characters/Giang_Prime/Animation/TruongGiang_Home.blend` (headless Blender,
read-only; the file is never saved). `Static/TruongGiang.blend` is the same
character without animation plus workshop junk, and is not used.

Export set (render-visible only):

- 14 R15 body meshes (`R15-LFoot` … `R15-UpperTorso`), bone-parented to
  `FluidControllers` — exported at rest pose, world transforms baked.
- `Head` (subsurf applied by the exporter).
- `TG_Hair`.
- The badminton racket (right hand) — all visible racket parts.
- Excluded: `Armature` face rig, `ClassicFaceControls`, R6 body, helper
  meshes (`Mouth Boolean`, planes, cases).

## Export

Mesh-only FBX (no armature), embedded textures/materials, modifiers applied,
`global_scale` set so the character arrives about 5.1–5.4 studs tall in
Roblox. Record before upload: per-mesh triangle counts (must be under
Roblox's per-mesh limit), materials/colours/textures, overall height.
Orientation check feature: racket gripped in the right hand (+X side in
Blender, character faces +Y); after import the racket must be on the
character's right and the face toward the showcase camera.

## Upload and insert (Roblox import skill flow)

Requires **Publish & manage assets → `asset:write` + `asset:read`** granted
and the export folder approved in MCP Permissions; uploads create permanent
assets on the user's account (user consented to the plan on 2026-12-14).

1. Open Cloud `POST /assets/v1/assets`, `assetType = "Model"`, FBX as
   `fileContent`, creator from `game.CreatorId`/`StudioService:GetUserId()`.
   Poll the operation; require `moderationState = Approved` before inserting
   (pending: report the ID and stop — never re-upload).
2. Upload `TruongGiangHome.fbx` (rig-only, already exported and verified)
   as `assetType = "Animation"` the same way.
3. `insert_asset` the Model into the place, then `auto_setup_avatar`
   (Development / experience-only) to rig it as R15.
4. Verify in Studio: part count and names, triangle counts, colours,
   height in studs (repair scale by pivoting if off), facing/racket side.
   Fix transforms/colours on the inserted copy only.

## Game wiring (as built, v3 2026-12-15)

- Character mesh: Model `74556566246600` (Approved), exported from the updated
  `TruongGiang_Home.blend` (new `TG_Head_Cartoon` face).
- **Why not auto-setup:** the importer turns the model 180° (face at +Z), and
  `auto_setup_avatar` then labelled parts by position as if the front were -Z,
  so its `LeftHand` was really his right hand (racket hand). Every baked joint
  rotation was applied to the mirrored limb: the cough went behind the head,
  he leaned backwards and the racket floated off the wrong hand. Its
  skinned/cage output also drew a dark bar across the waist mid-clip. Rotating
  the input to -Z before auto-setup fixed the labels but not the bar.
- **Rig as built (manual, rigid R15):** inserted mesh turned 180° so the face
  is at -Z (standard Roblox front), scaled so 1 Blender unit = the bake's
  `STUD_SCALE` (1.05857; UpperTorso 1.6 BU tall), `R15-*` parts renamed to R15
  names (Blender `.r`/`R15-R*` = RightX at +X). `HumanoidRootPart` at the
  LowerTorso bone head; 15 `Motor6D`s with identity-rotation C0/C1 placed at
  each Blender bone head converted `(x, z, -y) * STUD_SCALE`, which is exactly
  the joint pivot `bake.py` uses. Hair welded to Head, racket welded to
  RightHand. Textures: head `112873558293449`, body `116581469562674`,
  racket `135807244456202` (`Characters/Giang_Prime/Textures/TG_Racket.png`,
  rasterised from the racket's two Blender materials onto its UVs: green
  frame, near-black strings/grip); hair colour 30/28/26. All `Archivable=true`.
- **Sharp clothes (v4):** the Blender body texture is a 1024 atlas where each
  part only gets a small patch (torso about 388x165 px), so Roblox showed it
  blurry. `export_character_hires.py` (temp dir) re-exports the meshes with
  each body group's UVs stretched to fill 0..1, as Model `128767465131177`.
  `hires_textures.py` cuts each group out of the atlas, upscales it 8x with
  EPX, smooths each colour region (blur radius 4 at 8x, keeps the logo rings)
  and saves a 1024 texture per group in `Characters/Giang_Prime/Textures/`:
  UpperTorso `122491825391947`, LeftArm `92127710848974`, RightArm
  `116818509868967`, LeftLeg `117760727045441`, RightLeg `126903877279015`
  (arm/leg textures also cover hand/foot). The importer left every part at
  y=-1,000,000 with the layout in `PivotOffset`; positions were restored from
  that before rigging.
- The LowerTorso is solid navy (RGB 40,42,58) in Blender, but neither of its
  meshes would render a new texture or colour in Studio (it kept drawing the
  old skin-coloured look). It is now `Transparency = 1` and a welded,
  non-colliding `LowerTorsoCover` Part of the same size draws the navy band.
- `default.project.json`: ReplicatedStorage has `$ignoreUnknownInstances`, so
  a running `rojo serve` no longer deletes the place-only rig.
- Verified in Studio by pausing the track at frames 1–97: part rotations
  relative to the root match Blender's evaluated pose to 4 decimals (frames
  16/40/64/80), cough hand reaches the mouth, racket rests on the right
  shoulder, pose returns to rest.
- The rig lives in **ReplicatedStorage** as `TruongGiangCharacter` (not in
  Rojo `src/`; a fresh `rojo build` would lose it). Place version 17.
- Catalog: `previewModelName = "TruongGiangCharacter"`, `homeAnimation =
  "TruongGiangHome"` (baked Lua). No `homeAnimationId`: uploaded Animation
  `127895529626640` was retargeted onto the wrong rig.
- `PreviewRig.showReplicated` clones the rig (cached in `rigsByKey`) and uses
  the same half turn and floor placement as avatars/dummy (no yaw/offset
  parameters any more). Clone failure → dummy.
- `HomeAnimation.play` accepts an asset ID string or baked data; baked
  sequences cache by data table. Priority `Action`, fade 0.15 s, no loop. The
  track is paused 0.05 s before its end so the final pose (racket resting on
  the shoulder) holds instead of dropping back to the standing pose.
- Showcase lighting: pillar glow range cut from 24 to 7 so the cyan light no
  longer reaches the character, plus a white `SpotLight` (brightness 2, range
  14, angle 70) at (0, 5, 5) aimed at the character so it shows its texture
  colours.
- Superseded assets left on the account (cannot be deleted over Open Cloud):
  Model `98128503618429` (v1), Animation `127895529626640` (bad retarget),
  Image `78152445350114` (Rejected old face).

## Error handling

- Scopes missing or upload `403` (moderated account) → stop before upload,
  report the exact toggle/account state needed; game keeps working with the
  dummy + baked animation.
- Moderation pending/rejected → report asset ID and state; do not re-upload.
- Asset load failure at runtime → warn + rest pose (existing `pcall` paths).

## Testing

- Export verification: re-import FBX headless; bone/mesh names, triangle
  counts, height, racket side.
- Studio playtest: pick Truong Giang → real character visible, animation
  plays (hand to mouth ~1 s, racket hand to shoulder by ~2.5 s), ends at
  rest; pick Detective mid-load → nothing plays on the wrong rig.
- `lune run tests/run.luau` passes with updated catalog assertions.
- Fresh Deepseek Flash code review loop until CONFIRM (Blender/name
  verification itself is excluded per `AGENTS.md`; user may ask for a
  Blender re-check separately).

## Out of scope

- Using the character as the player's spawn avatar.
- Face rig / shape-key facial animation, dynamic head conversion.
- Photo portrait icon (parked separately).
