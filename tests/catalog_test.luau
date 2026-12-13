require("./shim")
local catalog = require("../src/shared/CharacterCatalog")

catalog.validate()

assert(#catalog.characters == 36, "expected 36 characters, got " .. #catalog.characters)

local seenIds = {}
for _, character in catalog.characters do
	assert(not seenIds[character.id], "duplicate id " .. character.id)
	seenIds[character.id] = true
end

local original = catalog.characters
catalog.characters = { original[1], original[1] }
local accepted = pcall(catalog.validate)
catalog.characters = original
assert(not accepted, "validate must reject duplicate ids")

-- every character has at least two skins
for _, character in catalog.characters do
	assert(#character.skins >= 2, character.id .. " needs at least two skins")
	assert(character.skins[1].color.R == character.accent.R, character.id .. " first skin is the accent color")
end

-- validate rejects bad data
local function rejects(mutate)
	local original = catalog.characters
	local copy = { table.clone(original[1]) }
	mutate(copy[1])
	catalog.characters = copy
	local accepted = pcall(catalog.validate)
	catalog.characters = original
	return not accepted
end

assert(rejects(function(character) character.userId = -5 end), "negative userId")
assert(rejects(function(character) character.gamepassId = 0 end), "zero gamepassId")
assert(rejects(function(character) character.skins = { character.skins[1], character.skins[1] } end), "duplicate skin names")

-- gamepass locks
local passCharacter = { gamepassId = 42 }
assert(catalog.isLocked(passCharacter, {}) == true, "locked without the pass")
assert(catalog.isLocked(passCharacter, { [42] = true }) == false, "unlocked with the pass")
assert(catalog.isLocked({}, {}) == false, "free characters are never locked")

print("catalog ok")
