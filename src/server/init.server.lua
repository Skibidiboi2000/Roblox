local ReplicatedStorage = game:GetService("ReplicatedStorage")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))

local remote = Instance.new("RemoteEvent")
remote.Name = "ConfirmSelection"
remote.Parent = ReplicatedStorage

remote.OnServerEvent:Connect(function(player, charId, skinName)
	if typeof(charId) ~= "string" or typeof(skinName) ~= "string" then
		return
	end
	local found
	for _, c in catalog.characters do
		if c.id == charId then
			found = c
			break
		end
	end
	if not found then
		return
	end
	local skinOk = false
	for _, s in found.skins do
		if s.name == skinName then
			skinOk = true
			break
		end
	end
	if not skinOk then
		return
	end
	player:SetAttribute("chosenCharacter", charId)
	player:SetAttribute("chosenSkin", skinName)
	print(player.Name .. " chose " .. found.name .. " (" .. skinName .. ")")
end)