--!strict
-- Character + skin data and pure helpers for the selection screen. No instances here.

export type Skin = {
	name: string,
	color: Color3,
	userId: number?, -- avatar shown for this skin, falls back to the character's userId
}

export type CharacterDef = {
	id: string,
	name: string,
	accent: Color3, -- title color, carousel ring and UI accent
	portrait: string, -- rbxassetid:// decal for the carousel face, "" = headshot or initials
	portraitModule: string?, -- ModuleScript name in ReplicatedStorage.Shared.portraits drawn instead of an uploaded decal
	userId: number?, -- Roblox user whose avatar is the preview and headshot, nil = mannequin + initials
	gamepassId: number?, -- nil = free, otherwise the pass that unlocks this character
	homeAnimation: string?, -- ModuleScript name in ReplicatedStorage.Shared.animations played when the character is picked
	homeAnimationId: string?, -- rbxassetid:// Animation asset played when the character is picked (wins over homeAnimation)
	previewModelName: string?, -- ReplicatedStorage rigged model shown for this character, nil = avatar/dummy
	characterModelName: string?, -- ReplicatedStorage rigged model spawned as the player's in-game character, nil = default avatar
	skins: { Skin },
}

type CharacterSpec = {
	id: string,
	name: string,
	accent: { number }, -- r, g, b
	skins: { string },
	portrait: string?,
	portraitModule: string?,
	userId: number?,
	gamepassId: number?,
	homeAnimation: string?,
	homeAnimationId: string?,
	previewModelName: string?,
	characterModelName: string?,
}

-- First skin is the accent color, later skins lighten toward white.
local function buildSkins(accent: Color3, names: { string }): { Skin }
	local skins = {}
	for index, name in names do
		table.insert(skins, { name = name, color = accent:Lerp(Color3.new(1, 1, 1), (index - 1) * 0.3) })
	end
	return skins
end

local function character(spec: CharacterSpec): CharacterDef
	local accent = Color3.fromRGB(spec.accent[1], spec.accent[2], spec.accent[3])
	return {
		id = spec.id,
		name = spec.name,
		accent = accent,
		portrait = spec.portrait or "",
		portraitModule = spec.portraitModule,
		userId = spec.userId,
		gamepassId = spec.gamepassId,
		homeAnimation = spec.homeAnimation,
		homeAnimationId = spec.homeAnimationId,
		previewModelName = spec.previewModelName,
		characterModelName = spec.characterModelName,
		skins = buildSkins(accent, spec.skins),
	}
end

local CharacterCatalog = {}

