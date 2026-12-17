-- 3D showcase: a pane of glass in front of a glowing dimension rift, picture flags on the pillars,
-- and the selected character standing in front. The glass is intact until a character is picked,
-- then it cracks outward and shards burst from it.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PreviewRig = require(script.Parent:WaitForChild("PreviewRig"))
local RiftLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RiftLayout"))

-- The rift light sits about 3 studs behind the dummy, so anything near 6 blows the dummy out
-- to white. 1.2 still lights the chamber without hiding the character.
local PORTAL_BRIGHTNESS = 1.2

local RIFT_CENTER = Vector3.new(0, 5, -3)
local RIFT_RADIUS = 4.3

-- The glass pane sits between the rift and the character.
local GLASS_CENTER = Vector3.new(0, 5.5, -2.5)
local GLASS_SIZE = 11
local GLASS_COLOR = Color3.fromRGB(190, 230, 255)
local GLASS_TRANSPARENCY = 0.8
local GLASS_FRAME_WIDTH = 0.3

-- Cracked glass picture, a white-on-transparent version of assets/broken-glass.png.
local CRACK_IMAGE_ID = "rbxassetid://83472866224951"
local CRACK_TRANSPARENCY = 0.3
local CRACK_START_SCALE = 0.7
local CRACK_TIME = 0.3

local SHARD_SEED = 20261213
local SHARD_COUNT = 28
local SHARD_RING_RADIUS = 4.5
local SHARD_COLOR = Color3.fromRGB(215, 235, 245)
local SHARD_TRANSPARENCY = 0.55
local SHARD_REFLECTANCE = 0.5
local SHARD_THICKNESS = 0.2
local SHARD_TIME = 0.5

-- Picture hung over each pillar, covering the glowing tube from base to cap. The 405x720
-- picture is cropped to a strip around the man.
local FLAG_IMAGE_ID = "rbxassetid://121929675964482"
local FLAG_CROP_X = 75
local FLAG_CROP_WIDTH = 210
local FLAG_IMAGE_HEIGHT = 720
local FLAG_HEIGHT = 10
local FLAG_WIDTH = FLAG_HEIGHT * FLAG_CROP_WIDTH / FLAG_IMAGE_HEIGHT

local DARK_STEEL = Color3.fromRGB(34, 42, 50)
local CYAN = Color3.fromRGB(30, 200, 215)

-- The pillars are about 9.7 studs from the character, so this range keeps their cyan glow off it.
local PILLAR_GLOW_RANGE = 7

-- White light from the camera side so the character shows its own texture colors.
local KEY_LIGHT_POSITION = Vector3.new(0, 5, 5)
local KEY_LIGHT_BRIGHTNESS = 2
local KEY_LIGHT_RANGE = 14
local KEY_LIGHT_ANGLE = 70

-- Concentric discs from the outside in. Neon plus bloom turns them into a glowing core.
local RIFT_RINGS = {
	{ scale = 1.0, color = Color3.fromRGB(90, 40, 190) },
	{ scale = 0.8, color = Color3.fromRGB(70, 120, 255) },
	{ scale = 0.55, color = Color3.fromRGB(150, 225, 255) },
	{ scale = 0.3, color = Color3.fromRGB(255, 255, 255) },
}

local ShowcaseChamber = {}
ShowcaseChamber.__index = ShowcaseChamber

-- Baked animation data for a character's homeAnimation, nil when it has none or the module is missing.
local function loadAnimation(name: string?)
	if not name then
		return nil
	end
	local ok, dataOrError = pcall(function()
		local animations = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("animations")
		return require(animations:WaitForChild(name, 5))
	end)
	if not ok then
		warn("ShowcaseChamber could not load animation " .. name .. ": " .. tostring(dataOrError))
		return nil
	end
	return dataOrError
end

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

-- The camera looks down -Z, so the face a viewer sees is the Back face.
local function addPicture(part: Part, imageId: string): ImageLabel
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.LightInfluence = 0
	surface.Parent = part

	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = imageId
	image.Size = UDim2.new(1, 0, 1, 0)
	image.Parent = surface
	return image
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

