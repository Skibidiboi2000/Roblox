-- "<<  Confirm Selection  >>" across the top of the screen.

local Widgets = require(script.Parent:WaitForChild("Widgets"))

local TopBar = {}
TopBar.__index = TopBar

local ARROW_WIDTH = 60

function TopBar.new(parent: Instance, handlers)
	local self = setmetatable({}, TopBar)

	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.Size = UDim2.new(0, 480, 0, 40)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 12)
	bar.BackgroundTransparency = 1
	bar.Parent = parent

	local prevButton = Widgets.textButton("Prev", "<<", 28, UDim2.new(0, ARROW_WIDTH, 1, 0), bar)

	local nextButton = Widgets.textButton("Next", ">>", 28, UDim2.new(0, ARROW_WIDTH, 1, 0), bar)
	nextButton.AnchorPoint = Vector2.new(1, 0)
	nextButton.Position = UDim2.new(1, 0, 0, 0)

	local plate = Widgets.panel(
		"ConfirmPlate",
		UDim2.new(1, -2 * (ARROW_WIDTH + 10), 1, 0),
		UDim2.new(0, ARROW_WIDTH + 10, 0, 0),
		bar
	)
	self.confirmButton = Widgets.textButton("Confirm", "Confirm Selection", 26, UDim2.new(1, 0, 1, 0), plate)

	Widgets.onClick(prevButton, handlers, "onPrev")
	Widgets.onClick(nextButton, handlers, "onNext")
	Widgets.onClick(self.confirmButton, handlers, "onConfirm")
	return self
end

return TopBar
