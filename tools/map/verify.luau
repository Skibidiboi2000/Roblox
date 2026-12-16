-- Studio-side checks for the BattleGround map makeover.
-- Run via execute_luau (Edit DataModel) after prepending e.g.
--   CHECKS = {"backup", "cleared", "spawn"}
-- Returns one "PASS name" / "FAIL name: reason" line per requested check.
-- Errors at the end (with the lines in the message) if any check failed.
-- A missing/not-yet-built thing FAILs cleanly with a reason; checks never crash.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local CHECK_NAMES = {
	"backup",
	"cleared",
	"spawn",
	"arena",
	"spires",
	"noScripts",
	"assets",
	"decor",
	"grounded",
	"clearZone",
	"dirt",
	"bounds",
	"partBudget",
}

local layoutCache: { any }? = nil
local layoutErr: string? = nil
local function getLayout()
	if layoutCache ~= nil then
		return layoutCache
	end
	if layoutErr ~= nil then
		return nil, layoutErr
	end
	local ok, result = pcall(function()
		local tools = ServerStorage:FindFirstChild("MapTools")
		local module = tools and tools:FindFirstChild("MapLayout")
		if module == nil then
			error("MapLayout module not installed (ServerStorage.MapTools.MapLayout missing)")
		end
		return require(module)
	end)
	if ok then
		layoutCache = result
		return result
	end
	layoutErr = tostring(result)
	return nil, layoutErr
end

local function battleGroundMap()
	return Workspace:FindFirstChild("BattleGroundMap")
end

local function childOf(parent: Instance?, name: string): Instance?
	if parent == nil then
		return nil
	end
	return parent:FindFirstChild(name)
end

