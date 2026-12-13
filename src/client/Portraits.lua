-- Roblox avatar headshots for the carousel. Only successful loads are cached.

local Players = game:GetService("Players")

local Portraits = {}

local contentByUserId = {}

-- Yields. Returns an image content string, or nil when the headshot is not available.
function Portraits.load(userId: number): string?
	local cached = contentByUserId[userId]
	if cached then
		return cached
	end
	local ok, content, isReady = pcall(
		Players.GetUserThumbnailAsync,
		Players,
		userId,
		Enum.ThumbnailType.HeadShot,
		Enum.ThumbnailSize.Size100x100
	)
	if ok and isReady then
		contentByUserId[userId] = content
		return content
	end
	return nil
end

return Portraits
