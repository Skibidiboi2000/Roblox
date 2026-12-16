-- Builds the square stone-tile platform into Workspace.BattleGroundMap.Arena.
-- Idempotent: clears Arena's children and rebuilds. ArenaSpawn is a sibling
-- of Arena under BattleGroundMap and is never touched.
-- Returns the Arena descendant count.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local MapLayout = require(ServerStorage.MapTools.MapLayout)
local ARENA = MapLayout.ARENA

local parts: { BasePart } = {}

local function makePart(name: string, size: Vector3, position: Vector3, color: Color3, castShadow: boolean?): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.Slate
	part.Anchored = true
	if castShadow ~= nil then
		part.CastShadow = castShadow
	end
	table.insert(parts, part)
	return part
end

-- BaseSlab: 200 x 7 x 200, top at y = ARENA.top (7), dark so grout reads dark.
makePart(
	"BaseSlab",
	Vector3.new(ARENA.size, ARENA.top, ARENA.size),
	Vector3.new(ARENA.centerX, ARENA.top / 2, ARENA.centerZ),
	Color3.fromRGB(52, 56, 64)
)

-- Tiles: 0.3 studs thick on top of the slab (top at 7.3), 0.3 grout gaps.
-- Colour interpolates deterministically between two greys by tile index, so
-- variation is a tiny brightness shift only, never a hue change.
local tileLo = { 178, 180, 184 }
local tileHi = { 196, 198, 202 }
local tileY = ARENA.top + 0.15
for index, tile in MapLayout.tiles() do
	local t = ((index * 7) % 5) / 4
	local color = Color3.fromRGB(
		math.floor(tileLo[1] + (tileHi[1] - tileLo[1]) * t + 0.5),
		math.floor(tileLo[2] + (tileHi[2] - tileLo[2]) * t + 0.5),
		math.floor(tileLo[3] + (tileHi[3] - tileLo[3]) * t + 0.5)
	)
	makePart(
		"Tile",
		Vector3.new(ARENA.tileSize - ARENA.grout, 0.3, ARENA.tileSize - ARENA.grout),
		Vector3.new(tile.x, tileY, tile.z),
		color,
		false
	)
end

-- Rim: 3 wide x 0.6 high along the outer edge, sitting on top of the tiles
-- (tile top at 7.3, so rim centre at 7.6), inset 1.5 from the platform edge.
-- N/S rims span the full 200; E/W rims span between them (200 - 2 * 3).
local rimColor = Color3.fromRGB(40, 42, 48)
local rimY = ARENA.top + 0.3 + ARENA.rimHeight / 2
local half = ARENA.size / 2
local rimInset = half - ARENA.rimWidth / 2
local rimInnerSpan = ARENA.size - 2 * ARENA.rimWidth
makePart("RimN", Vector3.new(ARENA.size, ARENA.rimHeight, ARENA.rimWidth), Vector3.new(ARENA.centerX, rimY, ARENA.centerZ - rimInset), rimColor)
makePart("RimS", Vector3.new(ARENA.size, ARENA.rimHeight, ARENA.rimWidth), Vector3.new(ARENA.centerX, rimY, ARENA.centerZ + rimInset), rimColor)
makePart("RimE", Vector3.new(ARENA.rimWidth, ARENA.rimHeight, rimInnerSpan), Vector3.new(ARENA.centerX + rimInset, rimY, ARENA.centerZ), rimColor)
makePart("RimW", Vector3.new(ARENA.rimWidth, ARENA.rimHeight, rimInnerSpan), Vector3.new(ARENA.centerX - rimInset, rimY, ARENA.centerZ), rimColor)

-- Steps: 2 per side outside the platform edge, sitting on y = 0
-- (centre at height / 2), from MapLayout.steps().
local stepColor = Color3.fromRGB(120, 124, 130)
for _, step in MapLayout.steps() do
	makePart(
		step.name,
		Vector3.new(step.sizeX, step.height, step.sizeZ),
		Vector3.new(step.x, step.height / 2, step.z),
		stepColor
	)
end

local map = Workspace:FindFirstChild("BattleGroundMap")
if map == nil then
	error("Workspace.BattleGroundMap does not exist; aborting without changes")
end
local arena = map:FindFirstChild("Arena")
if arena == nil then
	arena = Instance.new("Folder")
	arena.Name = "Arena"
	arena.Parent = map
end

arena:ClearAllChildren()

-- Parent in chunks so Studio does not freeze on 413 parenting writes.
for index, part in parts do
	part.Parent = arena
	if index % 100 == 0 then
		task.wait()
	end
end

return string.format("Arena descendants=%d parts=%d", #arena:GetDescendants(), #parts)
