-- Shows a Roblox user's avatar standing in front of the door. Models are built once per
-- user id and then reused. No animation, the avatar holds its default standing pose.

local Players = game:GetService("Players")

local PreviewRig = {}
PreviewRig.__index = PreviewRig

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

function PreviewRig.new(parent: Instance)
	local self = setmetatable({}, PreviewRig)
	self.parent = parent
	self.rigsByUserId = {}
	self.visibleRig = nil
	self.requestId = 0
	return self
end

-- Yields while the avatar downloads. Returns nil when it cannot be loaded.
function PreviewRig:_loadRig(userId: number): Model?
	local cached = self.rigsByUserId[userId]
	if cached then
		return cached
	end

	local ok, modelOrError = pcall(Players.CreateHumanoidModelFromUserId, Players, userId)
	if not ok then
		warn("PreviewRig could not load avatar " .. userId .. ": " .. tostring(modelOrError))
		return nil
	end

	-- Two requests for the same user can overlap, keep the first model that finished.
	local existing = self.rigsByUserId[userId]
	if existing then
		modelOrError:Destroy()
		return existing
	end
	prepareRig(modelOrError)
	self.rigsByUserId[userId] = modelOrError
	return modelOrError
end

-- Replaces the visible avatar. onDone(true) means an avatar is showing,
-- onDone(false) means there is none (no userId or the download failed).
-- A newer show() call cancels the pending onDone of an older one.
function PreviewRig:show(userId: number?, onDone: (boolean) -> ())
	self.requestId += 1
	local requestId = self.requestId

	if self.visibleRig then
		self.visibleRig.Parent = nil
		self.visibleRig = nil
	end
	if not userId then
		onDone(false)
		return
	end

	task.spawn(function()
		local rig = self:_loadRig(userId)
		if requestId ~= self.requestId then
			return
		end
		if rig then
			rig.Parent = self.parent
			self.visibleRig = rig
		end
		onDone(rig ~= nil)
	end)
end

return PreviewRig
