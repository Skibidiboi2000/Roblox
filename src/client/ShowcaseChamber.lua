-- 3D showcase: metal chamber with a chamfered glowing portal door, keypad, neon
-- pillars and a mannequin preview.
-- shortcut: the mannequin stands in for real character models and portal VFX.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local PreviewRig = require(script.Parent:WaitForChild("PreviewRig"))

local PORTAL_BRIGHTNESS = 6
local SQRT2 = math.sqrt(2)

-- Picture shown on the portal board (uploaded copy of assets/portal-board.png, 405x720).
local PORTAL_IMAGE_ID = "rbxassetid://121929675964482"
local PORTAL_IMAGE_SIZE = Vector2.new(405, 720)
local PORTAL_WIDTH = 8.8
local PORTAL_HEIGHT = 8.4
local PORTAL_CHAMFER = 1.8
local PORTAL_BOTTOM_Y = 0.8
local PORTAL_Z = -3
local PORTAL_THICKNESS = 0.3

local STEEL = Color3.fromRGB(150, 165, 175)
local DARK_STEEL = Color3.fromRGB(34, 42, 50)
local CYAN = Color3.fromRGB(30, 200, 215)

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

-- Rectangle with both top corners cut at 45 degrees. Returns the parts, the full-height
-- center rectangle is second. A square rotated 45 degrees centered on each cut corner
-- fills exactly the triangle that the two rectangles leave empty.
local function makeChamferedPanel(
	name: string,
	width: number,
	height: number,
	chamfer: number,
	bottomY: number,
	z: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): { Part }
	local lower = makePart(
		name .. "Lower",
		Vector3.new(width, height - chamfer, thickness),
		CFrame.new(0, bottomY + (height - chamfer) / 2, z),
		color, material, parent
	)
	local center = makePart(
		name .. "Center",
		Vector3.new(width - 2 * chamfer, height, thickness),
		CFrame.new(0, bottomY + height / 2, z),
		color, material, parent
	)
	local parts = { lower, center }
	for _, side in { -1, 1 } do
		local corner = makePart(
			name .. "Corner",
			Vector3.new(chamfer * SQRT2, chamfer * SQRT2, thickness),
			CFrame.new(side * (width / 2 - chamfer), bottomY + height - chamfer, z) * CFrame.Angles(0, 0, math.rad(45)),
			color, material, parent
		)
		table.insert(parts, corner)
	end
	return parts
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

-- Picture board inside the door frame. The two top corners are cut by steel squares
-- rotated 45 degrees, the same shape the frame uses.
local function buildPortalBoard(model: Model): PointLight
	local board = makePart(
		"PortalBoard",
		Vector3.new(PORTAL_WIDTH, PORTAL_HEIGHT, PORTAL_THICKNESS),
		CFrame.new(0, PORTAL_BOTTOM_Y + PORTAL_HEIGHT / 2, PORTAL_Z),
		Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model
	)

	-- The camera looks down -Z, so the visible face is the Back face.
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.LightInfluence = 0
	surface.Parent = board

	-- Crop the portrait picture to the board's aspect ratio, keeping the top (the face).
	local cropHeight = PORTAL_IMAGE_SIZE.X * PORTAL_HEIGHT / PORTAL_WIDTH
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.new(1, 0, 1, 0)
	image.BackgroundTransparency = 1
	image.Image = PORTAL_IMAGE_ID
	image.ScaleType = Enum.ScaleType.Stretch
	image.ImageRectOffset = Vector2.new(0, 30)
	image.ImageRectSize = Vector2.new(PORTAL_IMAGE_SIZE.X, cropHeight)
	image.Parent = surface

	local boardTop = PORTAL_BOTTOM_Y + PORTAL_HEIGHT
	for _, side in { -1, 1 } do
		makePart(
			"PortalCornerMask",
			Vector3.new(PORTAL_CHAMFER * SQRT2, PORTAL_CHAMFER * SQRT2, 0.05),
			CFrame.new(side * PORTAL_WIDTH / 2, boardTop, PORTAL_Z + PORTAL_THICKNESS / 2 + 0.03) * CFrame.Angles(0, 0, math.rad(45)),
			STEEL, Enum.Material.Metal, model
		)
	end

	return addGlow(board, Color3.fromRGB(220, 235, 255), PORTAL_BRIGHTNESS, 40)
end

local function buildKeypad(model: Model)
	makePart("KeypadPlate", Vector3.new(1.6, 2.2, 0.2), CFrame.new(-5.4, 5, -3), DARK_STEEL, Enum.Material.Metal, model)
	for row = 0, 3 do
		for column = -1, 1 do
			makePart(
				"KeypadKey",
				Vector3.new(0.32, 0.32, 0.05),
				CFrame.new(-5.4 + column * 0.4, 5.55 - row * 0.4, -2.88),
				CYAN, Enum.Material.Neon, model
			)
		end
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

-- Dark ambient light plus bloom so the neon parts glow like the reference.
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
	-- 11.5 tall so the portal's corner masks sit fully inside the frame outline.
	makeChamferedPanel("DoorFrame", 13, 11.5, 2.5, 0, -3.6, 1, STEEL, Enum.Material.Metal, model)

	self.portalLight = buildPortalBoard(model)

	buildKeypad(model)
	buildPillars(model)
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

-- Shows the character's avatar in front of the door, or the mannequin tinted with the skin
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
