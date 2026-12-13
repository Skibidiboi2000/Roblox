-- 3D showcase: a glowing dimension rift behind broken glass, picture flags on the pillars,
-- and the selected character standing in front. No animation, everything is static.
-- shortcut: the mannequin stands in for characters that have no userId.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PreviewRig = require(script.Parent:WaitForChild("PreviewRig"))
local RiftLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RiftLayout"))

local PORTAL_BRIGHTNESS = 6

local RIFT_CENTER = Vector3.new(0, 5, -3)
local RIFT_RADIUS = 4.3
local RIFT_SEED = 20261213
local SHARD_COUNT = 28
local CRACK_COUNT = 14

-- Picture hung over each pillar (uploaded copy of assets/portal-board.png, 405x720).
local FLAG_IMAGE_ID = "rbxassetid://121929675964482"
local FLAG_WIDTH = 2.4
local FLAG_HEIGHT = FLAG_WIDTH * 720 / 405

local DARK_STEEL = Color3.fromRGB(34, 42, 50)
local CYAN = Color3.fromRGB(30, 200, 215)
local GLASS_COLOR = Color3.fromRGB(190, 230, 255)

-- Concentric discs from the outside in. Neon plus bloom turns them into a glowing core.
local RIFT_RINGS = {
	{ scale = 1.0, color = Color3.fromRGB(90, 40, 190) },
	{ scale = 0.8, color = Color3.fromRGB(70, 120, 255) },
	{ scale = 0.55, color = Color3.fromRGB(150, 225, 255) },
	{ scale = 0.3, color = Color3.fromRGB(255, 255, 255) },
}

local ShowcaseChamber = {}
ShowcaseChamber.__index = ShowcaseChamber

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

