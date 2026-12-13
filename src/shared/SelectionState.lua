-- Selection state for the character-select screen. Pure data with no instances,
-- so it runs under lune as well as in Studio. The catalog is injected.

local SelectionState = {}
SelectionState.__index = SelectionState

function SelectionState.new(catalog)
	local self = setmetatable({}, SelectionState)
	self.catalog = catalog
	self.index = 1
	self.skinByCharacter = {} -- [characterId] = skinName
	self.muted = false
	self.favoriteId = nil -- one favorite at a time
	self.ownedPasses = {} -- set of gamepass ids, [id] = true
	return self
end

function SelectionState:selectedCharacter()
	return self.catalog.characters[self.index]
end

function SelectionState:select(index: number)
	self.index = self.catalog.wrapIndex(index, #self.catalog.characters)
end

function SelectionState:step(direction: number)
	self.index = self.catalog.nextIndex(self.index, direction)
end

function SelectionState:selectedSkin()
	local character = self:selectedCharacter()
	local chosenName = self.skinByCharacter[character.id]
	return (chosenName and self.catalog.findSkin(character, chosenName)) or character.skins[1]
end

function SelectionState:setSkin(skinName: string)
	local character = self:selectedCharacter()
	if self.catalog.findSkin(character, skinName) then
		self.skinByCharacter[character.id] = skinName
	end
end

function SelectionState:toggleMute()
	self.muted = not self.muted
end

function SelectionState:toggleFavorite()
	local characterId = self:selectedCharacter().id
	self.favoriteId = if self.favoriteId == characterId then nil else characterId
end

function SelectionState:isFavoriteSelected(): boolean
	return self.favoriteId == self:selectedCharacter().id
end

function SelectionState:setOwnedPasses(ownedPasses: { [number]: boolean })
	self.ownedPasses = ownedPasses
end

function SelectionState:isSelectedLocked(): boolean
	return self.catalog.isLocked(self:selectedCharacter(), self.ownedPasses)
end

return SelectionState
