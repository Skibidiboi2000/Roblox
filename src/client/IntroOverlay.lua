-- Big colored character name at the top-left of the screen.

local Widgets = require(script.Parent:WaitForChild("Widgets"))

local IntroOverlay = {}
IntroOverlay.__index = IntroOverlay

local TITLE_LIGHTEN = 0.5 -- titles are lightened toward white so dark accents stay readable

function IntroOverlay.new(parent: Instance)
	local self = setmetatable({}, IntroOverlay)

	self.title = Widgets.label("IntroTitle", "", 64, UDim2.new(0.34, 0, 0, 64), parent)
	self.title.Position = UDim2.new(0, 24, 0, 56)
	self.title.TextXAlignment = Enum.TextXAlignment.Left

	local stroke = self.title:FindFirstChildOfClass("UIStroke")
	stroke.Thickness = 3
	stroke.Transparency = 0
	return self
end

-- character is nil when nothing is selected.
function IntroOverlay:show(character)
	if not character then
		self.title.Text = ""
		return
	end
	self.title.Text = character.name
	self.title.TextColor3 = character.accent:Lerp(Color3.new(1, 1, 1), TITLE_LIGHTEN)
end

return IntroOverlay
