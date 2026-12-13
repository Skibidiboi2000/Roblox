local ReplicatedStorage = game:GetService("ReplicatedStorage")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))
catalog.validate()

local ScreenSetup = require(script:WaitForChild("ScreenSetup"))
local ShowcaseChamber = require(script:WaitForChild("ShowcaseChamber"))
local SelectionUI = require(script:WaitForChild("SelectionUI"))

local remote = ReplicatedStorage:WaitForChild("ConfirmSelection")

ScreenSetup.start()

local chamber = ShowcaseChamber.new()
local ui = SelectionUI.new(catalog)

local state = {
	index = 1,
	skin = {}, -- [charId] = skinName
	muted = false,
	favorite = false,
}

local function selectedChar()
	return catalog.characters[state.index]
end

local function selectedSkin()
	local c = selectedChar()
	local name = state.skin[c.id] or c.skins[1].name
	return catalog.findSkin(c, name) or c.skins[1]
end

local function refresh()
	ui:setSelected(state.index)
	ui:setSkins(selectedChar().skins)
	ui:setSelectedSkin(selectedSkin().name)
	ui:setMute(state.muted)
	ui:setFavorite(state.favorite)
	chamber:setSkin(selectedSkin().color)
	print("SELECTED", selectedChar().name, selectedSkin().name)
end

ui.handlers.onCharacter = function(i)
	state.index = i
	refresh()
end
ui.handlers.onPrev = function()
	state.index = catalog.nextIndex(state.index, -1)
	refresh()
end
ui.handlers.onNext = function()
	state.index = catalog.nextIndex(state.index, 1)
	refresh()
end
ui.handlers.onSkin = function(name)
	state.skin[selectedChar().id] = name
	refresh()
end
ui.handlers.onMute = function()
	state.muted = not state.muted
	refresh()
end
ui.handlers.onFavorite = function()
	state.favorite = not state.favorite
	refresh()
end
ui.handlers.onConfirm = function()
	chamber:flash()
	remote:FireServer(selectedChar().id, selectedSkin().name)
end

refresh()
