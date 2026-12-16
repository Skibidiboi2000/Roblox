-- Task 7: paints dirt patches into the terrain and builds the invisible valley
-- boundary.
--
-- Run in Studio (Edit DataModel) by passing this file's text to execute_luau.
-- Idempotent: dirt already Ground is left alone (the second run changes 0
-- voxels), and Bounds is cleared and rebuilt from MapLayout.walls() every run.
--
-- Dirt: for each ellipse from MapLayout.scatter(DEFAULT_SEED).dirt, and for the
-- 0-16 stud band outside the platform edge (which replaces the old sand strip),
-- the grid-aligned box is read at voxel resolution 4 from y = -20 to 160. In
-- every column whose centre falls inside the mask, the top 2 solid voxels are
-- converted to Enum.Material.Ground. Only the material array changes; the
-- occupancy array is written back untouched, so terrain height does not move.
-- The terrain surface here is Grass, LeafyGrass, Sand and Rock (hill tops), so
-- all four convert to Ground inside the mask. One patch is read and written per
-- chunk, with task.wait() between chunks so Studio stays responsive.
--
-- Bounds: clears BattleGroundMap.Bounds, then creates the 4 invisible anchored
-- collidable walls from MapLayout.walls(), from y = -50 to y = 400.
--
-- Returns a summary string with the changed voxel count per patch and the wall
-- count.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local tools = ServerStorage:FindFirstChild("MapTools")
local layoutModule = tools and tools:FindFirstChild("MapLayout")
if layoutModule == nil then
	error("ServerStorage.MapTools.MapLayout is missing; run install_layout first")
end
local layout = require(layoutModule)

local map = Workspace:FindFirstChild("BattleGroundMap")
if map == nil then
	error("Workspace.BattleGroundMap does not exist")
end
local terrain = Workspace.Terrain

local RESOLUTION = 4
local MIN_Y = -20
local MAX_Y = 160
local BAND = 16
local GROUND = Enum.Material.Ground
local CONVERTIBLE = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Sand] = true,
	[Enum.Material.Rock] = true,
}

local function alignDown(v: number): number
	return math.floor(v / RESOLUTION) * RESOLUTION
end

local function alignUp(v: number): number
	return math.ceil(v / RESOLUTION) * RESOLUTION
end

-- Reads the grid-aligned box, converts the top 2 solid voxels of every column
-- whose centre satisfies inside(x, z), and writes the box back only if
-- something changed. Occupancy is never modified.
local function paintBox(
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	inside: (number, number) -> boolean
): (number, number)
	local region = Region3.new(Vector3.new(minX, MIN_Y, minZ), Vector3.new(maxX, MAX_Y, maxZ))
	local mats, occ = terrain:ReadVoxels(region, RESOLUTION)
	local nx, ny, nz = #mats, #mats[1], #mats[1][1]
	local changed = 0
	local columns = 0
	for ix = 1, nx do
		local cx = minX + (ix - 0.5) * RESOLUTION
		for iz = 1, nz do
			local cz = minZ + (iz - 0.5) * RESOLUTION
			if inside(cx, cz) then
				columns += 1
				local remaining = 2
				for iy = ny, 1, -1 do
					if occ[ix][iy][iz] > 0 and mats[ix][iy][iz] ~= Enum.Material.Water then
						local material = mats[ix][iy][iz]
						if CONVERTIBLE[material] then
							mats[ix][iy][iz] = GROUND
							changed += 1
						end
						remaining -= 1
						if remaining == 0 then
							break
						end
					end
				end
			end
		end
	end
	if changed > 0 then
		terrain:WriteVoxels(region, RESOLUTION, mats, occ)
	end
	return changed, columns
end

local scattered = layout.scatter(layout.DEFAULT_SEED)
local totalChanged = 0
local report: { string } = {}

-- Dirt ellipses, one patch per read/write.
for index, patch in scattered.dirt do
	local minX = alignDown(patch.x - patch.rx)
	local maxX = alignUp(patch.x + patch.rx)
	local minZ = alignDown(patch.z - patch.rz)
	local maxZ = alignUp(patch.z + patch.rz)
	local changed, columns = paintBox(minX, maxX, minZ, maxZ, function(x: number, z: number): boolean
		local dx = (x - patch.x) / patch.rx
		local dz = (z - patch.z) / patch.rz
		return dx * dx + dz * dz <= 1
	end)
	totalChanged += changed
	table.insert(report, string.format("patch%d=%d(%d cols)", index, changed, columns))
	task.wait()
end

-- Dirt ring 0-16 studs outside the platform edge, in four quadrant boxes so no
-- single region grows past a patch-sized read.
local ARENA = layout.ARENA
local HALF = ARENA.size / 2
local function inBand(x: number, z: number): boolean
	local dx = math.max(math.abs(x - ARENA.centerX) - HALF, 0)
	local dz = math.max(math.abs(z - ARENA.centerZ) - HALF, 0)
	local d2 = dx * dx + dz * dz
	return d2 > 0 and d2 <= BAND * BAND
end

local bandMinX = alignDown(ARENA.centerX - HALF - BAND)
local bandMaxX = alignUp(ARENA.centerX + HALF + BAND)
local bandMinZ = alignDown(ARENA.centerZ - HALF - BAND)
local bandMaxZ = alignUp(ARENA.centerZ + HALF + BAND)
local splitX = alignDown(ARENA.centerX)
local splitZ = alignDown(ARENA.centerZ)
local bandChanged = 0
for _, quadrant in {
	{ bandMinX, splitX, bandMinZ, splitZ },
	{ splitX, bandMaxX, bandMinZ, splitZ },
	{ bandMinX, splitX, splitZ, bandMaxZ },
	{ splitX, bandMaxX, splitZ, bandMaxZ },
} do
	local changed, columns = paintBox(quadrant[1], quadrant[2], quadrant[3], quadrant[4], inBand)
	bandChanged += changed
	totalChanged += changed
	table.insert(report, string.format("band=%d(%d cols)", changed, columns))
	task.wait()
end

-- Invisible boundary walls: clear Bounds and rebuild from layout.walls().
local existing = map:FindFirstChild("Bounds")
if existing ~= nil then
	existing:Destroy()
end
local bounds = Instance.new("Folder")
bounds.Name = "Bounds"

local WALL_BOTTOM = -50
local WALL_TOP = 400
local wallHeight = WALL_TOP - WALL_BOTTOM
local wallY = (WALL_BOTTOM + WALL_TOP) / 2

local walls = layout.walls()
for _, wall in walls do
	local part = Instance.new("Part")
	part.Name = wall.name
	part.Size = Vector3.new(wall.sizeX, wallHeight, wall.sizeZ)
	part.Position = Vector3.new(wall.x, wallY, wall.z)
	part.Anchored = true
	part.CanCollide = true
	part.CanTouch = false
	part.Transparency = 1
	part.CastShadow = false
	part.Parent = bounds
end
bounds.Parent = map

return string.format(
	"Dirt complete: changed %d voxels (%s; band=%d). Bounds rebuilt with %d walls.",
	totalChanged,
	table.concat(report, " "),
	bandChanged,
	#walls
)
