-- Cleans up the Creator Store assets inserted into ServerStorage.MapAssets and
-- builds the script-free decor templates Tree_1..3, Rock_1..3 and Mesa_1.
--
-- Run in Studio (Edit DataModel) by passing this file's text to execute_luau.
-- Idempotent: a second run finds the seven templates already built, re-checks
-- them (anchored, no scripts, PrimaryPart set) and does not duplicate anything.
--
-- Sources expected under ServerStorage.MapAssets (inserted via insert_asset):
--   YasuTreePack                 asset 79689531752352 by mvyasu (tree pack)
--   RockCand_137785681402744     rock asset 137785681402744
--   RockCand_99927857165452      rock asset 99927857165452
--   RockCand_93239532450140      rock asset 93239532450140
--   MesaCandidate_96437269007056 mesa asset 96437269007056
-- Several of those assets ship a hidden "Runtime" Script (+ a LocalScript
-- "ScreenBuilder" under it, a dialog GUI, a Sound and a ThumbnailCamera).
-- The script destroys every LuaSourceContainer before anything else and never
-- runs or requires any inserted script.
--
-- Each template gets an invisible, upright, non-colliding Part named "Root" as
-- its PrimaryPart, sitting at the bottom centre of the model's bounding box and
-- placed at the model's origin. That keeps GetBoundingBox axis-aligned (so
-- verify's grounding and clear-zone maths see the real footprint) and lets
-- PivotTo(CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)) stand the model on
-- the terrain and spin it about the vertical axis without changing its pose.

local ServerStorage = game:GetService("ServerStorage")

local MapAssets = ServerStorage:FindFirstChild("MapAssets")
if MapAssets == nil then
	error("ServerStorage.MapAssets does not exist; insert the source assets first")
end

local TEMPLATE_NAMES = { "Tree_1", "Tree_2", "Tree_3", "Rock_1", "Rock_2", "Rock_3", "Mesa_1" }
local TEMPLATE_SET = {}
for _, name in TEMPLATE_NAMES do
	TEMPLATE_SET[name] = true
end

local TREE_PACK_NAME = "YasuTreePack"
local TREE_PACK_MODELS = { "Models_Trees", "Models" }
-- Tree_01, Tree_04 and Tree_13 were picked from the pack: full, round broadleaf
-- canopies (the pack also has columnar, sparse and flat-topped trees). They are
-- also unrotated in the pack, so each stays within the layout's 8 * scale
-- footprint radius once scaled to TREE_HEIGHT.
local TREE_PICKS = { "Tree_01", "Tree_04", "Tree_13" }
local TREE_HEIGHT = 22
local LEAF_TINT = Color3.fromRGB(46, 92, 40)

local ROCK_SOURCES = {
	{ name = "Rock_1", source = "RockCand_137785681402744" }, -- large grey rounded boulder
	{ name = "Rock_2", source = "RockCand_99927857165452" }, -- rounded earthy brown boulder
	{ name = "Rock_3", source = "RockCand_93239532450140" }, -- grey crag boulder
}
local ROCK_WIDTH = 8 -- studs across at scale 1

local MESA_SOURCE = "MesaCandidate_96437269007056" -- tan/brown rock formation, flat-ish top
local MESA_WIDTH = 90 -- studs across at scale 1

local ANCHOR_NAME = "Root"
local ANCHOR_SIZE = 0.2

-- Visual classes kept inside a template. Anything else (Camera, Sound, GUI,
-- lights, emitters, ...) is removed.
local KEEP_CLASSES = {
	Model = true,
	Folder = true,
	WorldModel = true,
	MeshPart = true,
	Part = true,
	UnionOperation = true,
	WedgePart = true,
	CornerWedgePart = true,
	SurfaceAppearance = true,
	Texture = true,
	Decal = true,
	Attachment = true,
	WeldConstraint = true,
	Motor6D = true,
	SpecialMesh = true,
	Mesh = true,
}

