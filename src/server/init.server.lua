local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))
local Entitlements = require(script:WaitForChild("Entitlements"))

local remote = Instance.new("RemoteEvent")
remote.Name = "ConfirmSelection"
remote.Parent = ReplicatedStorage

local function findCharacter(characterId: string)
	for _, c in catalog.characters do
		if c.id == characterId then
			return c
		end
	end
	return nil
end

remote.OnServerEvent:Connect(function(player, charId, skinName)
	if typeof(charId) ~= "string" or typeof(skinName) ~= "string" then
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
end)

local function onPlayerAdded(player: Player)
	Entitlements.publish(player, catalog)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(Entitlements.forget)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamepassId, wasPurchased)
	if wasPurchased then
		Entitlements.grant(player, gamepassId)
	end
end)
