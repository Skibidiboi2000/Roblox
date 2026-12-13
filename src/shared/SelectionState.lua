-- Selection state for the character-select screen. Pure data with no instances,
-- so it runs under lune as well as in Studio. The catalog is injected.

local SelectionState = {}
SelectionState.__index = SelectionState

function SelectionState.new(catalog)
	local self = setmetatable({}, SelectionState)
	self.catalog = catalog
	self.index = 1
	self.hasSelection = false -- nothing is selected until the player picks a character
	self.skinByCharacter = {} -- [characterId] = skinName
	self.muted = false
	self.favoriteId = nil -- one favorite at a time
	self.ownedPasses = {} -- set of gamepass ids, [id] = true
	return self
end

function SelectionState:selectedCharacter()
	if not self.hasSelection then
		return nil
	end
	return self.catalog.characters[self.index]
end

function SelectionState:select(index: number)
	self.index = self.catalog.wrapIndex(index, #self.catalog.characters)
	self.hasSelection = true
end

function SelectionState:clearSelection()
	self.hasSelection = false
end

-- With no selection the first step forward picks the first character and the first step back
-- picks the last one.
function SelectionState:step(direction: number)
	if not self.hasSelection then
		self:select(if direction > 0 then 1 else #self.catalog.characters)
		return
	end
	self:select(self.index + direction)
end

function SelectionState:selectedSkin()
	local character = self:selectedCharacter()
	if not character then
		return nil
	end
	local chosenName = self.skinByCharacter[character.id]
	return (chosenName and self.catalog.findSkin(character, chosenName)) or character.skins[1]
end

function SelectionState:setSkin(skinName: string)
	local character = self:selectedCharacter()
	if character and self.catalog.findSkin(character, skinName) then
		self.skinByCharacter[character.id] = skinName
	end
end

function SelectionState:toggleMute()
	self.muted = not self.muted
end

function SelectionState:toggleFavorite()
	local character = self:selectedCharacter()
	if not character then
		return
	end
	self.favoriteId = if self.favoriteId == character.id then nil else character.id
end

function SelectionState:isFavoriteSelected(): boolean
	local character = self:selectedCharacter()
	return character ~= nil and self.favoriteId == character.id
end

function SelectionState:setOwnedPasses(ownedPasses: { [number]: boolean })
	self.ownedPasses = ownedPasses
end

function SelectionState:isSelectedLocked(): boolean
	local character = self:selectedCharacter()
	return character ~= nil and self.catalog.isLocked(character, self.ownedPasses)
end

-- pick(n) returns an integer in 1..n. With a selection the result is always a different
-- character, with no selection any character can be picked.
function SelectionState:selectRandom(pick: (number) -> number)
	local count = #self.catalog.characters
	if not self.hasSelection then
		self:select(pick(count))
		return
	end
	if count < 2 then
		return
	end
	self:select(self.index + pick(count - 1))
end

return SelectionState
