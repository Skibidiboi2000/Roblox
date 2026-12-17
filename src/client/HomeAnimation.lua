-- Plays an animation on an R15 rig: either an uploaded Animation asset (rbxassetid:// string) or
-- baked joint data (see src/shared/animations), turned into a KeyframeSequence once, registered
-- with the engine, and played through the rig's Animator. The rig keeps the last pose when the
-- animation ends instead of dropping back to its standing pose.

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local RunService = game:GetService("RunService")

local FADE_IN = 0.15
local ROOT_PART = "HumanoidRootPart"
-- Freeze this close to the end. A non-looped track that reaches its end stops and releases the pose.
local HOLD_MARGIN = 0.05

local HomeAnimation = {}

local registeredByData = {} -- [data] = { sequence = KeyframeSequence, id = string }

local PRIORITIES = {
	Idle = Enum.AnimationPriority.Idle,
	Movement = Enum.AnimationPriority.Movement,
	Action = Enum.AnimationPriority.Action,
	Core = Enum.AnimationPriority.Core,
}

-- Unknown or missing priority names fall back to Action, the old hard-coded behaviour.
local function priorityFromName(name): Enum.AnimationPriority
	return PRIORITIES[name] or Enum.AnimationPriority.Action
end

-- Seven numbers per frame: position x y z, then the rotation quaternion x y z w.
local function poseCFrame(track: { number }, frame: number): CFrame
	local offset = (frame - 1) * 7
	return CFrame.new(
		track[offset + 1], track[offset + 2], track[offset + 3],
		track[offset + 4], track[offset + 5], track[offset + 6], track[offset + 7]
	)
end

local function buildSequence(data): KeyframeSequence
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = data.name
	sequence.Loop = data.loop == true
	sequence.Priority = priorityFromName(data.priority)

	for frame = 1, data.frameCount do
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = (frame - 1) / data.fps

		local root = Instance.new("Pose")
		root.Name = ROOT_PART
		root.Weight = 0
		root.Parent = keyframe

		local poseByPart = { [ROOT_PART] = root }
		for _, joint in data.joints do
			local pose = Instance.new("Pose")
			pose.Name = joint.part
			pose.CFrame = poseCFrame(data.tracks[joint.part], frame)
			pose.Parent = poseByPart[joint.parent]
			poseByPart[joint.part] = pose
		end
		keyframe.Parent = sequence
	end
	return sequence
end

local function registeredId(data): string
	local entry = registeredByData[data]
	if not entry then
		local sequence = buildSequence(data)
		entry = { sequence = sequence, id = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence) }
		registeredByData[data] = entry
	end
	return entry.id
end

-- Pauses the track just before its end so the final pose stays. Stopping or destroying the track
-- still releases it.
local function holdLastPose(track: AnimationTrack)
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if not track.IsPlaying then
			connection:Disconnect()
			return
		end
		local length = track.Length
		if length > 0 and track.TimePosition >= length - HOLD_MARGIN then
			track:AdjustSpeed(0)
			track.TimePosition = length - HOLD_MARGIN
			connection:Disconnect()
		end
	end)
end

-- Plays an animation by asset id with explicit looped/priority/fade (used by the
-- character animator when a set has uploaded Animation assets). holdLastPose only
-- applies to non-looping tracks, matching the baked-data path.
function HomeAnimation.playAsset(rig: Model, assetId: string, looped: boolean?, priority: Enum.AnimationPriority?, fade: number?): AnimationTrack?
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local ok, trackOrError = pcall(function()
		local animation = Instance.new("Animation")
		animation.AnimationId = assetId
		local track = animator:LoadAnimation(animation)
		track.Priority = priority or Enum.AnimationPriority.Action
		track.Looped = looped == true
		track:Play(fade or FADE_IN)
		if not track.Looped then
			holdLastPose(track)
		end
		return track
	end)
	if not ok then
		warn("HomeAnimation could not play " .. assetId .. ": " .. tostring(trackOrError))
		return nil
	end
	return trackOrError
end

-- Returns the playing track, or nil when the rig has no Humanoid or the animation cannot be loaded.
-- ref is an rbxassetid:// string for an uploaded Animation, or baked data.
-- Baked data may carry loop/priority (see buildSequence); a plain string keeps the
-- showcase behaviour: non-looping, Action priority, held last pose. fade defaults to FADE_IN.
function HomeAnimation.play(rig: Model, ref, fade: number?): AnimationTrack?
	if type(ref) == "string" then
		return HomeAnimation.playAsset(rig, ref, false, Enum.AnimationPriority.Action, fade)
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local ok, trackOrError = pcall(function()
		local animation = Instance.new("Animation")
		animation.AnimationId = registeredId(ref)
		local track = animator:LoadAnimation(animation)
		track.Looped = ref.loop == true
		track:Play(fade or FADE_IN)
		if not track.Looped then
			holdLastPose(track)
		end
		return track
	end)
	if not ok then
		warn("HomeAnimation could not play " .. ref.name .. ": " .. tostring(trackOrError))
		return nil
	end
	return trackOrError
end

return HomeAnimation
