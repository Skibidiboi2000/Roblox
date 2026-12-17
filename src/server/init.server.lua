local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))
local Entitlements = require(script:WaitForChild("Entitlements"))
local CharacterRigs = require(script:WaitForChild("CharacterRigs"))

local remote = Instance.new("RemoteEvent")
remote.Name = "ConfirmSelection"
remote.Parent = ReplicatedStorage

-- Players whose custom rig is being swapped in right now; the CharacterAdded
-- fired by the assignment itself must not start a second swap.
local swappingRig = setmetatable({}, { __mode = "k" })

local function findCharacter(characterId: string)
	for _, c in catalog.characters do
		if c.id == characterId then
			return c
		end
	end
	return nil
end

-- After a confirmed pick the player leaves the selection showcase and
-- spawns on the battleground arena (Workspace.BattleGroundMap.ArenaSpawn).
local function teleportToBattleGround(player: Player): boolean
	local map = workspace:FindFirstChild("BattleGroundMap")
	local spawn = map and map:FindFirstChild("ArenaSpawn")
	if not spawn then
		warn("ConfirmSelection: BattleGroundMap.ArenaSpawn missing, not teleporting " .. player.Name)
		return false
	end
	local character = player.Character
	if not character then
		character = player.CharacterAdded:Wait()
	end
	local rootPart = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
	if not rootPart then
		warn("ConfirmSelection: " .. player.Name .. " has no HumanoidRootPart, not teleporting")
		return false
	end
	rootPart.CFrame = spawn.CFrame * CFrame.new(0, 3.5, 0)
	rootPart.AssemblyLinearVelocity = Vector3.zero
	return true
end

-- The engine spawns the default avatar on respawn. A player who entered the
-- battleground with a custom-rig character gets a fresh rig instead. No-ops
-- for our own rig (it carries the characterId attribute), while a swap is in
-- flight, and once the player is leaving.
local function replaceEngineCharacter(player: Player, character: Model)
	if swappingRig[player] then
		return
	end
	if not player:GetAttribute("enteredBattleGround") then
		return
	end
	if CharacterRigs.isCustomRig(character) then
		return
	end
	local chosenId = player:GetAttribute("chosenCharacter")
	local found = if type(chosenId) == "string" then findCharacter(chosenId) else nil
	if not found or not found.characterModelName then
		return
	end
	if player.Parent ~= Players then
		return
	end
	swappingRig[player] = true
	local ok, model = pcall(CharacterRigs.assign, player, found)
	swappingRig[player] = nil
	if not ok or not model then
		warn("CharacterRigs respawn failed for " .. player.Name .. ", leaving the default avatar")
		return
	end
	if player.Parent ~= Players and model.Parent ~= nil then
		model:Destroy()
	end
end

remote.OnServerEvent:Connect(function(player, charId, skinName)
	if typeof(charId) ~= "string" or typeof(skinName) ~= "string" then
		return
	end
	-- One-way door: a replayed Confirm must never teleport the player again.
	if player:GetAttribute("enteredBattleGround") then
		return
	end
	local found = findCharacter(charId)
	if not found or not catalog.findSkin(found, skinName) then
		return
	end
	if found.gamepassId and not Entitlements.owns(player, found.gamepassId) then
		return
	end
	player:SetAttribute("chosenCharacter", charId)
	player:SetAttribute("chosenSkin", skinName)
	print(player.Name .. " chose " .. found.name .. " (" .. skinName .. ")")
	-- A character with its own rig spawns as that rig; if it cannot be built
	-- the player still gets into the battleground as the default avatar.
	local spawnedRig = nil
	if found.characterModelName then
		local ok, model = pcall(CharacterRigs.assign, player, found)
		if ok then
			spawnedRig = model
		else
			warn("ConfirmSelection: custom rig spawn failed for " .. player.Name .. ": " .. tostring(model))
		end
	end
	if spawnedRig then
		-- The client watches this attribute to unhide the character, unlock
		-- the camera and tear down the showcase (ScreenSetup.exitShowcase).
		player:SetAttribute("enteredBattleGround", true)
	elseif teleportToBattleGround(player) then
		player:SetAttribute("enteredBattleGround", true)
	end
end)

local function onPlayerAdded(player: Player)
	Entitlements.publish(player, catalog)
	player.CharacterAdded:Connect(function(character)
		replaceEngineCharacter(player, character)
	end)
	-- A rig may already be in place if CharacterAdded fired before this ran.
	if player.Character then
		task.spawn(replaceEngineCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	swappingRig[player] = nil
	Entitlements.forget(player)
end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamepassId, wasPurchased)
	if wasPurchased then
		Entitlements.grant(player, gamepassId)
	end
end)
