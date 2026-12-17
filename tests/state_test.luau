require("./shim")
local catalog = require("../src/shared/CharacterCatalog")
local SelectionState = require("../src/shared/SelectionState")

local count = #catalog.characters
local state = SelectionState.new(catalog)

-- nothing is selected until the player picks
assert(state.hasSelection == false, "starts with no selection")
assert(state:selectedCharacter() == nil, "no selected character at start")
assert(state:selectedSkin() == nil, "no selected skin at start")
assert(not state:isFavoriteSelected() and not state:isSelectedLocked(), "no favorite or lock without a selection")
state:toggleFavorite()
assert(state.favoriteId == nil, "favorite needs a selection")
state:select(3)
assert(state.hasSelection and state.index == 3, "select creates a selection")
state:clearSelection()
assert(not state.hasSelection and state:selectedCharacter() == nil, "clearSelection removes it")
state:step(1)
assert(state.hasSelection and state.index == 1, "first step forward picks the first character")
state:clearSelection()
state:step(-1)
assert(state.index == count, "first step back picks the last character")
state:clearSelection()
state:selectRandom(function(maxPick)
	assert(maxPick == count, "first random pick can be any character")
	return 4
end)
assert(state.hasSelection and state.index == 4, "first random pick sets the selection")
state:clearSelection()

-- index
state:select(1)
state:step(-1)
assert(state.index == count, "step back wraps to the last character")
state:step(1)
assert(state.index == 1, "step forward wraps to the first character")
state:select(5)
assert(state.index == 5, "select sets the index")
state:select(count + 2)
assert(state.index == 2, "select wraps past the end")
assert(state:selectedCharacter().id == "detective", "selectedCharacter follows the index")

-- skins are remembered per character (detective is index 2, cadet is index 3)
state:select(2)
assert(state:selectedSkin().name == catalog.characters[2].skins[1].name, "default skin is the first")
state:setSkin("Noir")
assert(state:selectedSkin().name == "Noir", "setSkin applies")
state:select(3)
assert(state:selectedSkin().name == catalog.characters[3].skins[1].name, "other character keeps its default")
state:select(2)
assert(state:selectedSkin().name == "Noir", "first character remembers its skin")
state:setSkin("not-a-skin")
assert(state:selectedSkin().name == "Noir", "unknown skin names are ignored")

-- favorite: one at a time
assert(state.favoriteId == nil, "no favorite at start")
state:select(2)
state:toggleFavorite()
assert(state.favoriteId == "detective", "favorite set")
assert(state:isFavoriteSelected(), "selected character is the favorite")
state:select(3)
assert(not state:isFavoriteSelected(), "other character is not the favorite")
state:toggleFavorite()
assert(state.favoriteId == "cadet", "new favorite replaces the old one")
state:select(2)
assert(not state:isFavoriteSelected(), "old favorite is cleared")
state:select(3)
state:toggleFavorite()
assert(state.favoriteId == nil, "toggling the favorite again clears it")

-- mute
assert(state.muted == false, "unmuted at start")
state:toggleMute()
assert(state.muted == true, "mute toggles on")
state:toggleMute()
assert(state.muted == false, "mute toggles off")

-- gamepass locks follow the owned set
local lockable = catalog.characters[1]
lockable.gamepassId = 99
state:select(1)
assert(state:isSelectedLocked(), "locked without the pass")
state:setOwnedPasses({ [99] = true })
assert(not state:isSelectedLocked(), "unlocked once owned")
state:setOwnedPasses({})
lockable.gamepassId = nil
assert(not state:isSelectedLocked(), "free character is not locked")

-- random pick always moves to a different character
local total = #catalog.characters
state:select(1)
state:selectRandom(function(n)
	assert(n == total - 1, "pick range excludes the current character")
	return 1
end)
assert(state.index == 2, "pick 1 moves one step forward")
state:select(5)
state:selectRandom(function(n)
	return n
end)
assert(state.index == 4, "largest pick wraps to the character just before the current one")
for current = 1, total do
	state:select(current)
	state:selectRandom(function(n)
		return math.floor(n / 2) + 1
	end)
	assert(state.index ~= current, "random never lands on the current character")
end

print("state ok")
