-- Drives locomotion clips on custom-rig characters (models carrying a
-- characterId attribute with an entry in CharacterAnimationSets).
--
-- Two delivery modes, decided per set by CharacterAnimationSets.usesAssets:
--   * every clip has an assetId -> only the owning client animates its own
--     character; the Animator replicates the tracks to everyone else.
--   * otherwise -> every client plays the baked clips locally on every
--     matching rig in Workspace (own and others'), deriving state from
--     replicated velocity/FloorMaterial, because locally registered
--     KeyframeSequences never replicate.
--
-- Sprint is an Input Action System Bool action (LeftShift / gamepad ButtonL3,
-- hold to sprint): WalkSpeed 16 <-> 24 on the local character, only after
-- enteredBattleGround and only for rigs that have an animation set.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HomeAnimation = require(script.Parent:WaitForChild("HomeAnimation"))

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Shared")
local animationSets = require(shared:WaitForChild("CharacterAnimationSets"))
local animationsFolder = shared:WaitForChild("animations")

local FADE = 0.18
local RUN_THRESHOLD = 20 -- planar studs/s above which the run clip plays
local MOVE_THRESHOLD = 1 -- planar studs/s below which the character is standing
local NORMAL_SPEED = 16
local SPRINT_SPEED = 24
local JUMP_LOAD_TIMEOUT = 0.5 -- seconds a not-yet-loaded jump asset may hold before the fall loop takes over

-- Clip intent by state: looped/priority for uploaded assets mirror the baked
-- header fields (idle/run/walk/fall loop, jump is a one-shot).
local CLIP_LOOP = { idle = true, walk = true, run = true, jump = false, fall = true }
local CLIP_PRIORITY = {
	idle = Enum.AnimationPriority.Idle,
	walk = Enum.AnimationPriority.Movement,
	run = Enum.AnimationPriority.Movement,
	jump = Enum.AnimationPriority.Movement,
	fall = Enum.AnimationPriority.Movement,
}

local CharacterAnimator = {}

local controllers = {} -- [Model] = controller
local bakedByModule = {} -- [moduleName] = data or false (load failed, warned once)
local sprintHeld = false
local started = false

local function loadBaked(moduleName: string)
	local cached = bakedByModule[moduleName]
	if cached ~= nil then
		return if cached then cached else nil
	end
	local module = animationsFolder:FindFirstChild(moduleName)
	if not module then
		warn("CharacterAnimator: baked animation module missing: " .. moduleName)
		bakedByModule[moduleName] = false
		return nil
	end
	local ok, data = pcall(require, module)
	if not ok or type(data) ~= "table" then
		warn("CharacterAnimator: could not load baked animation " .. moduleName .. ": " .. tostring(data))
		bakedByModule[moduleName] = false
		return nil
	end
	bakedByModule[moduleName] = data
	return data
end

local function stopTrack(controller)
	local track = controller.track
	if track then
		controller.track = nil
		pcall(function()
			track:Stop(FADE)
			track:Destroy()
		end)
	end
end

local function playClip(controller, step: string)
	local clip = controller.set[step]
	if not clip then
		return nil, nil
	end
	if controller.usesAssets then
		if not clip.assetId then
			return nil, nil
		end
		-- The baked module still supplies referenceSpeed for speed matching.
		local track = HomeAnimation.playAsset(controller.model, clip.assetId, CLIP_LOOP[step], CLIP_PRIORITY[step], FADE)
		return track, loadBaked(clip.module)
	else
		local data = loadBaked(clip.module)
		if not data then
			return nil, nil
		end
		return HomeAnimation.play(controller.model, data, FADE), data
	end
end

-- Speed-matching for looping ground clips; a no-op for asset clips (no data).
local function matchSpeed(controller, data, planarSpeed: number)
	local track = controller.track
	if not track or not track.IsPlaying or not data then
		return
	end
	local reference = data.referenceSpeed
	if type(reference) ~= "number" or reference <= 0 then
		return
	end
	local ratio = math.clamp(planarSpeed / reference, 0.5, 2)
	if math.abs((controller.speedRatio or 1) - ratio) > 0.01 then
		controller.speedRatio = ratio
		track:AdjustSpeed(ratio)
	end
end

local function transition(controller, step: string, planarSpeed: number)
	if step == controller.step and (controller.track and controller.track.IsPlaying or controller.track == nil) then
		-- Already in this state (track may be nil when the clip failed to load);
		-- never re-play the clip that is already active.
		matchSpeed(controller, controller.data, planarSpeed)
		return
	end
	stopTrack(controller)
	controller.step = step
	controller.stepStarted = os.clock()
	controller.data = nil
	controller.speedRatio = nil
	if step == "jump" then
		controller.jumpFinished = false
	end
	local track, data = playClip(controller, step)
	controller.track = track
	controller.data = data
	if track then
		matchSpeed(controller, data, planarSpeed)
	end
end

local function update(controller)
	if controller.destroyed then
		return
	end
	local humanoid = controller.humanoid
	local root = controller.root
	if not humanoid or not root or not controller.model.Parent then
		return
	end
	-- player.Character may be assigned after the rig was first seen in Workspace.
	controller.own = controller.model == player.Character

	if humanoid.Health <= 0 or humanoid:GetState() == Enum.HumanoidStateType.Dead then
		if controller.step ~= nil then
			stopTrack(controller)
			controller.step = nil
			controller.data = nil
		end
		return
	end

	local velocity = root.AssemblyLinearVelocity
	local planarSpeed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air

	-- A non-owned Humanoid's state does not replicate reliably, so others are
	-- judged from replicated velocity/FloorMaterial alone.
	local airborne = not grounded
	if controller.own then
		local state = controller.humanoidState
		if state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall then
			airborne = true
		elseif state == Enum.HumanoidStateType.Landed then
			airborne = not grounded
		end
	end

	if airborne then
		if not controller.wasAirborne then
			controller.wasAirborne = true
			controller.jumpFinished = false
			transition(controller, "jump", planarSpeed)
			return
		end
		-- Leave the one-shot jump for the looping fall once it ends. HomeAnimation
		-- holds the last pose near the end (speed 0, still "playing"), so watch
		-- TimePosition as well as IsPlaying.
		local track = controller.track
		if controller.step == "jump" then
			local finished = true
			if track and track.IsPlaying then
				if track.Length > 0 then
					finished = track.TimePosition >= track.Length - 0.06
				else
					-- Length is 0 until an asset has loaded; give it a moment before
					-- skipping straight to the fall loop.
					finished = os.clock() - (controller.stepStarted or 0) > JUMP_LOAD_TIMEOUT
				end
			end
			if finished then
				controller.jumpFinished = true
				transition(controller, "fall", planarSpeed)
			end
		elseif controller.step ~= "fall" then
			transition(controller, "fall", planarSpeed)
		end
		return
	end

	controller.wasAirborne = false
	controller.jumpFinished = false

	local moving = planarSpeed > MOVE_THRESHOLD
	if controller.own and humanoid.MoveDirection.Magnitude > 0.1 and planarSpeed > 0.5 then
		moving = true
	end

	if not moving then
		transition(controller, "idle", planarSpeed)
	elseif planarSpeed > RUN_THRESHOLD then
		transition(controller, "run", planarSpeed)
	else
		transition(controller, "walk", planarSpeed)
	end
end

local function destroyController(controller)
	if controller.destroyed then
		return
	end
	controller.destroyed = true
	stopTrack(controller)
	for _, connection in controller.connections do
		connection:Disconnect()
	end
	table.clear(controller.connections)
	controllers[controller.model] = nil
end

local function trackModel(model: Model)
	if controllers[model] or not model:IsA("Model") then
		return
	end
	local characterId = model:GetAttribute("characterId")
	if type(characterId) ~= "string" then
		return
	end
	local set = animationSets[characterId]
	if type(set) ~= "table" then
		return
	end
	local usesAssets = animationSets.usesAssets(set)
	local own = model == player.Character
	-- Asset mode: only the owning client drives its own rig (the server parents
	-- the rig before assigning player.Character, so re-check on that signal).
	if usesAssets and not own then
		return
	end

	local controller = {
		model = model,
		set = set,
		usesAssets = usesAssets,
		own = own,
		root = nil,
		humanoid = nil,
		humanoidState = nil,
		track = nil,
		data = nil,
		step = nil,
		wasAirborne = false,
		jumpFinished = false,
		destroyed = false,
		connections = {},
	}
	controllers[model] = controller

	table.insert(controller.connections, model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			destroyController(controller)
		end
	end))
	table.insert(controller.connections, model.Destroying:Connect(function()
		destroyController(controller)
	end))

	task.spawn(function()
		local root = model:FindFirstChild("HumanoidRootPart") or model:WaitForChild("HumanoidRootPart", 5)
		local humanoid = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
		if controller.destroyed or not root or not humanoid then
			return
		end
		controller.root = root
		controller.humanoid = humanoid
		controller.humanoidState = humanoid:GetState()
		-- StateChanged only matters for the local character (see update()).
		table.insert(controller.connections, humanoid.StateChanged:Connect(function(_, state)
			controller.humanoidState = state
		end))
		update(controller)
	end)