local function addGlow(parent: Instance, color: Color3, brightness: number, range: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Parent = parent
	return light
end

local function buildWalls(model: Model)
	makePart("Floor", Vector3.new(60, 1, 60), CFrame.new(0, -0.5, 0), Color3.fromRGB(38, 44, 52), Enum.Material.Concrete, model)
	makePart("BackWall", Vector3.new(60, 24, 1), CFrame.new(0, 12, -10), Color3.fromRGB(58, 70, 80), Enum.Material.Concrete, model)
	makePart("WallBandHigh", Vector3.new(60, 1.4, 0.2), CFrame.new(0, 16, -9.4), Color3.fromRGB(22, 28, 34), Enum.Material.Metal, model)
	makePart("WallBandLow", Vector3.new(60, 0.6, 0.2), CFrame.new(0, 13.6, -9.4), Color3.fromRGB(22, 28, 34), Enum.Material.Metal, model)

	for _, x in { -12, 12 } do
		for _, y in { 3.5, 10.5 } do
			local rivet = makePart(
				"Rivet",
				Vector3.new(0.3, 0.6, 0.6),
				CFrame.new(x, y, -9.35) * CFrame.Angles(0, math.rad(90), 0),
				Color3.fromRGB(70, 90, 140), Enum.Material.Metal, model
			)
			rivet.Shape = Enum.PartType.Cylinder
		end
	end
end

-- Returns the light that ShowcaseChamber:flash() brightens.
local function buildRiftCore(model: Model): PointLight
	local innermostDisc
	for index, ring in RIFT_RINGS do
		local diameter = RIFT_RADIUS * 2 * ring.scale
		innermostDisc = makePart(
			"RiftRing" .. index,
			Vector3.new(0.1, diameter, diameter),
			CFrame.new(RIFT_CENTER + Vector3.new(0, 0, index * 0.04)) * CFrame.Angles(0, math.rad(90), 0),
			ring.color, Enum.Material.Neon, model
		)
		innermostDisc.Shape = Enum.PartType.Cylinder
	end
	return addGlow(innermostDisc, Color3.fromRGB(200, 220, 255), PORTAL_BRIGHTNESS, 40)
end

-- Triangular glass shards around the rim. A wedge's triangle lies in its Y/Z plane, so the
-- final 90 degree turn about Y puts that triangle facing the camera before the random roll and tilt.
local function buildShards(model: Model)
	for index, shard in RiftLayout.shards(RIFT_SEED, SHARD_COUNT, RIFT_RADIUS) do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "GlassShard" .. index
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.Size = Vector3.new(0.06, shard.height, shard.width)
		wedge.CFrame = CFrame.new(RIFT_CENTER + Vector3.new(shard.x, shard.y, shard.depth))
			* CFrame.Angles(0, 0, math.rad(shard.roll))
			* CFrame.Angles(math.rad(shard.tiltX), math.rad(shard.tiltY), 0)
			* CFrame.Angles(0, math.rad(90), 0)
		wedge.Color = GLASS_COLOR
		wedge.Material = Enum.Material.Glass
		wedge.Transparency = 0.35
		wedge.Reflectance = 0.15
		wedge.Parent = model
	end
end

local function buildCracks(model: Model)
	for index, crack in RiftLayout.cracks(RIFT_SEED + 1, CRACK_COUNT, RIFT_RADIUS) do
		local angle = math.rad(crack.angle)
		local length = crack.outerRadius - crack.innerRadius
		local middle = (crack.innerRadius + crack.outerRadius) / 2
		makePart(
			"GlassCrack" .. index,
			Vector3.new(length, 0.07, 0.05),
			CFrame.new(RIFT_CENTER + Vector3.new(math.cos(angle) * middle, math.sin(angle) * middle, 0.25))
				* CFrame.Angles(0, 0, angle),
			Color3.new(1, 1, 1), Enum.Material.Neon, model
		)
	end
end

local function buildPillars(model: Model)
	for _, x in { -8.8, 8.8 } do
		local tube = makePart("PillarTube", Vector3.new(0.9, 10, 0.9), CFrame.new(x, 6, -3), CYAN, Enum.Material.Neon, model)
		addGlow(tube, CYAN, 3, 24)
		makePart("PillarBase", Vector3.new(2.2, 1, 2.2), CFrame.new(x, 0.5, -3), DARK_STEEL, Enum.Material.Metal, model)
		makePart("PillarCollar", Vector3.new(1.6, 0.6, 1.6), CFrame.new(x, 8.6, -3), DARK_STEEL, Enum.Material.Metal, model)
		makePart("PillarCap", Vector3.new(1.6, 0.5, 1.6), CFrame.new(x, 11.25, -3), DARK_STEEL, Enum.Material.Metal, model)
	end
end

-- One picture flag per pillar, hung from a thin bar in front of the glowing tube.
local function buildFlags(model: Model)
	local flagCenterY = 6
	for _, x in { -8.8, 8.8 } do
		local flag = makePart(
			"PillarFlag",
			Vector3.new(FLAG_WIDTH, FLAG_HEIGHT, 0.05),
			CFrame.new(x, flagCenterY, -2.4),
			Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model
		)

		-- The camera looks down -Z, so the visible face is the Back face.
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Back
		surface.LightInfluence = 0
		surface.Parent = flag

		local image = Instance.new("ImageLabel")
		image.Size = UDim2.new(1, 0, 1, 0)
		image.BackgroundTransparency = 1
		image.Image = FLAG_IMAGE_ID
		image.Parent = surface

		makePart(
			"FlagBar",
			Vector3.new(FLAG_WIDTH + 0.4, 0.15, 0.15),
			CFrame.new(x, flagCenterY + FLAG_HEIGHT / 2 + 0.08, -2.4),
			DARK_STEEL, Enum.Material.Metal, model
		)
	end
end

local function buildMannequin(model: Model)
	local gray = Color3.fromRGB(120, 120, 130)
	local function limb(name: string, size: Vector3, position: Vector3): Part
		return makePart(name, size, CFrame.new(position), gray, Enum.Material.SmoothPlastic, model)
	end
	return {
		Head = limb("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 5.1, 0)),
		Torso = limb("Torso", Vector3.new(1.6, 2, 0.9), Vector3.new(0, 3.5, 0)),
		ArmL = limb("ArmL", Vector3.new(0.5, 1.8, 0.5), Vector3.new(-1.1, 3.6, 0)),
		ArmR = limb("ArmR", Vector3.new(0.5, 1.8, 0.5), Vector3.new(1.1, 3.6, 0)),
		LegL = limb("LegL", Vector3.new(0.6, 2.4, 0.6), Vector3.new(-0.45, 1.3, 0)),
		LegR = limb("LegR", Vector3.new(0.6, 2.4, 0.6), Vector3.new(0.45, 1.3, 0)),
	}
end

-- Dark ambient light plus bloom so the neon parts glow.
local function applyLighting()
	Lighting.Ambient = Color3.fromRGB(100, 118, 134)
	Lighting.OutdoorAmbient = Color3.fromRGB(100, 118, 134)
	Lighting.ClockTime = 0
	Lighting.Brightness = 0 -- no directional sun or moon light, only the ambient light and the chamber lights

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "ChamberBloom"
	bloom.Intensity = 0.5
	bloom.Size = 28
	bloom.Threshold = 0.9
	bloom.Parent = Lighting
end

function ShowcaseChamber.new()
	local self = setmetatable({}, ShowcaseChamber)
	local model = Instance.new("Model")
	model.Name = "SelectionChamber"

	buildWalls(model)
	self.portalLight = buildRiftCore(model)
	buildShards(model)
	buildCracks(model)
	buildPillars(model)
	buildFlags(model)
	self.mannequin = buildMannequin(model)
	self.rig = PreviewRig.new(model)
	self.shownKey = nil

	applyLighting()
	model.Parent = workspace
	self.model = model
	return self
end

function ShowcaseChamber:_setMannequinVisible(visible: boolean)
	for _, part in self.mannequin do
		part.Transparency = if visible then 0 else 1
	end
end

-- Shows the character's avatar in front of the rift, or the mannequin tinted with the skin
-- color when no avatar is set. Calling it again with the same character and skin does nothing.
function ShowcaseChamber:showCharacter(character, skin)
	local key = character.id .. "/" .. skin.name
	if key == self.shownKey then
		return
	end
	self.shownKey = key

	for _, part in self.mannequin do
		part.Color = skin.color
	end

	local userId = skin.userId or character.userId
	-- With a userId the mannequin stays hidden while the avatar downloads.
	self:_setMannequinVisible(userId == nil)
	self.rig:show(userId, function(avatarShown)
		self:_setMannequinVisible(not avatarShown)
	end)
end

function ShowcaseChamber:flash()
	self.portalLight.Brightness = PORTAL_BRIGHTNESS * 3
	local tween = TweenService:Create(self.portalLight, TweenInfo.new(0.6), { Brightness = PORTAL_BRIGHTNESS })
	tween:Play()
end

return ShowcaseChamber
