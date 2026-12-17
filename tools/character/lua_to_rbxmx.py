"""Convert a baked animation Lua module (src/shared/animations/*.lua) to a
Roblox .rbxmx KeyframeSequence file for Open Cloud `POST /assets/v1/assets`
with assetType="Animation".

Open Cloud accepts only .rbxm/.rbxmx (content type model/x-rbxm) for Animation
assets -- FBX is Model-only -- so the upload route is a saved KeyframeSequence.
The Pose hierarchy mirrors HomeAnimation.buildSequence exactly: a
HumanoidRootPart pose (Weight 0) with each joint's Pose nested under its
parent's Pose, CFrame = the baked Motor6D.Transform values.

Usage (system python3, no Blender needed):
  python3 tools/character/lua_to_rbxmx.py <in.lua> <out.rbxmx> [...]
"""

import re
import sys
import xml.etree.ElementTree as ET

# Enum.AnimationPriority values (read from Studio: Idle=0 Movement=1 Action=2 Core=1000)
PRIORITY_TOKEN = {"Idle": 0, "Movement": 1, "Action": 2, "Core": 1000}
PARTS = ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
         "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg",
         "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
JOINTS = [
    ("LowerTorso", "HumanoidRootPart"), ("UpperTorso", "LowerTorso"), ("Head", "UpperTorso"),
    ("LeftUpperArm", "UpperTorso"), ("LeftLowerArm", "LeftUpperArm"), ("LeftHand", "LeftLowerArm"),
    ("RightUpperArm", "UpperTorso"), ("RightLowerArm", "RightUpperArm"), ("RightHand", "RightLowerArm"),
    ("LeftUpperLeg", "LowerTorso"), ("LeftLowerLeg", "LeftUpperLeg"), ("LeftFoot", "LeftLowerLeg"),
    ("RightUpperLeg", "LowerTorso"), ("RightLowerLeg", "RightUpperLeg"), ("RightFoot", "RightLowerLeg"),
]


def parse_lua(path):
    text = open(path).read()

    def field(name):
        m = re.search(rf"\b{name}\s*=\s*([^\s,]+)", text)
        return m.group(1) if m else None

    name = field("name").strip('"')
    fps = float(field("fps"))
    frame_count = int(field("frameCount"))
    loop = (field("loop") or "").strip() == "true"
    priority = (field("priority") or '"Action"').strip('"')
    tracks, cur = {}, None
    for line in text.splitlines():
        m = re.match(r"\s*(\w+) = \{", line)
        if m and m.group(1) in PARTS:
            cur = m.group(1)
            tracks[cur] = []
        if cur and "--" in line and "," in line.split("--")[0]:
            vals = [float(x) for x in line.split("--")[0].replace(",", " ").split()]
            if vals:
                tracks[cur].extend(vals)
    for p in PARTS:
        assert len(tracks[p]) == frame_count * 7, (p, len(tracks[p]))
    return name, fps, frame_count, loop, priority, tracks


def quat_to_rows(x, y, z, w):
    return (
        (1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)),
        (2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)),
        (2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)),
    )


def fnum(v):
    r = round(float(v), 6)
    if r == 0:
        r = 0.0
    return repr(r)


def build_xml(name, fps, frame_count, loop, priority, tracks):
    ref = [0]

    def item(cls):
        el = ET.Element("Item", {"class": cls, "referent": f"RBX{ref[0]}"})
        ref[0] += 1
        return el

    def props(el):
        p = ET.SubElement(el, "Properties")
        return p

    def sub(parent, tag, text, **attrs):
        e = ET.SubElement(parent, tag, attrs)
        e.text = str(text)
        return e

    def pose_element(part, frame_idx, weight=None):
        el = item("Pose")
        p = props(el)
        if part == "HumanoidRootPart":
            cf = ET.SubElement(p, "CoordinateFrame", {"name": "CFrame"})
            for tag, val in (("X", 0), ("Y", 0), ("Z", 0)):
                sub(cf, tag, val)
            rows = ((1, 0, 0), (0, 1, 0), (0, 0, 1))
        else:
            v = tracks[part][frame_idx * 7: frame_idx * 7 + 7]
            cf = ET.SubElement(p, "CoordinateFrame", {"name": "CFrame"})
            for tag, val in zip(("X", "Y", "Z"), v[:3]):
                sub(cf, tag, fnum(val))
            rows = quat_to_rows(*v[3:])
        for i, row in enumerate(rows):
            for j, val in enumerate(row):
                sub(cf, f"R{i}{j}", fnum(val))
        sub(p, "string", part, name="Name")
        sub(p, "float", weight if weight is not None else 1, name="Weight")
        sub(p, "float", 0, name="MaskWeight")
        return el

    root = ET.Element("roblox", {
        "xmlns:xmime": "http://www.w3.org/2005/05/xmlmime",
        "xmlns:xsi": "http://www.w3.org/2001/XMLSchema-instance",
        "xsi:noNamespaceSchemaLocation": "http://www.roblox.com/roblox.xsd",
        "version": "4",
    })
    seq = item("KeyframeSequence")
    p = props(seq)
    sub(p, "bool", "false", name="AuthoredHipHeight")
    sub(p, "bool", "true" if loop else "false", name="Loop")
    sub(p, "string", name, name="Name")
    sub(p, "token", PRIORITY_TOKEN.get(priority, PRIORITY_TOKEN["Action"]), name="Priority")
    root.append(seq)

    for f in range(frame_count):
        kf = item("Keyframe")
        kp = props(kf)
        sub(kp, "float", fnum(f / fps), name="Time")
        poses = {"HumanoidRootPart": pose_element("HumanoidRootPart", f, weight=0)}
        kf.append(poses["HumanoidRootPart"])
        for part, parent in JOINTS:
            poses[part] = pose_element(part, f)
            poses[parent].append(poses[part])
        seq.append(kf)

    ET.indent(root, "\t")
    body = ET.tostring(root, encoding="unicode")
    return '<?xml version="1.0" encoding="utf-8"?>\n' + body + "\n"


def convert(in_path, out_path):
    data = parse_lua(in_path)
    xml = build_xml(*data)
    with open(out_path, "w") as fh:
        fh.write(xml)
    ET.parse(out_path)  # well-formedness check
    print(f"{out_path}: action={data[0]} keyframes={data[2]} loop={data[3]} priority={data[4]}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if len(args) % 2:
        print(__doc__)
        sys.exit(1)
    for i in range(0, len(args), 2):
        convert(args[i], args[i + 1])
