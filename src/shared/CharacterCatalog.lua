--!strict
-- Character + skin data and pure helpers for the selection screen. No instances here.

export type Skin = {
	name: string,
	color: Color3,
}

export type CharacterDef = {
	id: string,
	name: string,
	accent: Color3, -- carousel ring + UI accent
	portrait: string, -- rbxassetid:// decal for the carousel face, "" = initials placeholder
	skins: { Skin },
}

local function skin(name: string, color: Color3): Skin
	return { name = name, color = color }
end

-- Placeholder skin pool matching the reference screen; customize per character later.
local SKINS = {
	skin("Pilot", Color3.fromRGB(70, 90, 140)),
	skin("Heisenburg", Color3.fromRGB(90, 140, 80)),
	skin("Hazardous", Color3.fromRGB(200, 160, 40)),
	skin("Joker", Color3.fromRGB(110, 70, 150)),
	skin("Masuka", Color3.fromRGB(150, 90, 70)),
	skin("Bones", Color3.fromRGB(220, 220, 220)),
}

local function character(id: string, name: string, red: number, green: number, blue: number): CharacterDef
	return { id = id, name = name, accent = Color3.fromRGB(red, green, blue), portrait = "", skins = SKINS }
end

local CharacterCatalog = {}

CharacterCatalog.characters = {
	character("detective", "Detective", 196, 154, 62),
	character("cadet", "Cadet", 90, 160, 220),
	character("gambler", "Gambler", 200, 60, 80),
	character("medic", "Medic", 120, 220, 160),
	character("brawler", "Brawler", 220, 130, 60),
	character("courier", "Courier", 220, 200, 80),
	character("strategist", "Strategist", 140, 110, 220),
	character("warden", "Warden", 120, 130, 140),
	character("marauder", "Marauder", 160, 60, 60),
	character("scout", "Scout", 80, 200, 120),
	character("engineer", "Engineer", 200, 170, 120),
	character("sentinel", "Sentinel", 180, 180, 200),
	character("ranger", "Ranger", 90, 170, 90),
	character("hacker", "Hacker", 60, 220, 200),
	character("chef", "Chef", 230, 230, 230),
	character("samurai", "Samurai", 190, 50, 50),
	character("mechanic", "Mechanic", 230, 150, 40),
	character("pirate", "Pirate", 150, 100, 60),
	character("ninja", "Ninja", 60, 60, 90),
	character("wizard", "Wizard", 130, 90, 210),
	character("knight", "Knight", 170, 180, 190),
	character("archer", "Archer", 110, 180, 100),
	character("rogue", "Rogue", 80, 80, 100),
	character("monk", "Monk", 230, 170, 80),
	character("aviator", "Aviator", 100, 160, 230),
	character("diver", "Diver", 40, 150, 190),
	character("racer", "Racer", 240, 70, 70),
	character("astronaut", "Astronaut", 220, 220, 240),
	character("jester", "Jester", 220, 90, 180),
	character("gladiator", "Gladiator", 190, 140, 60),
	character("alchemist", "Alchemist", 100, 200, 150),
	character("bard", "Bard", 210, 120, 160),
	character("hunter", "Hunter", 140, 110, 70),
	character("oracle", "Oracle", 150, 130, 230),
	character("titan", "Titan", 120, 130, 150),
	character("phantom", "Phantom", 170, 170, 210),
}

function CharacterCatalog.validate()
	assert(#CharacterCatalog.characters > 0, "catalog is empty")
	local seenIds = {}
	for i, c in CharacterCatalog.characters do
		assert(c.id and #c.id > 0, "character index " .. i .. " has no id")
		assert(not seenIds[c.id], "duplicate character id " .. c.id)
		seenIds[c.id] = true
		assert(c.name and #c.name > 0, "character index " .. i .. " has no name")
		assert(#c.skins >= 1, c.id .. " has no skins")
	end
end

-- 1-based index wrapped into 1..count (Luau % floors, so negatives wrap too).
function CharacterCatalog.wrapIndex(index: number, count: number): number
	assert(count > 0, "wrapIndex with empty count")
	return ((index - 1) % count) + 1
end

function CharacterCatalog.nextIndex(index: number, dir: number): number
	return CharacterCatalog.wrapIndex(index + dir, #CharacterCatalog.characters)
end

function CharacterCatalog.findSkin(char: CharacterDef, name: string): Skin?
	for _, s in char.skins do
		if s.name == name then
			return s
		end
	end
	return nil
end

return CharacterCatalog
