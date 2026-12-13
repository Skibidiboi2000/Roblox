-- Shows one character model at a time in front of the rift, either a Roblox user's avatar or
-- the R15 blocky dummy. Models are built once and reused. No animation, a model holds its
-- default standing pose.

local Players = game:GetService("Players")

local PreviewRig = {}
PreviewRig.__index = PreviewRig

local DUMMY_KEY = "dummy"

-- Anchors the model, turns it toward the camera (+Z) and stands it on the floor (y = 0).
local function prepareRig(model: Model)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	model:PivotTo(CFrame.Angles(0, math.pi, 0))
	local boxCFrame, boxSize = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() + Vector3.new(0, boxSize.Y / 2 - boxCFrame.Position.Y, 0))
end

local function tintRig(model: Model, color: Color3)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name ~= "HumanoidRootPart" then
			descendant.Color = color
		end
	end
end

local function buildAvatar(userId: number): Model
	return Players:CreateHumanoidModelFromUserIdAsync(userId)
end

-- A default HumanoidDescription is the plain R15 blocky dummy.
local function buildDummy(): Model
	return Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
end

function PreviewRig.new(parent: Instance)
	local self = setmetatable({}, PreviewRig)
	self.parent = parent
	self.rigsByKey = {}
	self.visibleRig = nil
	self.requestId = 0
	return self
end

-- Yields while the model builds. Returns nil when it cannot be built.
function PreviewRig:_loadRig(key: string, build: () -> Model): Model?
	local cached = self.rigsByKey[key]
	if cached then
		return cached
	end

	local ok, modelOrError = pcall(function()
		local model = build()
		prepareRig(model)
		return model
	end)
	if not ok then
		warn("PreviewRig could not build " .. key .. ": " .. tostring(modelOrError))
		return nil
	end

	-- Two requests for the same key can overlap, keep the first model that finished.
	local existing = self.rigsByKey[key]
	if existing then
		modelOrError:Destroy()
		return existing
	end
	self.rigsByKey[key] = modelOrError
	return modelOrError
end

function PreviewRig:_detachVisibleRig()
	if self.visibleRig then
		self.visibleRig.Parent = nil
		self.visibleRig = nil
	end
end

-- A newer request cancels the pending onDone of an older one.
function PreviewRig:_present(key: string, build: () -> Model, tint: Color3?, onDone: (boolean) -> ())
	self.requestId += 1
	local requestId = self.requestId
	self:_detachVisibleRig()

	task.spawn(function()
		local rig = self:_loadRig(key, build)
		if requestId ~= self.requestId then
			return
		end
		if rig then
			if tint then
				tintRig(rig, tint)
			end
			rig.Parent = self.parent
			self.visibleRig = rig
		end
		onDone(rig ~= nil)
	end)
end

-- onDone(true) means the avatar is showing, onDone(false) means it could not be loaded.
function PreviewRig:showAvatar(userId: number, onDone: (boolean) -> ())
	self:_present("user:" .. userId, function()
		return buildAvatar(userId)
	end, nil, onDone)
end

-- The dummy is painted with the skin color. onDone(false) means it could not be built.
function PreviewRig:showDummy(color: Color3, onDone: (boolean) -> ())
	self:_present(DUMMY_KEY, buildDummy, color, onDone)
end

function PreviewRig:hide()
	self.requestId += 1
	self:_detachVisibleRig()
end

return PreviewRig
