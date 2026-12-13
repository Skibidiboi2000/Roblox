-- Left panel: favorite star (one favorite at a time) and mute toggle.

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local OptionsPanel = {}
OptionsPanel.__index = OptionsPanel

function OptionsPanel.new(parent: Instance, handlers)
	local self = setmetatable({}, OptionsPanel)

	local panel = Widgets.panel("OptionsPanel", UDim2.new(0, 160, 0, 0), UDim2.new(0, 40, 0.5, 0), parent)
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.AutomaticSize = Enum.AutomaticSize.Y

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	local header = Widgets.label("Header", "Options", 22, UDim2.new(1, 0, 0, 26), panel)
	header.LayoutOrder = 1
	Widgets.line(panel).LayoutOrder = 2

	local favoriteBlock = Instance.new("Frame")
	favoriteBlock.Name = "FavoriteBlock"
	favoriteBlock.Size = UDim2.new(1, 0, 0, 84)
	favoriteBlock.BackgroundTransparency = 1
	favoriteBlock.LayoutOrder = 3
	favoriteBlock.Parent = panel

	-- Source Sans carries the star glyph, the pixel font may not.
	self.star = Widgets.label("Star", "★", 24, UDim2.new(1, 0, 0, 24), favoriteBlock)
	self.star.Font = Enum.Font.SourceSansBold

	self.favoriteButton = Widgets.textButton("Favorite", "Favorite Selected", 20, UDim2.new(1, 0, 0, 40), favoriteBlock)
	self.favoriteButton.Position = UDim2.new(0, 0, 0, 26)
	self.favoriteButton.TextWrapped = true

	local hint = Widgets.label("Hint", "(One at a time)", 12, UDim2.new(1, 0, 0, 14), favoriteBlock)
	hint.Position = UDim2.new(0, 0, 0, 70)
	hint.TextColor3 = Theme.mutedText

	Widgets.line(panel).LayoutOrder = 4

	self.muteButton = Widgets.textButton("Mute", "Mute-Off", 20, UDim2.new(1, 0, 0, 32), panel)
	self.muteButton.LayoutOrder = 5

	Widgets.line(panel).LayoutOrder = 6

	Widgets.onClick(self.favoriteButton, handlers, "onFavorite")
	Widgets.onClick(self.muteButton, handlers, "onMute")

	self:setFavorite(false)
	return self
end

-- on = the selected character is the current favorite
function OptionsPanel:setFavorite(on: boolean)
	self.star.TextColor3 = if on then Theme.star else Theme.mutedText
end

function OptionsPanel:setMute(on: boolean)
	self.muteButton.Text = if on then "Mute-On" else "Mute-Off"
end

return OptionsPanel