end

-- Downloads every asset clip of a set up front. Without this each clip plays at
-- weight 0 for about half a second the first time it is used.
local preloadedSets = {} -- [set] = true
local function preloadAssets(set)
	if preloadedSets[set] then
		return
	end
	preloadedSets[set] = true
	local animations = {}
	for _, clip in set do
		if type(clip) == "table" and clip.assetId then
			local animation = Instance.new("Animation")
			animation.AnimationId = clip.assetId
			table.insert(animations, animation)
		end
	end
	task.spawn(function()
		local ok, err = pcall(ContentProvider.PreloadAsync, ContentProvider, animations)
		if not ok then
			warn("CharacterAnimator: could not preload animations: " .. tostring(err))
		end
	end)
end

local function scanWorkspace()
	for _, child in workspace:GetChildren() do
		trackModel(child)
	end
end

-- Sprint speed for the local humanoid, gated on enteredBattleGround and on
-- the character having an animation set.
local function applySprint()
	if player:GetAttribute("enteredBattleGround") ~= true then
		return
	end
	local character = player.Character
	if not character or type(character:GetAttribute("characterId")) ~= "string" then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.WalkSpeed = if sprintHeld then SPRINT_SPEED else NORMAL_SPEED
	end
end

local function setupSprint()
	-- IAS runtime tree under the LocalPlayer (a live location, so it registers).
	-- Building it in code keeps this Rojo-only project free of Studio-authored
	-- instances; the same tree could later move to ReplicatedStorage.Inputs.
	local context = Instance.new("InputContext")
	context.Name = "CharacterContext"
	context.Priority = 1000
	context.Parent = player

	local sprintAction = Instance.new("InputAction")
	sprintAction.Name = "Sprint"
	sprintAction.Type = Enum.InputActionType.Bool
	sprintAction.Parent = context

	local keyboardBinding = Instance.new("InputBinding")
	keyboardBinding.Name = "Keyboard"
	keyboardBinding.KeyCode = Enum.KeyCode.LeftShift
	keyboardBinding.Parent = sprintAction

	local gamepadBinding = Instance.new("InputBinding")
	gamepadBinding.Name = "Gamepad"
	gamepadBinding.KeyCode = Enum.KeyCode.ButtonL3
	gamepadBinding.Parent = sprintAction

	sprintAction.Pressed:Connect(function()
		sprintHeld = true
		applySprint()
	end)
	sprintAction.Released:Connect(function()
		sprintHeld = false
		applySprint()
	end)
