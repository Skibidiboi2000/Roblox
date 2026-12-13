-- View layer for the selection screen. No state ownership: the controller
-- assigns callbacks on self.handlers and pushes state via setters.

local Players = game:GetService("Players")

local SelectionUI = {}
SelectionUI.__index = SelectionUI

local function makeButton(name: string, text: string, size: UDim2, pos: UDim2, parent: Instance): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = text
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	b.BackgroundTransparency = 0.15
	b.TextColor3 = Color3.fromRGB(235, 240, 245)
	b.Font = Enum.Font.Code
	b.TextScaled = true
	b.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	return b
end

local function makeHeader(text: string, parent: Instance): TextLabel
	local h = Instance.new("TextLabel")
	h.Name = "Header"
	h.Text = text
	h.Font = Enum.Font.Code
	h.TextColor3 = Color3.fromRGB(235, 240, 245)
	h.TextScaled = true
	h.Size = UDim2.new(1, -16, 0, 30)
	h.Position = UDim2.new(0, 8, 0, 6)
	h.BackgroundTransparency = 1
	h.Parent = parent
	return h
end

function SelectionUI.new()
	local self = setmetatable({}, SelectionUI)
	self.handlers = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "CharacterSelectGui"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.root = gui

	self:_buildTopBar()
	self:_buildSidePanels()
	return self
end

function SelectionUI:_buildTopBar()
	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.Size = UDim2.new(0, 620, 0, 48)
	bar.Position = UDim2.new(0.5, -310, 0, 24)
	bar.BackgroundTransparency = 1
	bar.Parent = self.root

	local prev = makeButton("Prev", "<<", UDim2.new(0, 70, 0, 48), UDim2.new(0, 0, 0, 0), bar)
	local next = makeButton("Next", ">>", UDim2.new(0, 70, 0, 48), UDim2.new(1, -70, 0, 0), bar)
	self.confirmButton = makeButton("Confirm", "Confirm Selection", UDim2.new(0, 380, 0, 48), UDim2.new(0.5, -190, 0, 0), bar)

	prev.MouseButton1Click:Connect(function()
		if self.handlers.onPrev then self.handlers.onPrev() end
	end)
	next.MouseButton1Click:Connect(function()
		if self.handlers.onNext then self.handlers.onNext() end
	end)
	self.confirmButton.MouseButton1Click:Connect(function()
		if self.handlers.onConfirm then self.handlers.onConfirm() end
	end)
end

function SelectionUI:_buildSidePanels()
	local left = Instance.new("Frame")
	left.Name = "OptionsPanel"
	left.Size = UDim2.new(0, 200, 0, 150)
	left.Position = UDim2.new(0, 24, 0.5, -75)
	left.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
	left.BackgroundTransparency = 0.25
	left.Parent = self.root
	Instance.new("UICorner").Parent = left
	makeHeader("Options", left)

	self.favoriteButton = makeButton("Favorite", "Favorite: Off", UDim2.new(1, -16, 0, 40), UDim2.new(0, 8, 0, 42), left)
	self.muteButton = makeButton("Mute", "Mute: Off", UDim2.new(1, -16, 0, 40), UDim2.new(0, 8, 0, 90), left)

	self.favoriteButton.MouseButton1Click:Connect(function()
		if self.handlers.onFavorite then self.handlers.onFavorite() end
	end)
	self.muteButton.MouseButton1Click:Connect(function()
		if self.handlers.onMute then self.handlers.onMute() end
	end)

	local right = Instance.new("Frame")
	right.Name = "SkinsPanel"
	right.Size = UDim2.new(0, 260, 0, 300)
	right.Position = UDim2.new(1, -284, 0.5, -150)
	right.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
	right.BackgroundTransparency = 0.25
	right.Parent = self.root
	Instance.new("UICorner").Parent = right
	makeHeader("Skins", right)

	self.skinGridBox = Instance.new("Frame")
	self.skinGridBox.Name = "SkinsGrid"
	self.skinGridBox.Size = UDim2.new(1, -16, 1, -52)
	self.skinGridBox.Position = UDim2.new(0, 8, 0, 44)
	self.skinGridBox.BackgroundTransparency = 1
	self.skinGridBox.Parent = right

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -4, 0, 44)
	grid.CellPadding = UDim2.new(0, 8, 0, 8)
	grid.Parent = self.skinGridBox
end

function SelectionUI:setSkins(skins: { any })
	for _, b in self.skinGridBox:GetChildren() do
		if b:IsA("TextButton") then
			b:Destroy()
		end
	end
	self.skinButtons = {}
	self.selectedSkin = nil
	for i, s in skins do
		local b = makeButton("Skin_" .. s.name, s.name, UDim2.new(0.5, -4, 0, 44), UDim2.new(0, 0, 0, 0), self.skinGridBox)
		b.LayoutOrder = i
		self.skinButtons[s.name] = b
		b.MouseButton1Click:Connect(function()
			self:setSelectedSkin(s.name)
			if self.handlers.onSkin then self.handlers.onSkin(s.name) end
		end)
	end
end

function SelectionUI:setSelectedSkin(name: string)
	self.selectedSkin = name
	for n, b in self.skinButtons do
		b.BackgroundColor3 = (n == name) and Color3.fromRGB(60, 90, 120) or Color3.fromRGB(18, 22, 28)
	end
end

function SelectionUI:setMute(on: boolean)
	self.muteButton.Text = on and "Mute: On" or "Mute: Off"
end

function SelectionUI:setFavorite(on: boolean)
	self.favoriteButton.Text = on and "Favorite: On" or "Favorite: Off"
end

-- Temporary no-op until Task 5 adds the carousel.
function SelectionUI:setSelected() end

return SelectionUI