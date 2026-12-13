-- View layer for the selection screen. No state ownership: the controller
-- assigns callbacks on self.handlers and pushes state via setters.

local Players = game:GetService("Players")

local SelectionUI = {}
SelectionUI.__index = SelectionUI

local CELL = 96 -- portrait size in px
local GAP = 12  -- spacing between cells
local COLS = 8  -- cells per row; 12 characters => two rows like the reference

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

function SelectionUI.new(catalog: { any })
	local self = setmetatable({}, SelectionUI)
	self.handlers = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "CharacterSelectGui"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.root = gui

	self:_buildTopBar()
	self:_buildSidePanels()
	self:_buildCarousel(catalog)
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
	if self.lastSkins == skins then
		return
	end
	self.lastSkins = skins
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

function SelectionUI:_buildCarousel(catalog)
	local barH = 2 * CELL + 3 * GAP + 24

	local title = Instance.new("TextLabel")
	title.Name = "CharactersTitle"
	title.Text = "Characters"
	title.Font = Enum.Font.Code
	title.TextColor3 = Color3.fromRGB(235, 240, 245)
	title.TextScaled = true
	title.Size = UDim2.new(0, 200, 0, 28)
	title.Position = UDim2.new(0.5, -100, 1, -barH - 32)
	title.BackgroundTransparency = 1
	title.Parent = self.root

	local bar = Instance.new("Frame")
	bar.Name = "CarouselBar"
	bar.Size = UDim2.new(1, 0, 0, barH)
	bar.Position = UDim2.new(0, 0, 1, 0)
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	bar.BackgroundTransparency = 0.2
	bar.Parent = self.root

	self.scroll = Instance.new("ScrollingFrame")
	self.scroll.Name = "Scroll"
	self.scroll.Size = UDim2.new(1, 0, 1, 0)
	self.scroll.BackgroundTransparency = 1
	self.scroll.ScrollBarThickness = 6
	self.scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	self.scroll.Parent = bar

	local rows = math.ceil(#catalog.characters / COLS)
	self.content = Instance.new("Frame")
	self.content.Name = "Content"
	self.content.BackgroundTransparency = 1
	self.content.Size = UDim2.new(0, COLS * (CELL + GAP) + GAP, 0, rows * (CELL + GAP) + GAP)
	self.content.Parent = self.scroll
	self.scroll.CanvasSize = UDim2.new(0, self.content.Size.X.Offset, 0, self.content.Size.Y.Offset)

	self.cells = {}
	for i, c in catalog.characters do
		local col = (i - 1) % COLS
		local row = math.floor((i - 1) / COLS)

		local cell = Instance.new("Frame")
		cell.Name = "Cell_" .. c.id
		cell.Size = UDim2.new(0, CELL, 0, CELL)
		cell.Position = UDim2.new(0, GAP + col * (CELL + GAP), 0, GAP + row * (CELL + GAP))
		cell.BackgroundTransparency = 1
		cell.Parent = self.content

		local face = Instance.new("TextButton")
		face.Name = "Face"
		face.Size = UDim2.new(1, 0, 1, 0)
		face.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
		face.Text = string.sub(c.name, 1, 1)
		face.Font = Enum.Font.GothamBold
		face.TextScaled = true
		face.TextColor3 = c.accent
		face.Parent = cell
		Instance.new("UICorner").Parent = face

		if c.portrait ~= "" then
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.new(1, 0, 1, 0)
			img.BackgroundTransparency = 1
			img.Image = c.portrait
			img.Parent = face
			Instance.new("UICorner").Parent = img
		end

		local ring = Instance.new("Frame")
		ring.Name = "Ring"
		ring.Size = UDim2.new(0, CELL + 18, 0, CELL + 18)
		ring.Position = UDim2.new(0, -9, 0, -9)
		ring.BackgroundTransparency = 1
		ring.Visible = false
		ring.Parent = cell
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = c.accent
		stroke.Parent = ring
		Instance.new("UICorner").Parent = ring

		face.MouseButton1Click:Connect(function()
			if self.handlers.onCharacter then self.handlers.onCharacter(i) end
		end)

		self.cells[i] = { ring = ring }
	end
end

function SelectionUI:setSelected(index: number)
	for i, cell in self.cells do
		cell.ring.Visible = (i == index)
	end
	-- skip scroll nudge pre-layout: AbsoluteSize is 0 until the GUI lays out
	if self.scroll.AbsoluteSize.X > 0 then
		local col = (index - 1) % COLS
		local targetX = math.max(0, GAP + col * (CELL + GAP) - self.scroll.AbsoluteSize.X / 2)
		self.scroll.CanvasPosition = Vector2.new(targetX, 0)
	end
end

return SelectionUI