-- Places the scattered trees, rocks and mesas into Workspace.BattleGroundMap.Decor.
--
-- Run in Studio (Edit DataModel) by passing this file's text to execute_luau.
-- Idempotent: the whole Decor folder is emptied and rebuilt from the script-free
-- templates in ServerStorage.MapAssets (Tree_1..3, Rock_1..3, Mesa_1), using the
-- deterministic positions from ServerStorage.MapTools.MapLayout.scatter().
--
-- Each clone is scaled, dropped onto the terrain (raycast down from y = 600
-- against Terrain only), sunk slightly so nothing hovers on slopes (trees 1
-- stud, rocks 18% of height, mesas 18% of height) and rotated by item.yaw about
-- the vertical axis through its bottom centre. Canopy parts do not collide;
-- trunks, rocks and mesas keep collision. The invisible "Root" anchor is never
-- collidable, queryable or touchable.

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
local decor = map:FindFirstChild("Decor")
if decor == nil then
	decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map
end
for _, child in decor:GetChildren() do
	child:Destroy()
end

local mapAssets = ServerStorage:FindFirstChild("MapAssets")
if mapAssets == nil then
	error("ServerStorage.MapAssets does not exist; run prepare_assets first")
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Workspace.Terrain }

local scattered = layout.scatter(layout.DEFAULT_SEED)

local function isLeaf(part: BasePart): boolean
	return string.find(part.Name, "Canopy", 1, true) ~= nil or string.find(part.Name, "Leaves", 1, true) ~= nil
end

local function sinkFor(kind: string, height: number): number
	if kind == "Tree" then
		return 1
	elseif kind == "Rock" then
		return 0.18 * height
	else
		return 0.18 * height
	end
end

local function place(list: { any }, kind: string, templatePrefix: string)
	for index, item in list do
		local templateName = templatePrefix .. tostring(item.variant or 1)
		local template = mapAssets:FindFirstChild(templateName)
		if template == nil or not template:IsA("Model") then
			error("scatter: missing template MapAssets." .. templateName .. " for " .. kind .. " #" .. index)
		end

		local model = template:Clone()
		model.Name = kind
		-- Model:ScaleTo is absolute against the asset's native scale, and the
		-- templates are already scaled (e.g. Tree_1 GetScale() == 0.4674), so
		-- multiply the template's scale to get item.scale times the template.
		model:ScaleTo(template:GetScale() * item.scale)

		local root = model:FindFirstChild("Root")
		if root == nil or not root:IsA("BasePart") then
			model:Destroy()
			error("scatter: template " .. templateName .. " has no BasePart Root for " .. kind .. " #" .. index)
		end
		model.PrimaryPart = root

		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if kind == "Tree" and isLeaf(d) then
					d.CanCollide = false
				end
			end
		end
		root.Transparency = 1
		root.CanCollide = false
		root.CanQuery = false
		root.CanTouch = false
		root.CastShadow = false
		root.Anchored = true

		model.Parent = decor

		local hit = Workspace:Raycast(Vector3.new(item.x, 600, item.z), Vector3.new(0, -1000, 0), rayParams)
		if hit == nil then
			error(
				"scatter: raycast missed Terrain for "
					.. kind
					.. " #"
					.. index
					.. " at ("
					.. string.format("%.2f", item.x)
					.. ", "
					.. string.format("%.2f", item.z)
					.. ")"
			)
		end

		local bbCf, bbSize = model:GetBoundingBox()
		local bottomY = bbCf.Position.Y - bbSize.Y / 2
		local pivotY = model:GetPivot().Position.Y
		local sink = sinkFor(kind, bbSize.Y)
		local targetBottom = hit.Position.Y - sink
		local newPivotY = targetBottom + (pivotY - bottomY)
		model:PivotTo(
			CFrame.new(item.x, newPivotY, item.z) * CFrame.Angles(0, math.rad(item.yaw), 0)
		)
	end
end

place(scattered.trees, "Tree", "Tree_")
place(scattered.rocks, "Rock", "Rock_")
place(scattered.mesas, "Mesa", "Mesa_")

local counts: { [string]: number } = { Tree = 0, Rock = 0, Mesa = 0 }
local total = 0
for _, child in decor:GetChildren() do
	total += 1
	counts[child.Name] = (counts[child.Name] or 0) + 1
end
return string.format(
	"Scatter complete: Decor has %d children: Tree=%d Rock=%d Mesa=%d (expected Tree=%d Rock=%d Mesa=%d)",
	total,
	counts.Tree,
	counts.Rock,
	counts.Mesa,
	#scattered.trees,
	#scattered.rocks,
	#scattered.mesas
)