local function terrainRay(origin: Vector3, direction: Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	return Workspace:Raycast(origin, direction, params)
end

local function isGrey(color: Color3): boolean
	local rgb = { color.R, color.G, color.B }
	local lo = math.min(rgb[1], rgb[2], rgb[3])
	local hi = math.max(rgb[1], rgb[2], rgb[3])
	return hi - lo < 0.06
end

local checks: { [string]: () -> (boolean, string?) } = {}

checks.backup = function()
	local backup = ServerStorage:FindFirstChild("BattleGroundMap_Backup")
	if backup == nil then
		return false, "ServerStorage.BattleGroundMap_Backup does not exist"
	end
	local count = #backup:GetDescendants()
	if count < 900 then
		return false, "backup has only " .. count .. " descendants, expected >= 900"
	end
	return true
end

checks.cleared = function()
	local map = battleGroundMap()
	if map == nil then
		return false, "Workspace.BattleGroundMap does not exist"
	end
	for _, name in { "Arena", "Spires", "Decor" } do
		if map:FindFirstChild(name) == nil then
			return false, "BattleGroundMap." .. name .. " does not exist"
		end
	end
	return true
end

checks.spawn = function()
	local map = battleGroundMap()
	local spawn = childOf(map, "ArenaSpawn")
	if spawn == nil then
		return false, "BattleGroundMap.ArenaSpawn does not exist"
	end
	if not spawn:IsA("SpawnLocation") then
		return false, "ArenaSpawn is a " .. spawn.ClassName .. ", expected SpawnLocation"
	end
	local target = Vector3.new(0, 7.3, -950)
	local distance = (spawn.Position - target).Magnitude
	if distance > 0.5 then
		return false,
			"ArenaSpawn at "
				.. tostring(spawn.Position)
				.. " is "
				.. string.format("%.2f", distance)
				.. " studs from (0, 7.3, -950), expected within 0.5"
	end
	return true
end

checks.arena = function()
	local map = battleGroundMap()
	local arena = childOf(map, "Arena")
	if arena == nil then
		return false, "BattleGroundMap.Arena does not exist"
	end

	local tileCount = 0
	local rimCount = 0
	local stepCount = 0
	local slab: BasePart? = nil
	for _, inst in arena:GetDescendants() do
		if inst:IsA("BasePart") then
			if inst.Name == "Tile" then
				tileCount += 1
				if not isGrey(inst.Color) then
					return false,
						"tile "
							.. inst:GetFullName()
							.. " is pastel (colour "
							.. tostring(inst.Color)
							.. " has a channel spread >= 0.06), expected grey"
				end
			elseif string.sub(inst.Name, 1, 3) == "Rim" then
				rimCount += 1
			elseif string.sub(inst.Name, 1, 4) == "Step" then
				stepCount += 1
			end
			if inst.Name == "BaseSlab" and slab == nil then
				slab = inst
			end
		end
	end

	if tileCount ~= 400 then
		return false, "Arena has " .. tileCount .. " Tile parts, expected 400"
	end
	if slab == nil then
		return false, "Arena.BaseSlab does not exist"
	end
	local topY = slab.Position.Y + slab.Size.Y / 2
	if math.abs(topY - 7) > 0.05 then
		return false, "BaseSlab top is at y = " .. string.format("%.3f", topY) .. ", expected 7 +/- 0.05"
	end
	if math.abs(slab.Size.X - 200) > 0.1 or math.abs(slab.Size.Z - 200) > 0.1 then
		return false,
			"BaseSlab size is "
				.. tostring(slab.Size.X)
				.. " x "
				.. tostring(slab.Size.Z)
				.. ", expected 200 +/- 0.1"
	end
	if rimCount ~= 4 then
		return false, "Arena has " .. rimCount .. " rim parts, expected 4"
	end
	if stepCount ~= 8 then
		return false, "Arena has " .. stepCount .. " step parts, expected 8"
	end
	return true
end

checks.spires = function()
	local layout, layoutErrorMsg = getLayout()
	if layout == nil then
		return false, tostring(layoutErrorMsg)
	end
	local map = battleGroundMap()
	local spiresFolder = childOf(map, "Spires")
	if spiresFolder == nil then
		return false, "BattleGroundMap.Spires does not exist"
	end

	local modelCount = 0
	for _, inst in spiresFolder:GetChildren() do
		if inst:IsA("Model") then
			modelCount += 1
		end
	end
	if modelCount ~= 4 then
		return false, "Spires has " .. modelCount .. " Models, expected 4"
	end

	for _, spec in layout.spires() do
		local model = spiresFolder:FindFirstChild(spec.name)
		if model == nil then
			return false, "Spires." .. spec.name .. " does not exist"
		end
		if not model:IsA("Model") then
			return false, "Spires." .. spec.name .. " is a " .. model.ClassName .. ", expected Model"
		end
		local position = model:GetPivot().Position
		local dx = position.X - spec.x
		local dz = position.Z - spec.z
		if math.sqrt(dx * dx + dz * dz) > 1 then
			return false,
				spec.name
					.. " pivot XZ is ("
					.. string.format("%.2f", position.X)
					.. ", "
					.. string.format("%.2f", position.Z)
					.. "), expected within 1 stud of ("
					.. tostring(spec.x)
					.. ", "
					.. tostring(spec.z)
					.. ")"
		end

		local hasNeedle = false
		for _, inst in model:GetDescendants() do
			if inst:IsA("BasePart") and inst.CanCollide == false then
				local mesh = inst:FindFirstChildOfClass("SpecialMesh")
				if mesh ~= nil and mesh.MeshId == "rbxassetid://1033714" then
					hasNeedle = true
					break
				end
			end
		end
		if not hasNeedle then
			return false,
				spec.name
					.. " has no part with a SpecialMesh MeshId rbxassetid://1033714 and CanCollide == false"
		end

		local _, size = model:GetBoundingBox()
		if size.Y < 80 or size.Y > 90 then
			return false,
				spec.name .. " is " .. string.format("%.2f", size.Y) .. " studs tall, expected 80-90"
		end
	end
	return true
end

checks.noScripts = function()
	local roots: { Instance } = {}
	local mapAssets = ServerStorage:FindFirstChild("MapAssets")
	if mapAssets ~= nil then
		table.insert(roots, mapAssets)
	end
	local decor = childOf(battleGroundMap(), "Decor")
	if decor ~= nil then
		table.insert(roots, decor)
	end
	for _, root in roots do
		for _, inst in root:GetDescendants() do
			if inst:IsA("LuaSourceContainer") then
				return false, "found " .. inst.ClassName .. " at " .. inst:GetFullName()
			end
		end
	end
	return true
end

checks.assets = function()
	local mapAssets = ServerStorage:FindFirstChild("MapAssets")
	if mapAssets == nil then
		return false, "ServerStorage.MapAssets does not exist"
	end
	for _, name in { "Tree_1", "Tree_2", "Tree_3", "Rock_1", "Rock_2", "Rock_3", "Mesa_1" } do
		local template = mapAssets:FindFirstChild(name)
		if template == nil then
			return false, "MapAssets." .. name .. " does not exist"
		end
		if not template:IsA("Model") then
			return false, "MapAssets." .. name .. " is a " .. template.ClassName .. ", expected Model"
		end
	end
	return true
end

checks.decor = function()
	local layout, layoutErrorMsg = getLayout()
	if layout == nil then
		return false, tostring(layoutErrorMsg)
	end
	local decor = childOf(battleGroundMap(), "Decor")
	if decor == nil then
		return false, "BattleGroundMap.Decor does not exist"
	end
	local scattered = layout.scatter(layout.DEFAULT_SEED)
	local expected = { Tree = #scattered.trees, Rock = #scattered.rocks, Mesa = #scattered.mesas }
	local counts = { Tree = 0, Rock = 0, Mesa = 0 }
	for _, inst in decor:GetChildren() do
		if counts[inst.Name] == nil then
			return false, "Decor contains unexpected child " .. inst.Name .. " (" .. inst.ClassName .. ")"
		end
		counts[inst.Name] += 1
		if not inst:IsA("Model") then
			return false, "Decor." .. inst.Name .. " is a " .. inst.ClassName .. ", expected Model"
		end
	end
	for _, name in { "Tree", "Rock", "Mesa" } do
		if counts[name] ~= expected[name] then
			return false,
				"Decor has " .. counts[name] .. " " .. name .. " models, expected " .. expected[name]
		end
	end
	return true
end

checks.grounded = function()
	local decor = childOf(battleGroundMap(), "Decor")
	if decor == nil then
		return false, "BattleGroundMap.Decor does not exist"
	end
	for _, inst in decor:GetChildren() do
		if inst:IsA("Model") then
			local cf, size = inst:GetBoundingBox()
			local bottomCentre = cf * Vector3.new(0, -size.Y / 2, 0)
			-- Sunk models (mesas 15% of height) put the bounding-box bottom below
			-- the terrain surface, so start the ray above it and allow the
			-- intended burial (up to 20% of height) while rejecting floats.
			local startLift = math.max(5, size.Y * 0.2 + 5)
			local hit = terrainRay(bottomCentre + Vector3.new(0, startLift, 0), Vector3.new(0, -100, 0))
			if hit == nil then
				return false, "no terrain hit under Decor model " .. inst.Name .. " at " .. tostring(bottomCentre)
			end
			local float = bottomCentre.Y - hit.Position.Y
			local burial = -float
			local maxBurial = math.max(6, size.Y * 0.2)
			if float > 1 then
				return false,
					"Decor model "
						.. inst.Name
						.. " bottom floats "
						.. string.format("%.2f", float)
						.. " studs above the terrain, expected at most 1"
			end
			if burial > maxBurial then
				return false,
					"Decor model "
						.. inst.Name
						.. " bottom is buried "
						.. string.format("%.2f", burial)
						.. " studs below the terrain, expected at most "
						.. string.format("%.2f", maxBurial)
			end
		end
	end
	return true
end

checks.clearZone = function()
	local layout, layoutErrorMsg = getLayout()
	if layout == nil then
		return false, tostring(layoutErrorMsg)
	end
	local decor = childOf(battleGroundMap(), "Decor")
	if decor == nil then
		return false, "BattleGroundMap.Decor does not exist"
	end
	for _, inst in decor:GetChildren() do
		if inst:IsA("Model") then
			local cf, size = inst:GetBoundingBox()
			local points = {
				Vector3.new(0, -size.Y / 2, 0),
				Vector3.new(-size.X / 2, -size.Y / 2, -size.Z / 2),
				Vector3.new(size.X / 2, -size.Y / 2, -size.Z / 2),
				Vector3.new(-size.X / 2, -size.Y / 2, size.Z / 2),
				Vector3.new(size.X / 2, -size.Y / 2, size.Z / 2),
			}
			for _, localPoint in points do
				local world = cf * localPoint
				local distance = layout.distanceToArena(world.X, world.Z)
				if distance < 60 then
					return false,
						"Decor model "
							.. inst.Name
							.. " comes within "
							.. string.format("%.2f", distance)
							.. " studs of the platform edge, expected >= 60"
				end
			end
		end
	end
	return true
end

checks.dirt = function()
	local layout, layoutErrorMsg = getLayout()
	if layout == nil then
		return false, tostring(layoutErrorMsg)
	end
	local scattered = layout.scatter(layout.DEFAULT_SEED)
	for i, patch in scattered.dirt do
		local hit = terrainRay(Vector3.new(patch.x, 600, patch.z), Vector3.new(0, -1000, 0))
		if hit == nil then
			return false, "no terrain hit at dirt patch " .. i .. " centre (" .. tostring(patch.x) .. ", " .. tostring(patch.z) .. ")"
		end
		if hit.Material ~= Enum.Material.Ground then
			return false,
				"dirt patch " .. i .. " centre hits " .. tostring(hit.Material) .. ", expected Ground"
		end
	end
	return true
end

checks.bounds = function()
	local bounds = childOf(battleGroundMap(), "Bounds")
	if bounds == nil then
		return false, "BattleGroundMap.Bounds does not exist"
	end
	local parts: { BasePart } = {}
	for _, inst in bounds:GetDescendants() do
		if inst:IsA("BasePart") then
			table.insert(parts, inst)
		end
	end
	if #parts ~= 4 then
		return false, "Bounds has " .. #parts .. " parts, expected 4"
	end
	for _, part in parts do
		if part.Transparency ~= 1 then
			return false, "Bounds part " .. part.Name .. " Transparency is " .. tostring(part.Transparency) .. ", expected 1"
		end
		if part.CanCollide ~= true then
			return false, "Bounds part " .. part.Name .. " CanCollide is false, expected true"
		end
		if not part.Anchored then
			return false, "Bounds part " .. part.Name .. " is not Anchored"
		end
		local topY = part.Position.Y + part.Size.Y / 2
		if topY < 400 then
			return false, "Bounds part " .. part.Name .. " top is at y = " .. string.format("%.2f", topY) .. ", expected >= 400"
		end
	end
	return true
end

checks.partBudget = function()
	local count = 0
	for _, inst in Workspace:GetDescendants() do
		if inst:IsA("BasePart") then
			count += 1
		end
	end
	if count > 1000 then
		return false, "Workspace has " .. count .. " BaseParts, expected <= 1000"
	end
	return true
end

local requested: { string } = CHECKS or CHECK_NAMES
local lines: { string } = {}
local anyFailed = false

for _, name in requested do
	local fn = checks[name]
	local line: string
	if fn == nil then
		line = "FAIL " .. name .. ": unknown check"
		anyFailed = true
	else
		local ok, passed, reason = pcall(fn)
		if not ok then
			line = "FAIL " .. name .. ": " .. tostring(passed)
			anyFailed = true
		elseif passed then
			line = "PASS " .. name
		else
			line = "FAIL " .. name .. ": " .. tostring(reason or "check failed")
			anyFailed = true
		end
	end
	table.insert(lines, line)
end

local result = table.concat(lines, "\n")
if anyFailed then
	error(result, 0)
end
return result
