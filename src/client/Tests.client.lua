-- Assert-based self-checks. Runs only inside Studio; prints ALL TESTS PASSED on success.
if not game:GetService("RunService"):IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))

catalog.validate()

local count = #catalog.characters
assert(count > 0, "expected characters in catalog")
assert(catalog.wrapIndex(1, count) == 1, "wrap 1")
assert(catalog.wrapIndex(count, count) == count, "wrap count")
assert(catalog.wrapIndex(count + 1, count) == 1, "wrap over the end")
assert(catalog.wrapIndex(0, count) == count, "wrap under the start")
assert(catalog.nextIndex(count, 1) == 1, "next wraps forward")
assert(catalog.nextIndex(1, -1) == count, "prev wraps backward")

local first = catalog.characters[1]
assert(catalog.findSkin(first, first.skins[1].name) ~= nil, "findSkin hit")
assert(catalog.findSkin(first, "definitely-not-a-skin") == nil, "findSkin miss")

for _, c in catalog.characters do
	assert(#c.name > 0 and #c.id > 0, "named+id for all")
	assert(#c.skins >= 1, "skins for " .. c.id)
end

print("ALL TESTS PASSED")