local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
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
local player = Players.LocalPlayer
local random = Random.new()
local NO_SKINS = {}

ScreenSetup.start()

local chamber = ShowcaseChamber.new()
local ui = SelectionUI.new(catalog)
local sounds = UiSounds.new()
local state = SelectionState.new(catalog)

-- The server publishes owned gamepasses as Pass_<id> attributes on the player.
local function readOwnedPasses()
	local owned = {}
	for attributeName, value in player:GetAttributes() do
		local gamepassId = string.match(attributeName, "^Pass_(%d+)$")
		if gamepassId and value then
			owned[tonumber(gamepassId)] = true
		end
	end
	return owned
end

local function readLockedCharacters()
	local lockedById = {}
	for _, character in catalog.characters do
		lockedById[character.id] = catalog.isLocked(character, state.ownedPasses)
	end
	return lockedById
end

local function refresh()
	local character = state:selectedCharacter()
	local skin = state:selectedSkin()
	ui:setSelected(if character then state.index else nil)
	ui:setFavoriteId(state.favoriteId)
	ui:setFavorite(state:isFavoriteSelected())
	ui:setLocked(readLockedCharacters())
	ui:setIntro(character)
	ui:setSkins(if character then character.skins else NO_SKINS)
	ui:setSelectedSkin(if skin then skin.name else nil)
	ui:setMute(state.muted)
	sounds:setMuted(state.muted)
	if character then
		chamber:showCharacter(character, skin)
	else
		chamber:showIdle()
	end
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
ui.handlers.onRandom = clickThen(function()
	state:selectRandom(function(maxPick)
		return random:NextInteger(1, maxPick)
	end)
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
	local character = state:selectedCharacter()
	if not character then
		return
	end
	sounds:playClick()
	if state:isSelectedLocked() then
		MarketplaceService:PromptGamePassPurchase(player, character.gamepassId)
		return
	end
	chamber:flash()
	remote:FireServer(character.id, state:selectedSkin().name)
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

player.AttributeChanged:Connect(function()
	state:setOwnedPasses(readOwnedPasses())
	refresh()
end)

state:setOwnedPasses(readOwnedPasses())
refresh()
