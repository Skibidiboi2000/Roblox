-- Bottom bar: two rows of circular portraits that scroll sideways when they do not fit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))
local CarouselLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarouselLayout"))

local Carousel = {}
Carousel.__index = Carousel

local function makeCircle(instance: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = instance
end

local function addBorder(instance: GuiObject, thickness: number, color: Color3)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = thickness
	stroke.Color = color
	stroke.Parent = instance
end

local function buildCell(index: number, character, parent: Instance, handlers)
	local frame = Instance.new("Frame")
	frame.Name = "Cell_" .. character.id
	frame.BackgroundTransparency = 1
	frame.Parent = parent

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, 0)
	face.BackgroundColor3 = Theme.portraitBackground
	face.AutoButtonColor = true
	face.Text = string.sub(character.name, 1, 1)
	face.Font = Theme.font
	face.TextScaled = true
	face.TextColor3 = character.accent
	face.Parent = frame
	makeCircle(face)
	addBorder(face, 2, Theme.portraitBorder)

	if character.portrait ~= "" then
		local image = Instance.new("ImageLabel")
		image.Size = UDim2.new(1, 0, 1, 0)
		image.BackgroundTransparency = 1
		image.Image = character.portrait
		image.Parent = face
		makeCircle(image)
	end

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = frame
	makeCircle(ring)
	addBorder(ring, 3, character.accent)

	local star = Widgets.label("FavoriteStar", "★", 18, UDim2.new(0.4, 0, 0.4, 0), frame)
	star.Font = Enum.Font.SourceSansBold
	star.TextColor3 = Theme.star
	star.Position = UDim2.new(0.62, 0, -0.1, 0)
	star.ZIndex = 3
	star.Visible = false

	Widgets.onClick(face, handlers, "onCharacter", index)
	return { characterId = character.id, frame = frame, ring = ring, star = star }
end

function Carousel.new(parent: Instance, catalog, handlers)
	local self = setmetatable({}, Carousel)
	self.root = parent
	self.catalog = catalog
	self.selectedIndex = 1
	self.layout = nil

	self.bar = Instance.new("Frame")
	self.bar.Name = "CarouselBar"
	self.bar.AnchorPoint = Vector2.new(0, 1)
	self.bar.Position = UDim2.new(0, 0, 1, 0)
	self.bar.BackgroundColor3 = Color3.fromRGB(8, 10, 12)
	self.bar.BackgroundTransparency = 0.1
	self.bar.BorderSizePixel = 0
	self.bar.Parent = parent
	Widgets.line(self.bar)

	self.title = Widgets.label("CharactersTitle", "Characters", 20, UDim2.new(0, 220, 0, 24), parent)
	self.title.AnchorPoint = Vector2.new(0.5, 1)

	self.scroll = Instance.new("ScrollingFrame")
	self.scroll.Name = "Scroll"
	self.scroll.Size = UDim2.new(1, 0, 1, 0)
	self.scroll.BackgroundTransparency = 1
	self.scroll.BorderSizePixel = 0
	self.scroll.ScrollingDirection = Enum.ScrollingDirection.X
	self.scroll.ScrollBarThickness = 4
	self.scroll.ScrollBarImageColor3 = Theme.line
	self.scroll.Parent = self.bar

	self.cells = {}
	for i, character in catalog.characters do
		self.cells[i] = buildCell(i, character, self.scroll, handlers)
	end

	self:_layout()
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end)
	return self
end

function Carousel:_layout()
	local layout = CarouselLayout.compute(self.root.AbsoluteSize.Y, #self.catalog.characters)
	self.layout = layout

	self.bar.Size = UDim2.new(1, 0, 0, layout.barHeight)
	self.title.Position = UDim2.new(0.5, 0, 1, -layout.barHeight - 4)
	self.scroll.CanvasSize = UDim2.new(0, layout.canvasWidth, 0, 0)

	local ringSize = layout.cell + 2 * layout.ringPad
	for i, cell in self.cells do
		local x, y = CarouselLayout.cellPosition(i, layout)
		cell.frame.Position = UDim2.new(0, x, 0, y)
		cell.frame.Size = UDim2.new(0, layout.cell, 0, layout.cell)
		cell.ring.Size = UDim2.new(0, ringSize, 0, ringSize)
		cell.ring.Position = UDim2.new(0, -layout.ringPad, 0, -layout.ringPad)
	end
	self:_scrollToSelected()
end

function Carousel:_scrollToSelected()
	-- AbsoluteSize is 0 until the GUI lays out, and scrolling then would jump to the canvas end.
	local viewportWidth = self.root.AbsoluteSize.X
	if viewportWidth > 0 then
		local scrollX = CarouselLayout.scrollX(self.selectedIndex, self.layout, viewportWidth)
		self.scroll.CanvasPosition = Vector2.new(scrollX, 0)
	end
end

function Carousel:setSelected(index: number)
	self.selectedIndex = index
	for i, cell in self.cells do
		cell.ring.Visible = (i == index)
	end
	self:_scrollToSelected()
end

-- characterId is nil when there is no favorite.
function Carousel:setFavoriteId(characterId: string?)
	for _, cell in self.cells do
		cell.star.Visible = (cell.characterId == characterId)
	end
end

return Carousel
