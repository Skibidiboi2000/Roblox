-- Gamepass ownership for locked characters. Owned passes are also published as player
-- attributes named Pass_<id> so the client can show locks without asking the server.

local MarketplaceService = game:GetService("MarketplaceService")

local Entitlements = {}

local ownedByPlayer = {} -- [Player] = { [gamepassId] = true }

function Entitlements.grant(player: Player, gamepassId: number)
	local owned = ownedByPlayer[player]
	if not owned then
		owned = {}
		ownedByPlayer[player] = owned
	end
	owned[gamepassId] = true
	player:SetAttribute("Pass_" .. gamepassId, true)
end

-- Yields on the first check for a pass. A failed lookup counts as not owned.
function Entitlements.owns(player: Player, gamepassId: number): boolean
	local owned = ownedByPlayer[player]
	if owned and owned[gamepassId] then
		return true
	end
	local ok, ownsPass = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, gamepassId)
	if ok and ownsPass then
		Entitlements.grant(player, gamepassId)
		return true
	end
	return false
end

function Entitlements.publish(player: Player, catalog)
	for _, character in catalog.characters do
		if character.gamepassId then
			Entitlements.owns(player, character.gamepassId)
		end
	end
end

function Entitlements.forget(player: Player)
	ownedByPlayer[player] = nil
end

return Entitlements
