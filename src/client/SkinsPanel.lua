-- Right panel: list of skins for the selected character.

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local SkinsPanel = {}
SkinsPanel.__index = SkinsPanel

local SELECTED_ROW_COLOR = Color3.fromRGB(30, 70, 75)

function SkinsPanel.new(parent: Instance, handlers)
	local self = setmetatable({}, SkinsPanel)
	self.handlers = handlers
	self.rows = {} -- [skinName] = TextButton
	self.lastSkins = nil

	local panel = Widgets.panel("SkinsPanel", UDim2.new(0, 170, 0, 290), UDim2.new(1, -40, 0.5, 0), parent)
	panel.AnchorPoint = Vector2.new(1, 0.5)

	local header = Widgets.label("Header", "Skins", 22, UDim2.new(1, -16, 0, 26), panel)
	header.Position = UDim2.new(0, 8, 0, 8)

	local underline = Widgets.line(panel)
	underline.Size = UDim2.new(1, -16, 0, 2)
	underline.Position = UDim2.new(0, 8, 0, 38)

	self.list = Instance.new("ScrollingFrame")
	self.list.Name = "SkinList"
	self.list.Size = UDim2.new(1, -16, 1, -56)
	self.list.Position = UDim2.new(0, 8, 0, 48)
	self.list.BackgroundTransparency = 1
	self.list.BorderSizePixel = 0
	self.list.ScrollBarThickness = 4
	self.list.CanvasSize = UDim2.new(0, 0, 0, 0)
	self.list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	self.list.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = self.list

	return self
end

function SkinsPanel:setSkins(skins)
	if self.lastSkins == skins then
		return
	end
	self.lastSkins = skins
	for _, row in self.rows do
		row:Destroy()
	end
	self.rows = {}
	for i, skin in skins do
		local row = Widgets.textButton("Skin_" .. skin.name, skin.name, 18, UDim2.new(1, -8, 0, 30), self.list)
		row.LayoutOrder = i
		row.BackgroundColor3 = SELECTED_ROW_COLOR
		Widgets.onClick(row, self.handlers, "onSkin", skin.name)
		self.rows[skin.name] = row
	end
end

function SkinsPanel:setSelectedSkin(name: string?)
	for rowName, row in self.rows do
		local isSelected = rowName == name
		row.BackgroundTransparency = if isSelected then 0.5 else 1
		row.TextColor3 = if isSelected then Theme.cyan else Theme.text
	end
end

return SkinsPanel
