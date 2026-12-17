require("./shim")
local catalog = require("../src/shared/CharacterCatalog")

catalog.validate()

assert(#catalog.characters == 37, "expected 37 characters, got " .. #catalog.characters)

-- the first character carries a home animation and a preview model
assert(catalog.characters[1].id == "truonggiang", "Truong Giang comes first")
assert(catalog.characters[1].name == "Giang_Prime", "first character shows as Giang_Prime")
assert(catalog.characters[1].portraitModule == nil, "Truong Giang uses the letter icon (image APIs are blocked)")
assert(catalog.characters[1].portrait == "", "Truong Giang does not need an uploaded portrait")
assert(catalog.characters[1].homeAnimation == "TruongGiangHome", "Truong Giang has a home animation")
assert(catalog.characters[1].homeAnimationId == nil, "Truong Giang uses the baked home animation")
assert(catalog.characters[1].previewModelName == "TruongGiangCharacter", "Truong Giang has a preview model")
assert(catalog.characters[1].characterModelName == "TruongGiangCharacter", "Truong Giang spawns as the Giang rig in game")
assert(catalog.characters[2].homeAnimation == nil and catalog.characters[2].portrait == "", "others default to none")
assert(catalog.characters[2].portraitModule == nil, "others have no embedded portrait")
assert(catalog.characters[2].homeAnimationId == nil and catalog.characters[2].previewModelName == nil, "others have no preview model")
assert(catalog.characters[2].characterModelName == nil, "others spawn as the default avatar")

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
assert(rejects(function(character) character.homeAnimation = "" end), "empty homeAnimation")
assert(rejects(function(character) character.homeAnimationId = "127895529626640" end), "homeAnimationId must be an asset url")
assert(rejects(function(character) character.previewModelName = "" end), "empty previewModelName")
assert(rejects(function(character) character.characterModelName = "" end), "empty characterModelName")
assert(rejects(function(character) character.portraitModule = "" end), "empty portraitModule")
assert(rejects(function(character) character.skins = { character.skins[1], character.skins[1] } end), "duplicate skin names")

-- gamepass locks
local passCharacter = { gamepassId = 42 }
assert(catalog.isLocked(passCharacter, {}) == true, "locked without the pass")
assert(catalog.isLocked(passCharacter, { [42] = true }) == false, "unlocked with the pass")
assert(catalog.isLocked({}, {}) == false, "free characters are never locked")

print("catalog ok")
