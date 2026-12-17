"""Bake FluidControllers actions from TruongGiang.blend to Roblox Lua animation modules.

Run inside Blender, e.g.:
  blender -b Characters/Giang_Prime/Animation/TruongGiang.blend --python tools/character/bake_actions.py -- \
      '{"action":"Walk_Slow","out":"src/shared/animations/TruongGiangWalkSlow.lua","loop":true,"priority":"Movement","referenceSpeed":2.93}'
or exec this file from the Blender MCP and call bake_action(...) directly.

Math (verified against src/shared/animations/TruongGiangHome.lua, Cough_ShoulderRest,
max abs diff < 2e-5; see verify_against_home()):
  Every joint's Motor6D.Transform rotation is
      R_roblox = C @ (Rest(bone) @ Basis(bone) @ Rest(bone)^-1) @ C^-1
  where Basis is the pose bone's matrix_basis rotation (the animated FK channels;
  all IK/CopyRotation influences on this rig are 0.0, the LimitRotation constraints
  sit inside the animated range), Rest is the bone's rest matrix (matrix_local),
  and C is the Blender->Roblox axis map (x, y, z) -> (x, z, -y), i.e. rows
  (1,0,0) / (0,0,1) / (0,-1,0). The Studio C0/C1 both carry a 180 deg Y rotation,
  which cancels in this conjugation, leaving exactly C.
  LowerTorso is the only joint with translation: the evaluated world position of
  the `hip` bone minus its rest position, mapped by C and scaled by STUD_SCALE.
  All other joints sit at their pivots (0,0,0).
  At rest pose every quaternion is identity.
"""

import json
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

STUD_SCALE = 1.05857
ARM_NAME = "FluidControllers"
FPS = 24

# (roblox part, blender bone, roblox parent) -- parent-first order, same as TruongGiangHome.lua
JOINTS = [
    ("LowerTorso", "lowertorso", "HumanoidRootPart"),
    ("UpperTorso", "uppertorso", "LowerTorso"),
    ("Head", "head", "UpperTorso"),
    ("LeftUpperArm", "upperarm.l", "UpperTorso"),
    ("LeftLowerArm", "lowerarm.l", "LeftUpperArm"),
    ("LeftHand", "wrist.l", "LeftLowerArm"),
    ("RightUpperArm", "upperarm.r", "UpperTorso"),
    ("RightLowerArm", "lowerarm.r", "RightUpperArm"),
    ("RightHand", "wrist.r", "RightLowerArm"),
    ("LeftUpperLeg", "R15upperleg.l", "LowerTorso"),
    ("LeftLowerLeg", "R15lowerleg.l", "LeftUpperLeg"),
    ("LeftFoot", "R15foot.l", "LeftLowerLeg"),
    ("RightUpperLeg", "R15upperleg.r", "LowerTorso"),
    ("RightLowerLeg", "R15lowerleg.r", "RightUpperLeg"),
    ("RightFoot", "R15foot.r", "RightLowerLeg"),
]

C_MAT = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))


def _armature():
    arm = bpy.data.objects[ARM_NAME]
    assert arm.get("tg_facing") == "+Y", "FluidControllers tg_facing != '+Y'"
    return arm


def _set_action(arm, action_name):
    act = bpy.data.actions[action_name]
    arm.animation_data_create()
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots[0]
    return act


def _fmt(v):
    v = round(float(v), 5)
    if v == 0:
        v = 0.0  # kill -0.0
    s = f"{v:.5f}".rstrip("0").rstrip(".")
    return s if s not in ("", "-") else "0"


def bake_frames(action_name, drop_last=False):
    """Return (frame_numbers, {part: [(x,y,z,qx,qy,qz,qw), ...]}) for an action."""
    arm = _armature()
    act = _set_action(arm, action_name)
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    frames = list(range(f0, f1 + 1))
    if drop_last:
        frames = frames[:-1]  # loop: last key duplicates the first pose

    rest = {bn: arm.data.bones[bn].matrix_local.copy() for bn in arm.data.bones.keys()}
    rest_rot = {bn: m.to_3x3().normalized() for bn, m in rest.items()}
    hip_rest = rest["hip"].translation.copy()

    tracks = {part: [] for part, _, _ in JOINTS}
    prev_q = {}
    for f in frames:
        bpy.context.scene.frame_set(f)
        dg = bpy.context.evaluated_depsgraph_get()
        ea = arm.evaluated_get(dg)
        hip_delta = ea.pose.bones["hip"].matrix.translation - hip_rest
        lt_trans = (hip_delta.x, hip_delta.z, -hip_delta.y)
        lt_trans = tuple(v * STUD_SCALE for v in lt_trans)
        for part, bone, _parent in JOINTS:
            basis_rot = ea.pose.bones[bone].matrix_basis.to_3x3().normalized()
            r = rest_rot[bone] @ basis_rot @ rest_rot[bone].inverted()
            r = C_MAT @ r @ C_MAT.inverted()
            q = r.to_quaternion().normalized()  # blender wxyz
            if part in prev_q and prev_q[part].dot(q) < 0:
                q = Quaternion((-q.w, -q.x, -q.y, -q.z))
            prev_q[part] = q
            t = lt_trans if part == "LowerTorso" else (0.0, 0.0, 0.0)
            tracks[part].append((t[0], t[1], t[2], q.x, q.y, q.z, q.w))
    return frames, tracks