-- Set userId on a character (or a skin) to use that Roblox user's avatar and headshot.
-- Set gamepassId to lock a character behind a gamepass.
CharacterCatalog.characters = {
	character({
		id = "truonggiang",
		name = "Giang_Prime",
		accent = { 45, 90, 200 },
		skins = { "Uniform", "Casual" },
		homeAnimation = "TruongGiangHome",
		previewModelName = "TruongGiangCharacter",
		characterModelName = "TruongGiangCharacter",
	}),
	character({ id = "detective", name = "Detective", accent = { 196, 154, 62 }, skins = { "Classic", "Noir", "Rookie" } }),
	character({ id = "cadet", name = "Cadet", accent = { 90, 160, 220 }, skins = { "Rookie", "Veteran" } }),
	character({ id = "gambler", name = "Gambler", accent = { 200, 60, 80 }, skins = { "Classic", "High Roller", "Bust" } }),
	character({ id = "medic", name = "Medic", accent = { 120, 220, 160 }, skins = { "Field", "Surgeon" } }),
	character({ id = "brawler", name = "Brawler", accent = { 220, 130, 60 }, skins = { "Classic", "Champion", "Underdog" } }),
	character({ id = "courier", name = "Courier", accent = { 220, 200, 80 }, skins = { "Classic", "Express" } }),
	character({ id = "strategist", name = "Strategist", accent = { 140, 110, 220 }, skins = { "Classic", "War Room" } }),
	character({ id = "warden", name = "Warden", accent = { 120, 130, 140 }, skins = { "Classic", "Riot Gear" } }),
	character({ id = "marauder", name = "Marauder", accent = { 160, 60, 60 }, skins = { "Raider", "Warlord" } }),
	character({ id = "scout", name = "Scout", accent = { 80, 200, 120 }, skins = { "Classic", "Night Watch" } }),
	character({ id = "engineer", name = "Engineer", accent = { 200, 170, 120 }, skins = { "Classic", "Overclocked" } }),
	character({ id = "sentinel", name = "Sentinel", accent = { 180, 180, 200 }, skins = { "Classic", "Dawn" } }),
	character({ id = "ranger", name = "Ranger", accent = { 90, 170, 90 }, skins = { "Classic", "Ghost" } }),
	character({ id = "hacker", name = "Hacker", accent = { 60, 220, 200 }, skins = { "Classic", "Neon" } }),
	character({ id = "chef", name = "Chef", accent = { 230, 230, 230 }, skins = { "Classic", "Head Chef" } }),
	character({ id = "samurai", name = "Samurai", accent = { 190, 50, 50 }, skins = { "Classic", "Ronin" } }),
	character({ id = "mechanic", name = "Mechanic", accent = { 230, 150, 40 }, skins = { "Classic", "Greaser" } }),
	character({ id = "pirate", name = "Pirate", accent = { 150, 100, 60 }, skins = { "Classic", "Captain" } }),
	character({ id = "ninja", name = "Ninja", accent = { 60, 60, 90 }, skins = { "Classic", "Crimson" } }),
	character({ id = "wizard", name = "Wizard", accent = { 130, 90, 210 }, skins = { "Classic", "Archmage" } }),
	character({ id = "knight", name = "Knight", accent = { 170, 180, 190 }, skins = { "Classic", "Paladin" } }),
	character({ id = "archer", name = "Archer", accent = { 110, 180, 100 }, skins = { "Classic", "Hunter Green" } }),
	character({ id = "rogue", name = "Rogue", accent = { 80, 80, 100 }, skins = { "Classic", "Shade" } }),
	character({ id = "monk", name = "Monk", accent = { 230, 170, 80 }, skins = { "Classic", "Sunrise" } }),
	character({ id = "aviator", name = "Aviator", accent = { 100, 160, 230 }, skins = { "Classic", "Ace" } }),
	character({ id = "diver", name = "Diver", accent = { 40, 150, 190 }, skins = { "Classic", "Abyss" } }),
	character({ id = "racer", name = "Racer", accent = { 240, 70, 70 }, skins = { "Classic", "Turbo" } }),
	character({ id = "astronaut", name = "Astronaut", accent = { 220, 220, 240 }, skins = { "Classic", "Mission Patch" } }),
	character({ id = "jester", name = "Jester", accent = { 220, 90, 180 }, skins = { "Classic", "Harlequin" } }),
	character({ id = "gladiator", name = "Gladiator", accent = { 190, 140, 60 }, skins = { "Classic", "Champion" } }),
	character({ id = "alchemist", name = "Alchemist", accent = { 100, 200, 150 }, skins = { "Classic", "Gold" } }),
	character({ id = "bard", name = "Bard", accent = { 210, 120, 160 }, skins = { "Classic", "Troubadour" } }),
	character({ id = "hunter", name = "Hunter", accent = { 140, 110, 70 }, skins = { "Classic", "Snowshoe" } }),
	character({ id = "oracle", name = "Oracle", accent = { 150, 130, 230 }, skins = { "Classic", "Eclipse" } }),
	character({ id = "titan", name = "Titan", accent = { 120, 130, 150 }, skins = { "Classic", "Ironclad" } }),
	character({ id = "phantom", name = "Phantom", accent = { 170, 170, 210 }, skins = { "Classic", "Spectral" } }),
}

local function validateCharacter(c: CharacterDef, index: number)
	assert(c.id and #c.id > 0, "character index " .. index .. " has no id")
	assert(c.name and #c.name > 0, c.id .. " has no name")
	assert(c.userId == nil or (type(c.userId) == "number" and c.userId > 0), c.id .. " has a bad userId")
	assert(c.gamepassId == nil or (type(c.gamepassId) == "number" and c.gamepassId > 0), c.id .. " has a bad gamepassId")
	assert(c.homeAnimation == nil or (type(c.homeAnimation) == "string" and #c.homeAnimation > 0), c.id .. " has a bad homeAnimation")
	assert(c.homeAnimationId == nil or (type(c.homeAnimationId) == "string" and string.match(c.homeAnimationId, "^rbxassetid://%d+$")), c.id .. " has a bad homeAnimationId")
	assert(c.previewModelName == nil or (type(c.previewModelName) == "string" and #c.previewModelName > 0), c.id .. " has a bad previewModelName")
	assert(c.characterModelName == nil or (type(c.characterModelName) == "string" and #c.characterModelName > 0), c.id .. " has a bad characterModelName")
	assert(c.portraitModule == nil or (type(c.portraitModule) == "string" and #c.portraitModule > 0), c.id .. " has a bad portraitModule")
	assert(#c.skins >= 1, c.id .. " has no skins")

	local seenSkinNames = {}
	for _, s in c.skins do
		assert(not seenSkinNames[s.name], c.id .. " has duplicate skin " .. s.name)
		seenSkinNames[s.name] = true
	end
end

function CharacterCatalog.validate()
	assert(#CharacterCatalog.characters > 0, "catalog is empty")
	local seenIds = {}
	for i, c in CharacterCatalog.characters do
		validateCharacter(c, i)
		assert(not seenIds[c.id], "duplicate character id " .. c.id)
		seenIds[c.id] = true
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

-- ownedPasses is a set of gamepass ids, [id] = true.
function CharacterCatalog.isLocked(char: { gamepassId: number? }, ownedPasses: { [number]: boolean }): boolean
	return char.gamepassId ~= nil and not ownedPasses[char.gamepassId]
end

return CharacterCatalog
