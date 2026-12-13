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

print("catalog ok")
