-- Clones a place-only rigged template from ReplicatedStorage and prepares it
-- as a player's live in-game character. The template itself is never mutated:
-- every player gets a fresh clone with live-play collision/physics flags.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Template root sits this far above the soles (template pivot y 102.683, soles 100).
local ROOT_TO_SOLE = 2.683
local SPAWN_LIFT = 0.15

local COLLIDING = {
	HumanoidRootPart = true,
	UpperTorso = true,
	LowerTorso = true, -- invisible collider, LowerTorsoCover is the visible skin over it
	Head = true,
}

-- Accessories: never collide, never weigh the rig down.
local MASSLESS = {
	TG_Hair = true,
	SM_BadmintonRacket = true,
	LowerTorsoCover = true,
}

local templatesByName = {}

local CharacterRigs = {}

local function getTemplate(name: string): Model?
	local cached = templatesByName[name]
	if cached and cached.Parent == ReplicatedStorage then
		return cached
	end
	local template = ReplicatedStorage:FindFirstChild(name)
	if not template or not template:IsA("Model") then
		return nil
	end
	templatesByName[name] = template
	return template
end

local function arenaSpawn(): BasePart?
	local map = workspace:FindFirstChild("BattleGroundMap")
	local spawn = map and map:FindFirstChild("ArenaSpawn")
	if spawn and spawn:IsA("BasePart") then
		return spawn
	end
	return nil
end

-- Live-play parity with a stock R15 avatar, on the clone only.
local function prepare(model: Model, characterId: string)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.CanCollide = COLLIDING[descendant.Name] == true
			if MASSLESS[descendant.Name] then
				descendant.Massless = true
			end
		end
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutomaticScalingEnabled = false
		humanoid.RigType = Enum.HumanoidRigType.R15
		humanoid.HipHeight = 1.683
		humanoid.WalkSpeed = 16
		humanoid.JumpPower = 50
		humanoid.UseJumpPower = true
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	end

	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		model.PrimaryPart = root
	end
	model:SetAttribute("characterId", characterId)
end

function CharacterRigs.isCustomRig(model)
	return model ~= nil and model:GetAttribute("characterId") ~= nil
end

-- Spawns the rig named by characterDef.characterModelName at ArenaSpawn as the
-- player's Character. Returns the model, or nil (template/spawn missing) so the
-- caller can fall back to the default avatar. Never yields.
function CharacterRigs.assign(player: Player, characterDef): Model?
	local template = getTemplate(characterDef.characterModelName)
	if not template then
		warn("CharacterRigs: template " .. tostring(characterDef.characterModelName) .. " missing in ReplicatedStorage")
		return nil
	end
	local spawn = arenaSpawn()
	if not spawn then
		warn("CharacterRigs: BattleGroundMap.ArenaSpawn missing, cannot spawn " .. player.Name)
		return nil
	end

	local oldCharacter = player.Character
	local model = template:Clone()
	model.Name = player.Name
	prepare(model, characterDef.id)
	-- Identity rotation in the template, so this keeps the soles parallel to the spawn.
	model:PivotTo(spawn.CFrame * CFrame.new(0, ROOT_TO_SOLE + SPAWN_LIFT, 0))
	model.Parent = workspace
	player.Character = model
	if oldCharacter and oldCharacter ~= model then
		oldCharacter:Destroy()
	end
	return model
end

return CharacterRigs
