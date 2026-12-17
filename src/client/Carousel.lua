-- Bottom bar: two rows of circular portraits plus a random "?" cell. Scrolls sideways when they do not fit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))
local Portraits = require(script.Parent:WaitForChild("Portraits"))
local PortraitImages = require(script.Parent:WaitForChild("PortraitImages"))
local CarouselLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarouselLayout"))

local Carousel = {}
Carousel.__index = Carousel

local LOCKED_TRANSPARENCY = 0.6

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

local function makeCellFrame(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	return frame
end

local function makeFace(frame: Frame): TextButton
	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, 0)
	face.BackgroundColor3 = Theme.portraitBackground
	face.AutoButtonColor = true
	face.Font = Theme.font
	face.TextScaled = true
	face.Parent = frame
	makeCircle(face)
	addBorder(face, 2, Theme.portraitBorder)
	return face
end

local function buildCell(index: number, character, parent: Instance, handlers)
	local frame = makeCellFrame("Cell_" .. character.id, parent)

	local face = makeFace(frame)
	face.Text = string.sub(character.name, 1, 1)
	face.TextColor3 = character.accent

	-- Hidden until a portrait asset or a headshot is available, so the initial shows meanwhile.
	local image = Instance.new("ImageLabel")
	image.Name = "Portrait"
	image.Size = UDim2.new(1, 0, 1, 0)
	image.BackgroundTransparency = 1
	image.Visible = false
	image.Parent = face
	makeCircle(image)
	if character.portrait ~= "" then
		image.Image = character.portrait
		image.Visible = true
	end
	if character.portraitModule then
		-- Picture shipped as pixel data in src/shared/portraits; decoded into an EditableImage.
		task.spawn(function()
			local content = PortraitImages.load(character.portraitModule)
			if content then
				image.ImageContent = content
				image.Visible = true
			end
		end)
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

	local lock = Widgets.label("LockBadge", "🔒", 16, UDim2.new(0.45, 0, 0.45, 0), frame)
	lock.Font = Enum.Font.SourceSansBold
	lock.Position = UDim2.new(0.55, 0, 0.55, 0)
	lock.ZIndex = 3
	lock.Visible = false

	Widgets.onClick(face, handlers, "onCharacter", index)
	return { characterId = character.id, frame = frame, face = face, image = image, ring = ring, star = star, lock = lock }
end

local function buildRandomCell(parent: Instance, handlers): Frame
	local frame = makeCellFrame("Cell_Random", parent)
	local face = makeFace(frame)
	face.Text = "?"
	face.TextColor3 = Theme.text
	Widgets.onClick(face, handlers, "onRandom")
	return frame
end

local function placeCell(frame: Frame, index: number, layout)
	local x, y = CarouselLayout.cellPosition(index, layout)
	frame.Position = UDim2.new(0, x, 0, y)
	frame.Size = UDim2.new(0, layout.cell, 0, layout.cell)
end

function Carousel.new(parent: Instance, catalog, handlers)
	local self = setmetatable({}, Carousel)
	self.root = parent
	self.catalog = catalog
	self.selectedIndex = nil -- nothing is selected until the player picks a character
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
	self.randomCell = buildRandomCell(self.scroll, handlers)

	self:_loadHeadshots()
	self:_layout()
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end)
	return self
end

-- Characters with a userId and no portrait asset get that user's headshot once it loads.
function Carousel:_loadHeadshots()
	for i, character in self.catalog.characters do
		if character.userId and character.portrait == "" then
			local cell = self.cells[i]
			task.spawn(function()
				local content = Portraits.load(character.userId)
				if content then
					cell.image.Image = content
					cell.image.Visible = true
				end
			end)
		end
	end
end

function Carousel:_layout()
	local cellCount = #self.catalog.characters + 1 -- the last cell is the random "?" cell
	local layout = CarouselLayout.compute(self.root.AbsoluteSize.Y, cellCount)
	self.layout = layout

	self.bar.Size = UDim2.new(1, 0, 0, layout.barHeight)
	self.title.Position = UDim2.new(0.5, 0, 1, -layout.barHeight - 4)
	self.scroll.CanvasSize = UDim2.new(0, layout.canvasWidth, 0, 0)

	local ringSize = layout.cell + 2 * layout.ringPad
	for i, cell in self.cells do
		placeCell(cell.frame, i, layout)
		cell.ring.Size = UDim2.new(0, ringSize, 0, ringSize)
		cell.ring.Position = UDim2.new(0, -layout.ringPad, 0, -layout.ringPad)
	end
	placeCell(self.randomCell, cellCount, layout)
	self:_scrollToSelected()
end

function Carousel:_scrollToSelected()
	-- AbsoluteSize is 0 until the GUI lays out, and scrolling then would jump to the canvas end.
	local viewportWidth = self.root.AbsoluteSize.X
	if viewportWidth > 0 and self.selectedIndex then
		local scrollX = CarouselLayout.scrollX(self.selectedIndex, self.layout, viewportWidth)
		self.scroll.CanvasPosition = Vector2.new(scrollX, 0)
	end
end

-- index is nil when nothing is selected.
function Carousel:setSelected(index: number?)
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

-- lockedById maps character id to true when the character is locked.
function Carousel:setLockedCharacters(lockedById: { [string]: boolean })
	for _, cell in self.cells do
		local isLocked = lockedById[cell.characterId] == true
		cell.lock.Visible = isLocked
		cell.face.TextTransparency = if isLocked then LOCKED_TRANSPARENCY else 0
		cell.image.ImageTransparency = if isLocked then LOCKED_TRANSPARENCY else 0
	end
end

return Carousel
