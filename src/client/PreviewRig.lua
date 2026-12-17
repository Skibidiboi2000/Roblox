-- Shows one character model at a time in front of the rift: a rigged model from
-- ReplicatedStorage, a Roblox user's avatar, or the R15 blocky dummy. Models are built once
-- and reused. A model holds its default standing pose until play() is given an animation.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HomeAnimation = require(script.Parent:WaitForChild("HomeAnimation"))

local PreviewRig = {}
PreviewRig.__index = PreviewRig

local DUMMY_KEY = "dummy"

-- Anchors the model, turns it toward the camera (+Z) and stands it on the floor (y = 0).
-- Only the root part stays anchored, the limbs hang off it through their joints so an animation
-- can move them. Without a root part everything is anchored.
local function prepareRig(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart")
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = root == nil or descendant == root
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

-- Waits until the rig's meshes and textures are ready. Freshly uploaded assets can
-- briefly answer "Asset content representation is being generated", so retry a few
-- times before showing the rig.
local function preloadRig(model: Model)
	local assets = {}
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("MeshPart") or descendant:IsA("Decal") or descendant:IsA("Texture") then
			table.insert(assets, descendant)
		end
	end
	if #assets == 0 then
		return
	end
	for _ = 1, 8 do
		local failed = false
		local ok = pcall(function()
			ContentProvider:PreloadAsync(assets, function(_, status)
				if status ~= Enum.AssetFetchStatus.Success then
					failed = true
				end
			end)
		end)
		if not ok then
			failed = true
		end
		if not failed then
			return
		end
		task.wait(0.4)
	end
end

-- Original transparencies are captured once per cached model. A second presentation
-- of the same rig can start while the first is still hidden and must not record 1.
local originalTransparency = setmetatable({}, { __mode = "k" })

-- Hides a rig while it is being attached so the engine can create its render
-- resources, remembering each part's original transparency.
local function hideRigParts(model: Model)
	local saved = originalTransparency[model]
	if not saved then
		saved = {}
		for _, descendant in ipairs(model:GetDescendants()) do
			if descendant:IsA("BasePart") then
				saved[descendant] = descendant.Transparency
			end
		end
		originalTransparency[model] = saved
	end
	for part in pairs(saved) do
		part.Transparency = 1
	end
end

-- Reveals every hidden part in the same frame so nothing appears piecemeal.
local function showRigParts(model: Model)
	local saved = originalTransparency[model]
	if not saved then
		return
	end
	for part, transparency in pairs(saved) do
		part.Transparency = transparency
	end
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

-- A rigged model stored in ReplicatedStorage. Yields, errors when it is missing or not a Model.
local function buildReplicated(name: string): Model
	local template = ReplicatedStorage:WaitForChild(name, 10)
	if not template or not template:IsA("Model") then
		error("PreviewRig model not found in ReplicatedStorage: " .. name)
	end
	return template:Clone()
end

function PreviewRig.new(parent: Instance)
	local self = setmetatable({}, PreviewRig)
	self.parent = parent
	self.rigsByKey = {}
	self.visibleRig = nil
	self.track = nil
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
		preloadRig(model)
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

function PreviewRig:_stopTrack()
	if self.track then
		self.track:Stop(0)
		self.track:Destroy()
		self.track = nil
	end
end

function PreviewRig:_detachVisibleRig()
	self:_stopTrack()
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
			hideRigParts(rig)
			rig.Parent = self.parent
			self.visibleRig = rig
			-- Preloading only truly builds render resources once the rig is in the
			-- DataModel. Do it again while hidden; bound the wait so a stalled asset
			-- cannot leave the rig invisible forever.
			local preloadDone = false
			task.spawn(function()
				preloadRig(rig)
				preloadDone = true
			end)
			for _ = 1, 90 do
				if preloadDone then
					break
				end
				task.wait()
			end
			task.wait()
			showRigParts(rig)
			if requestId ~= self.requestId then
				return
			end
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

-- Shows a rigged model stored in ReplicatedStorage (standard avatar facing, half turn applies).
-- onDone(false) means the model could not be cloned.
function PreviewRig:showReplicated(name: string, onDone: (boolean) -> ())
	self:_present("rs:" .. name, function()
		return buildReplicated(name)
	end, nil, onDone)
end

-- Builds and caches a replicated rig ahead of time so selecting it is instant.
function PreviewRig:preloadReplicated(name: string)
	task.spawn(function()
		self:_loadRig("rs:" .. name, function()
			return buildReplicated(name)
		end)
	end)
end

-- Plays an animation (asset id or baked data) on the rig that is showing. Does nothing when
-- no rig is showing.
function PreviewRig:play(animationRef)
	if not self.visibleRig then
		return
	end
	self:_stopTrack()
	self.track = HomeAnimation.play(self.visibleRig, animationRef)
end

function PreviewRig:hide()
	self.requestId += 1
	self:_detachVisibleRig()
end

return PreviewRig
