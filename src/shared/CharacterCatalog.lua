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

local CharacterCatalog = {}

CharacterCatalog.characters = {
	{ id = "detective", name = "Detective", accent = Color3.fromRGB(196, 154, 62), portrait = "", skins = SKINS },
	{ id = "cadet", name = "Cadet", accent = Color3.fromRGB(90, 160, 220), portrait = "", skins = SKINS },
	{ id = "gambler", name = "Gambler", accent = Color3.fromRGB(200, 60, 80), portrait = "", skins = SKINS },
	{ id = "medic", name = "Medic", accent = Color3.fromRGB(120, 220, 160), portrait = "", skins = SKINS },
	{ id = "brawler", name = "Brawler", accent = Color3.fromRGB(220, 130, 60), portrait = "", skins = SKINS },
	{ id = "courier", name = "Courier", accent = Color3.fromRGB(220, 200, 80), portrait = "", skins = SKINS },
	{ id = "strategist", name = "Strategist", accent = Color3.fromRGB(140, 110, 220), portrait = "", skins = SKINS },
	{ id = "warden", name = "Warden", accent = Color3.fromRGB(120, 130, 140), portrait = "", skins = SKINS },
	{ id = "marauder", name = "Marauder", accent = Color3.fromRGB(160, 60, 60), portrait = "", skins = SKINS },
	{ id = "scout", name = "Scout", accent = Color3.fromRGB(80, 200, 120), portrait = "", skins = SKINS },
	{ id = "engineer", name = "Engineer", accent = Color3.fromRGB(200, 170, 120), portrait = "", skins = SKINS },
	{ id = "sentinel", name = "Sentinel", accent = Color3.fromRGB(180, 180, 200), portrait = "", skins = SKINS },
}

function CharacterCatalog.validate()
	assert(#CharacterCatalog.characters > 0, "catalog is empty")
	for i, c in CharacterCatalog.characters do
		assert(c.id and #c.id > 0, "character index " .. i .. " has no id")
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