-- Intact pane plus the cracked-glass picture in front of it. The picture starts invisible and small.
-- It lives on its own invisible part because a SurfaceGui on the glass material itself does not draw.
local function buildGlass(model: Model): ImageLabel
	local pane = makePart(
		"GlassPane",
		Vector3.new(GLASS_SIZE, GLASS_SIZE, 0.1),
		CFrame.new(GLASS_CENTER),
		GLASS_COLOR, Enum.Material.Glass, model
	)
	pane.Transparency = GLASS_TRANSPARENCY
	pane.Reflectance = 0.1

	local crackCanvas = makePart(
		"GlassCracks",
		Vector3.new(GLASS_SIZE, GLASS_SIZE, 0.02),
		CFrame.new(GLASS_CENTER + Vector3.new(0, 0, 0.08)),
		GLASS_COLOR, Enum.Material.SmoothPlastic, model
	)
	crackCanvas.Transparency = 1

	local crackImage = addPicture(crackCanvas, CRACK_IMAGE_ID)
	crackImage.AnchorPoint = Vector2.new(0.5, 0.5)
	crackImage.Position = UDim2.new(0.5, 0, 0.5, 0)

	-- A thin steel frame so the intact pane reads as a window.
	local halfSize = GLASS_SIZE / 2
	for _, side in { -1, 1 } do
		makePart(
			"GlassFrameSide",
			Vector3.new(GLASS_FRAME_WIDTH, GLASS_SIZE + 2 * GLASS_FRAME_WIDTH, 0.3),
			CFrame.new(GLASS_CENTER + Vector3.new(side * (halfSize + GLASS_FRAME_WIDTH / 2), 0, 0)),
			DARK_STEEL, Enum.Material.Metal, model
		)
		makePart(
			"GlassFrameEdge",
			Vector3.new(GLASS_SIZE, GLASS_FRAME_WIDTH, 0.3),
			CFrame.new(GLASS_CENTER + Vector3.new(0, side * (halfSize + GLASS_FRAME_WIDTH / 2), 0)),
			DARK_STEEL, Enum.Material.Metal, model
		)
	end
	return crackImage
end

-- Triangular glass shards. Each starts invisible at the middle of the pane and flies out to its
-- place. A wedge's triangle lies in its Y/Z plane, so the final 90 degree turn about Y puts that
-- triangle facing the camera before the random roll and tilt.
local function buildShards(model: Model)
	local shards = {}
	for index, shard in RiftLayout.shards(SHARD_SEED, SHARD_COUNT, SHARD_RING_RADIUS) do
		local finalCFrame = CFrame.new(GLASS_CENTER + Vector3.new(shard.x, shard.y, shard.depth))
			* CFrame.Angles(0, 0, math.rad(shard.roll))
			* CFrame.Angles(math.rad(shard.tiltX), math.rad(shard.tiltY), 0)
			* CFrame.Angles(0, math.rad(90), 0)

		local wedge = Instance.new("WedgePart")
		wedge.Name = "GlassShard" .. index
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.Size = Vector3.new(SHARD_THICKNESS, shard.height, shard.width)
		wedge.Color = SHARD_COLOR
		wedge.Material = Enum.Material.Glass
		wedge.Reflectance = SHARD_REFLECTANCE
		wedge.Transparency = 1
		wedge.Parent = model

		table.insert(shards, {
			part = wedge,
			finalCFrame = finalCFrame,
			startCFrame = CFrame.new(GLASS_CENTER + Vector3.new(0, 0, shard.depth)) * finalCFrame.Rotation,
		})
	end
	return shards
end

local function buildPillars(model: Model)
	for _, x in { -8.8, 8.8 } do
		local tube = makePart("PillarTube", Vector3.new(0.9, 10, 0.9), CFrame.new(x, 6, -3), CYAN, Enum.Material.Neon, model)
		addGlow(tube, CYAN, 3, PILLAR_GLOW_RANGE)
		makePart("PillarBase", Vector3.new(2.2, 1, 2.2), CFrame.new(x, 0.5, -3), DARK_STEEL, Enum.Material.Metal, model)
		makePart("PillarCollar", Vector3.new(1.6, 0.6, 1.6), CFrame.new(x, 8.6, -3), DARK_STEEL, Enum.Material.Metal, model)
		makePart("PillarCap", Vector3.new(1.6, 0.5, 1.6), CFrame.new(x, 11.25, -3), DARK_STEEL, Enum.Material.Metal, model)
	end
end

-- One picture flag per pillar, in front of the base, collar and cap so it covers the whole column.
local function buildFlags(model: Model)
	for _, x in { -8.8, 8.8 } do
		local flag = makePart(
			"PillarFlag",
			Vector3.new(FLAG_WIDTH, FLAG_HEIGHT, 0.05),
			CFrame.new(x, 6, -1.8),
			Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model
		)
		local image = addPicture(flag, FLAG_IMAGE_ID)
		image.ScaleType = Enum.ScaleType.Stretch
		image.ImageRectOffset = Vector2.new(FLAG_CROP_X, 0)
		image.ImageRectSize = Vector2.new(FLAG_CROP_WIDTH, FLAG_IMAGE_HEIGHT)
	end
end

-- An invisible part in front of the character holding a white spotlight aimed at it (-Z).
local function buildKeyLight(model: Model)
	local holder = makePart("CharacterKeyLight", Vector3.new(0.2, 0.2, 0.2), CFrame.new(KEY_LIGHT_POSITION), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model)
	holder.Transparency = 1
	holder.CastShadow = false

	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Color = Color3.new(1, 1, 1)
	light.Brightness = KEY_LIGHT_BRIGHTNESS
	light.Range = KEY_LIGHT_RANGE
	light.Angle = KEY_LIGHT_ANGLE
	light.Shadows = false
	light.Parent = holder
