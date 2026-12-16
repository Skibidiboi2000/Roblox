-- Builds the four smooth indigo needle spires into Workspace.BattleGroundMap.Spires.
-- Idempotent: clears Spires' children and rebuilds. ArenaSpawn and the Arena
-- folder are siblings of Spires under BattleGroundMap and are never touched.
-- Returns the Spires descendant count.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local MapLayout = require(ServerStorage.MapTools.MapLayout)
local ARENA = MapLayout.ARENA

-- FileMesh cone (roblox classic cone 1033714): measured rendering in Studio on
-- 2026-12-16, at Scale (1, 1, 1) it is 2 x 0.75 x 2 studs (a flat, wide cone),
-- centred on the part. Scaling it anisotropically to the part's 80-stud height
-- gives Scale (2.4, 106.666..., 2.4): a 4.8-stud base, 80 studs tall, centred
-- on the 6 x 80 x 6 part, so the cone bottom sits on the base top (y = 11) and
-- the tip reaches y = 91. (Scale (2.4, 40, 2.4) only renders 30 studs tall and
-- floats from y = 36 to y = 66, detached from the base.)
local NEEDLE_MESH_ID = "rbxassetid://1033714"
local NEEDLE_HEIGHT = 80
local NEEDLE_NATIVE_DIAMETER = 2
local NEEDLE_NATIVE_HEIGHT = 0.75
local NEEDLE_BASE_DIAMETER = 4.8
local NEEDLE_SCALE = Vector3.new(
	NEEDLE_BASE_DIAMETER / NEEDLE_NATIVE_DIAMETER,
	NEEDLE_HEIGHT / NEEDLE_NATIVE_HEIGHT,
	NEEDLE_BASE_DIAMETER / NEEDLE_NATIVE_DIAMETER
)

-- Photo-tested 2026-12-16 under the sunny lighting (Brightness 2.3, Saturation
-- 0.18, Bloom 0.15): the FileMesh cone renders its lower ~30% noticeably
-- brighter than the top and ignores Material and SpecialMesh.VertexColor, so
-- only Part.Color / Reflectance control the look. These deep-indigo values read
-- dark navy top-to-bottom with a subtle pale-sheen lower third, not flat black.
local baseColor = Color3.fromRGB(13, 14, 42)
local ringColor = Color3.fromRGB(10, 11, 34)
local needleColor = Color3.fromRGB(12, 13, 38)

local models: { Model } = {}

local function makePart(
	model: Model,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material
): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.Parent = model
	return part
end

local function makeCylinder(
	model: Model,
	name: string,
	height: number,
	diameter: number,
	position: Vector3,
	color: Color3,
	material: Enum.Material
): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	-- Cylinder axis runs along local X; rotate 90 degrees about Z so it stands on Y.
	part.Size = Vector3.new(height, diameter, diameter)
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.Parent = model
	return part
end

for _, spec in MapLayout.spires() do
	local model = Instance.new("Model")
	model.Name = spec.name

	-- Parts are placed directly in world space standing on y = ARENA.top.
	-- (Building at a local origin then PivotTo-ing would shift every part by
	-- the PrimaryPart's local offset, sinking the base 1 stud into the slab.)
	local function at(dy: number): Vector3
		return Vector3.new(spec.x, ARENA.top + dy, spec.z)
	end

	-- Base: two stepped square blocks, spanning y 0-2 then y 2-4 (top at y = 4).
	local base = makePart(model, "Base", Vector3.new(9, 2, 9), at(1), baseColor, Enum.Material.Slate)
	makePart(model, "BaseTop", Vector3.new(7, 2, 7), at(3), baseColor, Enum.Material.Slate)

	-- Ring: 6 studs across, 1.2 high, bottom 3 studs above the top of the base.
	makeCylinder(model, "Ring", 1.2, 6, at(4 + 3 + 0.6), ringColor, Enum.Material.Metal)

	-- Needle: one smooth cone, bottom sitting on top of the base.
	local needle = makePart(
		model,
		"Needle",
		Vector3.new(6, NEEDLE_HEIGHT, 6),
		at(4 + NEEDLE_HEIGHT / 2),
		needleColor,
		Enum.Material.SmoothPlastic
	)
	needle.CanCollide = false
	needle.CanQuery = false
	needle.Reflectance = 0
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = NEEDLE_MESH_ID
	mesh.Scale = NEEDLE_SCALE
	mesh.Parent = needle

	-- Collider: invisible cylinder from the top of the base up 40 studs.
	local collider = makeCylinder(model, "Collider", 40, 3, at(4 + 20), needleColor, Enum.Material.SmoothPlastic)
	collider.Transparency = 1
	collider.CanCollide = true
	collider.CastShadow = false

	model.PrimaryPart = base

	table.insert(models, model)
end

local map = Workspace:FindFirstChild("BattleGroundMap")
if map == nil then
	error("Workspace.BattleGroundMap does not exist; aborting without changes")
end
local spires = map:FindFirstChild("Spires")
if spires == nil then
	spires = Instance.new("Folder")
	spires.Name = "Spires"
	spires.Parent = map
end

spires:ClearAllChildren()

for _, model in models do
	model.Parent = spires
end

return string.format("Spires descendants=%d models=%d", #spires:GetDescendants(), #models)
