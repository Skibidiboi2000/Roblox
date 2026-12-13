-- 3D showcase: dark room, bright portal glow, neon pillars, mannequin preview.
-- shortcut: mannequin + flat glow stand in for real character models and portal VFX.

local TweenService = game:GetService("TweenService")

local PORTAL_BRIGHTNESS = 6

local ShowcaseChamber = {}
ShowcaseChamber.__index = ShowcaseChamber

local function makePart(name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	return p
end

local function addGlow(parent: Instance, color: Color3, brightness: number, range: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Parent = parent
	return l
end

function ShowcaseChamber.new()
	local self = setmetatable({}, ShowcaseChamber)
	local model = Instance.new("Model")
	model.Name = "SelectionChamber"

	makePart("Floor", Vector3.new(60, 1, 60), Vector3.new(0, -0.5, 0), Color3.fromRGB(38, 44, 52), Enum.Material.Concrete).Parent = model
	makePart("BackWall", Vector3.new(60, 18, 1), Vector3.new(0, 9, -10), Color3.fromRGB(52, 60, 70), Enum.Material.Concrete).Parent = model

	self.portal = makePart("Portal", Vector3.new(7, 8, 0.5), Vector3.new(0, 4.5, -3), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
	self.portal.Parent = model
	self.portalLight = addGlow(self.portal, Color3.fromRGB(220, 235, 255), PORTAL_BRIGHTNESS, 40)

	for _, x in { -8, 8 } do
		local pillar = makePart("Pillar", Vector3.new(0.6, 9, 0.6), Vector3.new(x, 4.5, -2), Color3.fromRGB(140, 240, 235), Enum.Material.Neon)
		pillar.Parent = model
		addGlow(pillar, Color3.fromRGB(140, 240, 235), 3, 24)
	end

	self.mannequin = {
		Head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 5.1, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		Torso = makePart("Torso", Vector3.new(1.6, 2, 0.9), Vector3.new(0, 3.5, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		ArmL = makePart("ArmL", Vector3.new(0.5, 1.8, 0.5), Vector3.new(-1.1, 3.6, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		ArmR = makePart("ArmR", Vector3.new(0.5, 1.8, 0.5), Vector3.new(1.1, 3.6, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		LegL = makePart("LegL", Vector3.new(0.6, 2.4, 0.6), Vector3.new(-0.45, 1.3, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		LegR = makePart("LegR", Vector3.new(0.6, 2.4, 0.6), Vector3.new(0.45, 1.3, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
	}
	for _, p in self.mannequin do
		p.Parent = model
	end

	model.Parent = workspace
	self.model = model
	return self
end

function ShowcaseChamber:setSkin(color: Color3)
	for _, p in self.mannequin do
		p.Color = color
	end
	self.portal.Color = color:Lerp(Color3.new(1, 1, 1), 0.85)
end

function ShowcaseChamber:flash()
	self.portalLight.Brightness = PORTAL_BRIGHTNESS * 3
	local tween = TweenService:Create(self.portalLight, TweenInfo.new(0.6), { Brightness = PORTAL_BRIGHTNESS })
	tween:Play()
end

return ShowcaseChamber