end

function CharacterAnimator.start()
	if started then
		return
	end
	started = true

	setupSprint()
	-- Start downloading asset clips while the player is still on the selection screen.
	for key, set in animationSets do
		if type(key) == "string" and type(set) == "table" and animationSets.usesAssets(set) then
			preloadAssets(set)
		end
	end

	workspace.ChildAdded:Connect(trackModel)
	workspace.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("Model") then
			trackModel(descendant)
		end
	end)
	workspace.ChildRemoved:Connect(function(child)
		local controller = controllers[child]
		if controller then
			destroyController(controller)
		end
	end)

	-- player.Character may change after the rig is parented (asset mode) or
	-- without CharacterAdded firing, so watch the property too.
	player.CharacterAdded:Connect(function(character)
		trackModel(character)
		task.spawn(applySprint)
	end)
	player:GetPropertyChangedSignal("Character"):Connect(function()
		local character = player.Character
		if character then
			trackModel(character)
		end
		task.spawn(applySprint)
	end)
	player:GetAttributeChangedSignal("enteredBattleGround"):Connect(applySprint)

	RunService.Heartbeat:Connect(function()
		for _, controller in controllers do
			update(controller)
		end
	end)

	scanWorkspace()
	if player.Character then
		trackModel(player.Character)
	end
end

return CharacterAnimator
