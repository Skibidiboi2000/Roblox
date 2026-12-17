-- Carousel pictures that ship inside the game as pixel data (src/shared/portraits) instead of an
-- uploaded image. Each one is decoded once into an EditableImage that an ImageLabel can show.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Shared")
local PortraitCodec = require(shared:WaitForChild("PortraitCodec"))

local PortraitImages = {}

local contentByName = {}

-- Returns the picture to assign to ImageLabel.ImageContent, or nil when it cannot be built.
function PortraitImages.load(name: string): Content?
	local cached = contentByName[name]
	if cached then
		return cached
	end
	local ok, contentOrError = pcall(function()
		local data = require(shared:WaitForChild("portraits"):WaitForChild(name))
		local size = Vector2.new(data.width, data.height)
		local image = AssetService:CreateEditableImage({ Size = size })
		image:WritePixelsBuffer(Vector2.zero, size, PortraitCodec.decodeToRgba(data.rgb, data.width, data.height))
		return Content.fromObject(image)
	end)
	if not ok then
		warn("PortraitImages could not build " .. name .. ": " .. tostring(contentOrError))
		return nil
	end
	contentByName[name] = contentOrError
	return contentOrError
end

return PortraitImages
