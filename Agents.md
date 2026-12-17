#Code Behavior

- If user show a bug it mean they tested it
- Except blender, After finish a Task or finish coding. Always the Opencode Deepseek v4.1 Flash as Subagent model to review the code again, continue until the rewiewer said confirm, create new subagent session everytask, do not resume it. with Blender, ask the user if they want to check again
- Dont touch Animation or anything related to it unless you a Claude model, ask user again if they really want to use this model to animate
- When said out the bugs, say details location, show off the code  which is a bugs, check for the related files which can be afftect and way to fix
- In long task, dispatch subagent to do it, should use the free model
- If you are qwen 4 35b a3b, do not use that same model as subagent

#Character Facing (Blender, Fluid rig) - REMINDER

- Characters rigged with the Fluid rig (`FluidControllers`) face **+Y** in Blender. Front view = camera at +Y looking toward -Y (Ctrl+Numpad1 in Blender), NOT the default -Y front view
- `.l` bones / `R15-L*` parts = the character's LEFT side, at **-X**. `.r` / `R15-R*` = RIGHT, at **+X**
- Put the face, shirt logo, hair fringe and held items (rackets, tools) on the **+Y** side. Painting them on -Y mirrors left/right and the face ends up on the back of the head in Roblox
- Forward for animation is +Y: walk toward +Y (Root local Z negative), and lean forward means the head tilts toward +Y. Elbows/knees bend correctly with the rig's original Limit Rotation constraints. Do NOT flip those limits; if an elbow or knee won't bend, the pose is facing the wrong way
- Before any texture, pose or animation work, check `FluidControllers["tg_facing"] == "+Y"` and render from the +Y side to confirm the face is visible
- Truong Giang was fixed to +Y on 2026-12-14 (backups in `Characters/Giang_Prime/_backup_before_facing_fix/`). The badminton racket is in the right hand (`wrist.r`)