local report: { string } = {}
local function line(text: string)
	table.insert(report, text)
end

local function countParts(inst: Instance): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function sizeString(size: Vector3): string
	return string.format("%.1f x %.1f x %.1f", size.X, size.Y, size.Z)
end

-- World-axis-aligned bounds of every BasePart in the model, computed from each
-- part's rotated extents (independent of PrimaryPart).
local function worldBounds(model: Model): (Vector3, Vector3)
	local minP = Vector3.new(math.huge, math.huge, math.huge)
	local maxP = Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local cf = d.CFrame
			local r = cf - cf.Position
			local sz = d.Size
			local ex = math.abs(r.XVector.X) * sz.X + math.abs(r.YVector.X) * sz.Y + math.abs(r.ZVector.X) * sz.Z
			local ey = math.abs(r.XVector.Y) * sz.X + math.abs(r.YVector.Y) * sz.Y + math.abs(r.ZVector.Y) * sz.Z
			local ez = math.abs(r.XVector.Z) * sz.X + math.abs(r.YVector.Z) * sz.Y + math.abs(r.ZVector.Z) * sz.Z
			local p = cf.Position
			minP = Vector3.new(math.min(minP.X, p.X - ex / 2), math.min(minP.Y, p.Y - ey / 2), math.min(minP.Z, p.Z - ez / 2))
			maxP = Vector3.new(math.max(maxP.X, p.X + ex / 2), math.max(maxP.Y, p.Y + ey / 2), math.max(maxP.Z, p.Z + ez / 2))
		end
	end
	if minP.X == math.huge then
		error("model " .. model.Name .. " has no BasePart")
	end
	return minP, maxP
end

local function worldSize(model: Model): Vector3
	local minP, maxP = worldBounds(model)
	return maxP - minP
end

local function worldBottomCentre(model: Model): Vector3
	local minP, maxP = worldBounds(model)
	return Vector3.new((minP.X + maxP.X) / 2, minP.Y, (minP.Z + maxP.Z) / 2)
end

-- Add (or refresh) the upright "Root" anchor Part, make it the PrimaryPart and
-- move the whole template so that anchor sits at the origin.
local function installRoot(template: Model)
	local root = template:FindFirstChild(ANCHOR_NAME)
	if root ~= nil and not root:IsA("BasePart") then
		root:Destroy()
		root = nil
	end
	local bottom = worldBottomCentre(template)
	if root == nil then
		root = Instance.new("Part")
		root.Name = ANCHOR_NAME
		root.Anchored = true
		root.CanCollide = false
		root.CanTouch = false
		root.CastShadow = false
		root.Transparency = 1
		root.Massless = true
		root.Material = Enum.Material.SmoothPlastic
		root.Size = Vector3.new(ANCHOR_SIZE, ANCHOR_SIZE, ANCHOR_SIZE)
		root.TopSurface = Enum.SurfaceType.Smooth
		root.BottomSurface = Enum.SurfaceType.Smooth
		root.Parent = template
	end
	-- Drop the anchor at the model's bottom centre, take it as the pivot, then
	-- translate everything so the anchor (bottom centre) lands on the origin.
	root.CFrame = CFrame.new(bottom)
	template.PrimaryPart = root
	template:PivotTo(CFrame.new(0, 0, 0))
end

-- Every LuaSourceContainer under MapAssets, with names captured before anything
-- is destroyed so the report carries the original full names.
local scriptEntries: { { inst: Instance, label: string } } = {}
for _, d in MapAssets:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		table.insert(scriptEntries, { inst = d, label = d.ClassName .. " | " .. d:GetFullName() })
	end
end
for _, entry in scriptEntries do
	if entry.inst.Parent ~= nil then
		entry.inst:Destroy()
	end
