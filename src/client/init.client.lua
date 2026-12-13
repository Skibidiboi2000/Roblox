local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local catalog = require(shared:WaitForChild("CharacterCatalog"))
local SelectionState = require(shared:WaitForChild("SelectionState"))
catalog.validate()

local ScreenSetup = require(script:WaitForChild("ScreenSetup"))
local ShowcaseChamber = require(script:WaitForChild("ShowcaseChamber"))
local SelectionUI = require(script:WaitForChild("SelectionUI"))
local UiSounds = require(script:WaitForChild("UiSounds"))

local remote = ReplicatedStorage:WaitForChild("ConfirmSelection")

ScreenSetup.start()

local chamber = ShowcaseChamber.new()
local ui = SelectionUI.new(catalog)
local sounds = UiSounds.new()
local state = SelectionState.new(catalog)

local function refresh()
	local skin = state:selectedSkin()
	ui:setSelected(state.index)
	ui:setFavoriteId(state.favoriteId)
	ui:setFavorite(state:isFavoriteSelected())
	ui:setSkins(state:selectedCharacter().skins)
	ui:setSelectedSkin(skin.name)
	ui:setMute(state.muted)
	sounds:setMuted(state.muted)
	chamber:showCharacter(state:selectedCharacter(), skin)
end

-- Wraps a state change so every UI action plays the click and redraws.
local function clickThen(action)
	return function(argument)
		sounds:playClick()
		action(argument)
		refresh()
	end
end

ui.handlers.onCharacter = clickThen(function(index)
	state:select(index)
end)
ui.handlers.onPrev = clickThen(function()
	state:step(-1)
end)
ui.handlers.onNext = clickThen(function()
	state:step(1)
end)
ui.handlers.onSkin = clickThen(function(skinName)
	state:setSkin(skinName)
end)
ui.handlers.onMute = clickThen(function()
	state:toggleMute()
end)
ui.handlers.onFavorite = clickThen(function()
	state:toggleFavorite()
end)
ui.handlers.onConfirm = function()
	sounds:playClick()
	chamber:flash()
	remote:FireServer(state:selectedCharacter().id, state:selectedSkin().name)
end

local KEY_HANDLERS = {
	[Enum.KeyCode.Left] = ui.handlers.onPrev,
	[Enum.KeyCode.ButtonL1] = ui.handlers.onPrev,
	[Enum.KeyCode.Right] = ui.handlers.onNext,
	[Enum.KeyCode.ButtonR1] = ui.handlers.onNext,
	[Enum.KeyCode.Return] = ui.handlers.onConfirm,
}

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	local handler = KEY_HANDLERS[input.KeyCode]
	if handler then
		handler()
	end
end)

refresh()