def measure_reference_speed(action_name):
    """Ground speed (studs/s) the clip was animated for.

    A planted foot travels backward (Blender -Y) relative to the (stationary)
    root during its stance. Per cycle the body covers one full stride = 2 steps,
    so speed = 2 * (foot Y range over the cycle, Blender units) * STUD_SCALE
    / cycle duration, averaged over both feet. Foot Y extremes occur at
    plant (front) and toe-off (back), so the range is the stance travel.
    """
    arm = _armature()
    act = _set_action(arm, action_name)
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    rng = {}
    for bone in ("R15foot.l", "R15foot.r"):
        ys = []
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            dg = bpy.context.evaluated_depsgraph_get()
            ea = arm.evaluated_get(dg)
            ys.append(ea.pose.bones[bone].matrix.translation.y)
        rng[bone] = max(ys) - min(ys)
    cycle_s = (f1 - f0) / FPS  # loop length: frames f0..f1-1 distinct poses
    speeds = {b: 2.0 * r * STUD_SCALE / cycle_s for b, r in rng.items()}
    avg = sum(speeds.values()) / len(speeds)
    print(f"{action_name}: foot Y range (BU) {rng}, cycle {cycle_s:.3f}s "
          f"-> speeds {speeds}, avg {avg:.4f} studs/s")
    return round(avg, 4)


def render_module(action_name, frames, tracks, loop=None, priority=None, reference_speed=None):
    lines = [
        f"-- Baked from TruongGiang.blend action {action_name}. "
        "Generated by tools/character/bake_actions.py, do not edit by hand.",
        "return {",
        f'\tname = "{action_name}",',
        f"\tfps = {FPS},",
        f"\tframeCount = {len(frames)},",
    ]
    if loop is not None:
        lines.append(f"\tloop = {'true' if loop else 'false'},")
    if priority is not None:
        lines.append(f'\tpriority = "{priority}",')
    if reference_speed is not None:
        lines.append(f"\treferenceSpeed = {reference_speed},")
    lines.append("\t-- parent-first. Transform of each part's joint, flat array of 7 numbers per frame: x, y, z, qx, qy, qz, qw")
    lines.append("\t-- (Motor6D.Transform = CFrame.new(x, y, z, qx, qy, qz, qw)). Translation in studs.")
    lines.append("\tjoints = {")
    for part, _bone, parent in JOINTS:
        lines.append(f'\t\t{{ part = "{part}", parent = "{parent}" }},')
    lines.append("\t},")
    lines.append("\ttracks = {")
    for part, _bone, _parent in JOINTS:
        lines.append(f"\t\t{part} = {{")
        for i, vals in enumerate(tracks[part]):
            lines.append("\t\t\t" + ", ".join(_fmt(v) for v in vals) + f", -- {frames[i]}")
        lines.append("\t\t},")
    lines.append("\t},")
    lines.append("}")
    return "\n".join(lines) + "\n"


def bake_action(action_name, out_path=None, loop=None, priority=None, reference_speed="auto", drop_last=None):
    if drop_last is None:
        drop_last = loop is True
    frames, tracks = bake_frames(action_name, drop_last=drop_last)
    if reference_speed == "auto":
        # referenceSpeed is only meaningful for ground locomotion loops
        reference_speed = measure_reference_speed(action_name) if action_name in ("Walk_Slow", "Run_Forward") else None
    text = render_module(action_name, frames, tracks, loop=loop, priority=priority,
                         reference_speed=reference_speed)
    if out_path:
        os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
        with open(out_path, "w") as fh:
            fh.write(text)
        print(f"wrote {out_path}: action={action_name} frames={len(frames)} "
              f"({frames[0]}..{frames[-1]}) loop={loop} priority={priority} refSpeed={reference_speed}")
    return frames, tracks, text


def parse_lua_tracks(path):
    import re
    partnames = [p for p, _, _ in JOINTS]
    tracks, cur = {}, None
    for line in open(path):
        m = re.match(r"\s*(\w+) = \{", line)
        if m and m.group(1) in partnames:
            cur = m.group(1)
            tracks[cur] = []
        if cur and "--" in line and "," in line.split("--")[0]:
            vals = [float(x) for x in line.split("--")[0].replace(",", " ").split()]
            if vals:
                tracks[cur].extend(vals)
    return {p: [tracks[p][i:i + 7] for i in range(0, len(tracks[p]), 7)] for p in partnames}


def verify_against_home(home_path):
    """Mandatory acceptance check: bake Cough_ShoulderRest, compare to the existing bake."""
    _frames, mine = bake_frames("Cough_ShoulderRest", drop_last=False)
    home = parse_lua_tracks(home_path)
    maxd = 0.0
    worst = None
    for part, _bone, _p in JOINTS:
        assert len(home[part]) == len(mine[part]), (part, len(home[part]), len(mine[part]))
        for i, (a, b) in enumerate(zip(mine[part], home[part])):
            av = list(a)
            if sum(x * y for x, y in zip(av[3:], b[3:])) < 0:
                av[3:] = [-v for v in av[3:]]
            d = max(abs(x - y) for x, y in zip(av, b))
            if d > maxd:
                maxd, worst = d, (part, i + 1, av, b)
    print(f"verify vs {home_path}: max abs diff = {maxd:.6f} at {worst[0]} frame {worst[1]}")
    # rest pose must be identity
    frames, rest_tracks = bake_frames("Cough_ShoulderRest", drop_last=False)
    ident = max(abs(v) for part_vals in [rest_tracks[p][0] for p, _, _ in JOINTS] for v in part_vals[:6])
    print(f"Cough frame1 max |trans/quat-xyz| (identity check): {ident}")
    return maxd


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    jobs = []
    for a in argv:
        if a.endswith(".json"):
            jobs.extend(json.load(open(a)))
        else:
            jobs.append(json.loads(a))
    if not jobs:
        print("usage: bake_actions.py -- '<json job>' ...  or jobs.json")
        return
    for job in jobs:
        bake_action(**job)


if __name__ == "__main__":
    main()