end
line(string.format("Removed %d LuaSourceContainer(s):", #scriptEntries))
for _, entry in scriptEntries do
	line("  " .. entry.label)
end

-- Anchor every BasePart that is still under MapAssets.
local anchoredCount = 0
for _, d in MapAssets:GetDescendants() do
	if d:IsA("BasePart") then
		d.Anchored = true
		anchoredCount += 1
	end
end
line(string.format("Anchored %d BasePart(s) under MapAssets", anchoredCount))

-- Remove anything that is not visual (Cameras, Sounds, GUIs, lights, ...).
local function sanitizeTemplate(template: Instance): { string }
	local removed: { string } = {}
	local pending: { Instance } = {}
	for _, d in template:GetDescendants() do
		if not KEEP_CLASSES[d.ClassName] then
			table.insert(pending, d)
		end
	end
	for _, d in pending do
		if d.Parent ~= nil then
			table.insert(removed, d.ClassName .. " '" .. d.Name .. "'")
			d:Destroy()
		end
	end
	for _, d in template:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return removed
end

-- Tint leaf parts dark green: the Part.Color for any plain leaf part and the
-- SurfaceAppearance.Color (which is what tints the leaf ColorMap on a MeshPart).
local function tintLeaves(template: Instance): { string }
	local tinted: { string } = {}
	for _, d in template:GetDescendants() do
		if d:IsA("BasePart") and (string.find(d.Name, "Canopy", 1, true) or string.find(d.Name, "Leaves", 1, true)) then
			d.Color = LEAF_TINT
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			if sa ~= nil then
				sa.Color = LEAF_TINT
			end
			table.insert(tinted, d.Name)
		end
	end
	return tinted
end

local function findPackModelsFolder(): Instance?
	local pack = MapAssets:FindFirstChild(TREE_PACK_NAME)
	if pack == nil then
		return nil
	end
	local node: Instance? = pack
	for _, name in TREE_PACK_MODELS do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local function templatesAllPresent(): boolean
	for _, name in TEMPLATE_NAMES do
		local t = MapAssets:FindFirstChild(name)
		if t == nil or not t:IsA("Model") then
			return false
		end
	end
	return true
end

local function verifyTemplate(name: string): string
	local template = MapAssets:FindFirstChild(name) :: Model
	local removed = sanitizeTemplate(template)
	local root = template:FindFirstChild(ANCHOR_NAME)
	if root == nil or not root:IsA("BasePart") then
		installRoot(template)
		root = template.PrimaryPart
	else
		template.PrimaryPart = root
	end
	for _, d in template:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local tinted = tintLeaves(template)
	local _, size = template:GetBoundingBox()
	local extra = ""
	if #removed > 0 then
		extra = "; removed non-visual " .. table.concat(removed, ", ")
	end
	if #tinted > 0 then
		extra ..= "; leaf parts at RGB(46,92,40): " .. table.concat(tinted, ", ")
	end
	return string.format(
		"  %s: %d part(s), bbox %s, PrimaryPart=%s%s",
		name,
		countParts(template),
		sizeString(size),
		(root :: BasePart).Name,
		extra
	)
end

if templatesAllPresent() then
	line("Templates already prepared; verifying and leaving them in place.")
	for _, name in TEMPLATE_NAMES do
		line(verifyTemplate(name))
	end
	local destroyed: { string } = {}
	for _, child in MapAssets:GetChildren() do
		if not TEMPLATE_SET[child.Name] then
			table.insert(destroyed, child.ClassName .. " '" .. child.Name .. "'")
			child:Destroy()
		end
	end
	line("Destroyed leftovers: " .. (#destroyed > 0 and table.concat(destroyed, ", ") or "(none)"))
	return table.concat(report, "\n")
end

-- Fresh build: every source must be present.
local packModels = findPackModelsFolder()
if packModels == nil then
	error("MapAssets." .. TREE_PACK_NAME .. " tree Models folder not found; insert the tree pack first")
end
for _, spec in ROCK_SOURCES do
	if MapAssets:FindFirstChild(spec.source) == nil then
		error("MapAssets." .. spec.source .. " not found; insert rock asset " .. spec.source)
	end
end
if MapAssets:FindFirstChild(MESA_SOURCE) == nil then
	error("MapAssets." .. MESA_SOURCE .. " not found; insert the mesa asset first")
end

-- Report the pack's tree models before consuming them.
local packTreeModels: { Model } = {}
for _, c in packModels:GetChildren() do
	if c:IsA("Model") then
		table.insert(packTreeModels, c)
	end
end
line(string.format("Pack tree models (%d):", #packTreeModels))
for _, m in packTreeModels do
	line(string.format("  %s: %d part(s), bbox %s", m.Name, countParts(m), sizeString(worldSize(m))))
end

local function finishTemplate(name: string, template: Model, scale: number, preferPrimary: string?)
	local removed = sanitizeTemplate(template)
	for _, d in template:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local rootName = ANCHOR_NAME .. " (" .. (preferPrimary or "anchor") .. ")"
	installRoot(template)
	local _, size = template:GetBoundingBox()
	local extra = ""
	if #removed > 0 then
		extra = "; removed non-visual " .. table.concat(removed, ", ")
	end
	line(
		string.format(
			"Built %s: %d part(s), bbox %s, scale %.3f, PrimaryPart=%s%s",
			name,
			countParts(template),
			sizeString(size),
			scale,
			rootName,
			extra
		)
	)
end

-- Trees: clone the chosen pack models, scale each to TREE_HEIGHT tall and tint
-- the canopy parts dark green.
for i, pickName in TREE_PICKS do
	local srcModel = packModels:FindFirstChild(pickName)
	if srcModel == nil or not srcModel:IsA("Model") then
		error("pack tree model " .. pickName .. " not found under " .. TREE_PACK_NAME)
	end
	local template = srcModel:Clone()
	template.Name = "Tree_" .. i
	template.PrimaryPart = nil
	template.Parent = MapAssets
	sanitizeTemplate(template)
	local before = worldSize(template)
	local scale = TREE_HEIGHT / before.Y
	template:ScaleTo(scale)
	for _, d in template:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local tinted = tintLeaves(template)
	finishTemplate(template.Name, template, scale, "trunk")
	if #tinted > 0 then
		line("  leaf parts tinted RGB(46,92,40): " .. table.concat(tinted, ", "))
	end
end

-- Rocks: clone each chosen rock asset and normalise to ROCK_WIDTH across.
for _, spec in ROCK_SOURCES do
	local src = MapAssets:FindFirstChild(spec.source)
	local template = src:Clone()
	if not template:IsA("Model") then
		error(spec.source .. " is a " .. template.ClassName .. ", expected Model")
	end
	template.Name = spec.name
	template.PrimaryPart = nil
	template.Parent = MapAssets
	sanitizeTemplate(template)
	local before = worldSize(template)
	local scale = ROCK_WIDTH / math.max(before.X, before.Z)
	template:ScaleTo(scale)
	finishTemplate(template.Name, template, scale, nil)
end

-- Mesa: clone the rock formation and normalise to MESA_WIDTH across.
do
	local src = MapAssets:FindFirstChild(MESA_SOURCE)
	local template = src:Clone()
	template.Name = "Mesa_1"
	template.PrimaryPart = nil
	template.Parent = MapAssets
	sanitizeTemplate(template)
	local before = worldSize(template)
	local scale = MESA_WIDTH / math.max(before.X, before.Z)
	template:ScaleTo(scale)
	finishTemplate(template.Name, template, scale, nil)
end

-- Destroy everything left over from the inserted assets (the unused pack
-- contents, rejected candidates and the consumed source models).
local destroyed: { string } = {}
for _, child in MapAssets:GetChildren() do
	if not TEMPLATE_SET[child.Name] then
		table.insert(destroyed, child.ClassName .. " '" .. child.Name .. "'")
		child:Destroy()
	end
end
line("Destroyed leftovers: " .. (#destroyed > 0 and table.concat(destroyed, ", ") or "(none)"))

return table.concat(report, "\n")
