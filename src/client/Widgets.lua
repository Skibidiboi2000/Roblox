-- Small builders for the flat pixel-font look used across the selection screen.

local Theme = require(script.Parent:WaitForChild("Theme"))

local Widgets = {}

local function styleText(label, text: string, maxTextSize: number)
	label.Text = text
	label.Font = Theme.font
	label.TextColor3 = Theme.text
	label.TextScaled = true
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0

	local sizeLimit = Instance.new("UITextSizeConstraint")
	sizeLimit.MaxTextSize = maxTextSize
	sizeLimit.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.3
	stroke.Parent = label
end

function Widgets.label(name: string, text: string, maxTextSize: number, size: UDim2, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	styleText(label, text, maxTextSize)
	label.Parent = parent
	return label
end

function Widgets.textButton(name: string, text: string, maxTextSize: number, size: UDim2, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = size
	button.AutoButtonColor = false
	styleText(button, text, maxTextSize)
	button.Parent = parent
	return button
end

-- Thin horizontal divider, full width of its parent. Callers set Position or LayoutOrder.
function Widgets.line(parent: Instance): Frame
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.Size = UDim2.new(1, 0, 0, 2)
	line.BackgroundColor3 = Theme.line
	line.BackgroundTransparency = 0.5
	line.BorderSizePixel = 0
	line.Parent = parent
	return line
end

function Widgets.panel(name: string, size: UDim2, position: UDim2, parent: Instance): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Size = size
	panel.Position = position
	panel.BackgroundColor3 = Theme.panel
	panel.BackgroundTransparency = Theme.panelTransparency
	panel.BorderSizePixel = 0
	panel.Parent = parent
	return panel
end

-- Calls handlers[handlerName](argument) when the button is clicked. Handlers are
-- looked up at click time because the controller assigns them after the UI is built.
function Widgets.onClick(button: GuiButton, handlers, handlerName: string, argument: any?)
	button.MouseButton1Click:Connect(function()
		local handler = handlers[handlerName]
		if handler then
			handler(argument)
		end
	end)
end

return Widgets