end

-- Dark ambient light plus bloom so the neon parts glow.
local function applyLighting()
	Lighting.Ambient = Color3.fromRGB(48, 56, 68)
	Lighting.OutdoorAmbient = Color3.fromRGB(48, 56, 68)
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
	self.crackImage = buildGlass(model)
	self.shards = buildShards(model)
	buildPillars(model)
	buildFlags(model)
	buildKeyLight(model)
	self.rig = PreviewRig.new(model)
	self.breakTweens = {}
	self.flashTween = nil
	self.shownKey = nil

	applyLighting()
	model.Parent = workspace
	self.model = model
	self:_resetGlass()
	return self
end

-- Puts the glass back to intact: no cracks, shards hidden at the middle.
function ShowcaseChamber:_resetGlass()
	for _, tween in self.breakTweens do
		tween:Cancel()
	end
	self.breakTweens = {}

	self.crackImage.ImageTransparency = 1
	self.crackImage.Size = UDim2.new(CRACK_START_SCALE, 0, CRACK_START_SCALE, 0)
	for _, shard in self.shards do
		shard.part.Transparency = 1
		shard.part.CFrame = shard.startCFrame
	end
end

-- Cracks spread across the pane while the shards fly out, and the rift flashes.
function ShowcaseChamber:_breakGlass()
	self:_resetGlass()

	local crackInfo = TweenInfo.new(CRACK_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	table.insert(self.breakTweens, TweenService:Create(self.crackImage, crackInfo, {
		ImageTransparency = CRACK_TRANSPARENCY,
		Size = UDim2.new(1, 0, 1, 0),
	}))

	local shardInfo = TweenInfo.new(SHARD_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	for _, shard in self.shards do
		table.insert(self.breakTweens, TweenService:Create(shard.part, shardInfo, {
			CFrame = shard.finalCFrame,
			Transparency = SHARD_TRANSPARENCY,
		}))
	end

	for _, tween in self.breakTweens do
		tween:Play()
	end
	self:flash()
end

-- Nothing selected: intact glass and no character.
function ShowcaseChamber:showIdle()
	self.shownKey = nil
	self.rig:hide()
	self:_resetGlass()
	if self.flashTween then
		self.flashTween:Cancel()
		self.flashTween = nil
	end
	self.portalLight.Brightness = PORTAL_BRIGHTNESS
end

-- Breaks the glass and shows the character: the ReplicatedStorage preview model when the
-- character has one, otherwise the avatar when a userId is set (or the R15 dummy if it cannot
-- load), otherwise the R15 dummy painted with the skin color. A character with a home
-- animation plays it once the model is showing.
-- Calling it again with the same character and skin does nothing.
function ShowcaseChamber:showCharacter(character, skin)
	local key = character.id .. "/" .. skin.name
	if key == self.shownKey then
		return
	end
	self.shownKey = key
	self:_breakGlass()

	local userId = skin.userId or character.userId
	local function playHomeAnimation()
		local animationRef = character.homeAnimationId or loadAnimation(character.homeAnimation)
		if animationRef and self.shownKey == key then
			self.rig:play(animationRef)
		end
	end
	-- If even the dummy cannot be built, clear the key so picking the character again retries.
	local function showDummy()
		self.rig:showDummy(skin.color, function(dummyShown)
			if dummyShown then
				playHomeAnimation()
			else
				self.shownKey = nil
			end
		end)
	end
	if character.previewModelName then
		self.rig:showReplicated(character.previewModelName, function(shown)
			if shown then
				playHomeAnimation()
			else
				showDummy()
			end
		end)
	elseif userId then
		self.rig:showAvatar(userId, function(avatarShown)
			if avatarShown then
				playHomeAnimation()
			else
				showDummy()
			end
		end)
	else
		showDummy()
	end
end

-- Warms up the preview model in the background so picking the character is instant.
function ShowcaseChamber:preloadPreviewModel(name: string)
	self.rig:preloadReplicated(name)
end

function ShowcaseChamber:flash()
	self.portalLight.Brightness = PORTAL_BRIGHTNESS * 3
	if self.flashTween then
		self.flashTween:Cancel()
	end
	self.flashTween = TweenService:Create(self.portalLight, TweenInfo.new(0.6), { Brightness = PORTAL_BRIGHTNESS })
	self.flashTween:Play()
end

-- Tears the chamber down once the player leaves for the battleground.
function ShowcaseChamber:destroy()
	if self.rig then
		self.rig:hide()
	end
	for _, tween in self.breakTweens do
		tween:Cancel()
	end
	if self.flashTween then
		self.flashTween:Cancel()
	end
	self.model:Destroy()
end

return ShowcaseChamber
