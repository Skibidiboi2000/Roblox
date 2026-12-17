-- Composes the selection screen from its regions. No state ownership: the controller
-- assigns callbacks on self.handlers and pushes state via the setters below.

local Players = game:GetService("Players")

local TopBar = require(script.Parent:WaitForChild("TopBar"))
local OptionsPanel = require(script.Parent:WaitForChild("OptionsPanel"))
local SkinsPanel = require(script.Parent:WaitForChild("SkinsPanel"))
local Carousel = require(script.Parent:WaitForChild("Carousel"))
local IntroOverlay = require(script.Parent:WaitForChild("IntroOverlay"))

local SelectionUI = {}
SelectionUI.__index = SelectionUI

-- Darkens the whole scene, heaviest at the left and right edges. It lives in its own ScreenGui
-- that ignores the Roblox top bar inset, otherwise the strip above the inset stays undimmed and
-- shows as a line. The negative DisplayOrder keeps it behind the main UI.
local function buildVignette()
	local vignetteGui = Instance.new("ScreenGui")
	vignetteGui.Name = "CharacterSelectVignette"
	vignetteGui.ResetOnSpawn = false
	vignetteGui.IgnoreGuiInset = true
	vignetteGui.DisplayOrder = -1
	vignetteGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local dim = Instance.new("Frame")
	dim.Name = "Vignette"
	dim.Size = UDim2.new(1, 0, 1, 0)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BorderSizePixel = 0
	dim.Parent = vignetteGui

	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.5, 0.95),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	gradient.Parent = dim
end

function SelectionUI.new(catalog)
	local self = setmetatable({}, SelectionUI)
	self.handlers = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "CharacterSelectGui"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.root = gui

	buildVignette()
	self.intro = IntroOverlay.new(gui)
	self.topBar = TopBar.new(gui, self.handlers)
	self.options = OptionsPanel.new(gui, self.handlers)
	self.skins = SkinsPanel.new(gui, self.handlers)
	self.carousel = Carousel.new(gui, catalog, self.handlers)
	return self
end

function SelectionUI:setSelected(index: number?)
	self.carousel:setSelected(index)
end

function SelectionUI:setFavoriteId(characterId: string?)
	self.carousel:setFavoriteId(characterId)
end

function SelectionUI:setFavorite(on: boolean)
	self.options:setFavorite(on)
end

function SelectionUI:setMute(on: boolean)
	self.options:setMute(on)
end

function SelectionUI:setSkins(skins)
	self.skins:setSkins(skins)
end

function SelectionUI:setSelectedSkin(name: string?)
	self.skins:setSelectedSkin(name)
end

function SelectionUI:setIntro(character)
	self.intro:show(character)
end

function SelectionUI:setLocked(lockedById: { [string]: boolean })
	self.carousel:setLockedCharacters(lockedById)
end

-- Hides every selection panel once the player leaves for the battleground.
function SelectionUI:hide()
	self.root.Enabled = false
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local vignette = playerGui and playerGui:FindFirstChild("CharacterSelectVignette")
	if vignette then
		vignette.Enabled = false
	end
end

return SelectionUI
