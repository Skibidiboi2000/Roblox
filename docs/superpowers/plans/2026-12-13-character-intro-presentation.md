# Character Intro Presentation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make selecting a character feel like the intro screen in the reference video: a large avatar in the portal, a big colored name title, per-character skins, real avatar headshots in the carousel, a random "?" cell, and gamepass-locked characters. The door is replaced by a broken-glass dimension rift, and the picture hangs as a flag over each blue pillar.

**Architecture:** New data fields (per-character skins, optional `userId`, optional `gamepassId`) live in the shared `CharacterCatalog`. Pure logic (lock check, random pick) goes into `CharacterCatalog` and `SelectionState` and is tested with lune. New client modules `IntroOverlay`, `Portraits` and `PreviewRig` each own one responsibility, and the existing `Carousel`, `SelectionUI`, `ShowcaseChamber` and controller are extended. A small server module checks gamepass ownership and the existing confirm remote rejects locked characters.

**Tech Stack:** Roblox Studio (Luau), Rojo 7, lune 0.11, git.

**Reference video:** https://www.youtube.com/watch?v=ki3otrbYelw ("All Character Intros (Gamepasses + Song Names + Subtitles) | Marvellous Playground", 10:51). Saved frame: `docs/superpowers/plans/assets/reference-intro-soldier-boy.jpg`. The earlier screen reference is `docs/superpowers/plans/assets/reference-select-screen.jpg`.

**Builds on:** `docs/superpowers/plans/2026-12-13-character-select-polish.md` (all tasks implemented, last commit `0a95a9e`).

---

## What the video shows

The video steps through the same screen we already built (top bar, Options on the left, Skins on the right, two-row circular carousel, glowing door). Each time a character is selected, the screen presents that character like this.

| Element | Video behavior | Current project |
|---|---|---|
| Title | Character name, very large, top-left under the top bar, in a color that matches the character (pale yellow for one, blue for another, red for another), thick dark outline | None |
| Music line (future work) | "Music - <song name>" directly under the title, same color, smaller | None |
| Subtitle (future work) | A quote from the character, centered above the "Characters" label, white with a black outline | None |
| Character | Real avatar of the character, filling the door, close camera. The intro starts small and pushes in (animation) | Gray blocky mannequin, far camera |
| Skins panel | Skin names differ per character (for example "Sinister, Defender, Wong" and "Blonde, S3, Punk, Curly, Olivia, Vigilante") | Same six skin names for every character |
| Carousel | Real avatar headshots, more characters than fit so it scrolls, a "?" cell at the end for a random pick | Initials, 36 characters, no random cell |
| Gamepasses | The title says some characters are gamepass characters | Not modeled |

## Decisions made without explicit guidance

- **No animation.** You chose to skip the animated part (camera push-in, title and subtitle fades). Everything here appears instantly. `ShowcaseChamber:flash()` and its tween are untouched.
- **No copyrighted content.** The 36 characters keep their original placeholder names. The music line and subtitle quote are future work, so no songs or lines from the video are used.
- **Avatars come from Roblox user ids.** A character or a single skin can set `userId`. The preview then builds that user's avatar (`Players:CreateHumanoidModelFromUserId`) and the carousel shows that user's headshot. With no `userId` the project keeps the mannequin and the initials, so nothing breaks while ids are missing. All 36 entries ship without ids.
- **Skin colors are derived.** Each skin tints from the character's accent color (the first skin is the accent, later skins lighten toward white), so the catalog only lists skin names.
- **Gamepass ownership is checked on the server.** The server publishes owned passes as player attributes (`Pass_<id>`). The client reads those attributes, shows a lock, and prompts a purchase instead of confirming. The server also rejects a locked confirm. No character ships with a `gamepassId`, because real pass ids belong to your experience.
- **Door replaced by a rift.** The door frame, keypad and picture board are removed. A glowing core with static glass shards and cracks takes their place, and the picture you gave me hangs as a flag over each blue pillar (one flag per pillar, so two in total). The glass is built from fixed wedge parts, so there is no animation.
- **Camera moves closer** (`ScreenSetup.lua`) so a standing avatar fills the view in front of the rift.
- Per Agents.md, every task ends with a fresh review subagent on the Opencode DeepSeek v4.1 Flash model. A new session each task, never resumed.

## Future work

These items from the video are intentionally not in this plan.

- **Music line.** Add a `music` string to each character, validate it in `CharacterCatalog.validate`, and show "Music - <music>" under the title in the same color (size about 26). It can also drive a song through `UiSounds`.
- **Subtitle quote.** Add a `quote` string to each character and show it centered above the "Characters" label, white with a 2 px outline. It needs the carousel bar height, so expose `CarouselLayout.barHeight` and position the label at `-(barHeight + 44)` from the bottom.
- **Animated intro.** Camera push-in and title fades. This needs your approval under Agents.md.
- **Real content.** Real `userId` values for the 36 characters, real gamepass ids, and portrait assets.

## File Structure

```
Roblox/
  tests/
    shim.luau                  # MODIFY Color3 gets :Lerp and .new
    catalog_test.luau          # MODIFY new field checks
    state_test.luau            # MODIFY lock + random checks
    rift_test.luau             # NEW    rift shard and crack layout checks
  src/
    shared/
      CharacterCatalog.lua     # MODIFY new fields, per-character skins, isLocked, stricter validate
      SelectionState.lua       # MODIFY ownedPasses, isSelectedLocked, selectRandom
      RiftLayout.lua           # NEW    deterministic shard and crack positions
    server/
      Entitlements.lua         # NEW    gamepass ownership + attributes
      init.server.lua          # MODIFY publish passes, reject locked confirms
    client/
      Theme.lua                # unchanged
      IntroOverlay.lua         # NEW    character name title
      Portraits.lua            # NEW    cached avatar headshots
      PreviewRig.lua           # NEW    avatar model shown in the door
      Carousel.lua             # MODIFY random cell, lock badge, headshots
      SelectionUI.lua          # MODIFY adds IntroOverlay, setIntro, setLocked
      ShowcaseChamber.lua      # MODIFY rebuilt: rift instead of the door, pillar flags, showCharacter
      ScreenSetup.lua          # MODIFY closer camera
      init.client.lua          # MODIFY controller wiring
```

Run all headless tests from the repo root with `lune run tests/run`. Build check is `rojo build default.project.json -o out.rbxmx` (expected `Built project to out.rbxmx`). Studio checks use `rojo serve default.project.json`, **Connect** in the Rojo plugin, then **Play**.

---

### Task 1: Catalog data model (test-first)

Adds per-character skins, optional `userId` and optional `gamepassId`.

**Files:**
- Modify: `tests/shim.luau`, `tests/catalog_test.luau`, `src/shared/CharacterCatalog.lua`

- [ ] **Step 1: Replace `tests/shim.luau`**

The catalog now calls `Color3:Lerp` and `Color3.new`.

```lua
-- Minimal stand-ins for the Roblox globals the shared modules touch, so they load under lune.
local function newColor(red: number, green: number, blue: number)
	local color = { R = red, G = green, B = blue }
	function color:Lerp(other, alpha: number)
		return newColor(
			self.R + (other.R - self.R) * alpha,
			self.G + (other.G - self.G) * alpha,
			self.B + (other.B - self.B) * alpha
		)
	end
	return color
end

Color3 = {
	new = newColor,
	fromRGB = function(red: number, green: number, blue: number)
		return newColor(red / 255, green / 255, blue / 255)
	end,
}

return {}
```

- [ ] **Step 2: Add the new checks to `tests/catalog_test.luau`**

Insert this block directly above the final `print("catalog ok")` line.

```lua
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
```

- [ ] **Step 3: Run to verify it fails**

Run: `lune run tests/run`
Expected: FAIL, `detective first skin is the accent color` (the old skin pool does not start with the accent).

- [ ] **Step 4: Replace `src/shared/CharacterCatalog.lua`**

```lua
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
	userId: number?, -- Roblox user whose avatar is the preview and headshot, nil = mannequin + initials
	gamepassId: number?, -- nil = free, otherwise the pass that unlocks this character
	skins: { Skin },
}

type CharacterSpec = {
	id: string,
	name: string,
	accent: { number }, -- r, g, b
	skins: { string },
	userId: number?,
	gamepassId: number?,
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
		portrait = "",
		userId = spec.userId,
		gamepassId = spec.gamepassId,
		skins = buildSkins(accent, spec.skins),
	}
end

local CharacterCatalog = {}

-- Set userId on a character (or a skin) to use that Roblox user's avatar and headshot.
-- Set gamepassId to lock a character behind a gamepass.
CharacterCatalog.characters = {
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

return CharacterCatalog
```

- [ ] **Step 5: Update the skin name in `tests/state_test.luau`**

The old skin pool is gone, so `"Bones"` no longer exists. Replace every `"Bones"` in `tests/state_test.luau` with `"Noir"` (the detective's second skin). That is the `setSkin("Bones")` call and the three `== "Bones"` assertions.

- [ ] **Step 6: Run to verify it passes**

Run: `lune run tests/run`
Expected: `catalog ok`, `state ok`, `layout ok`, `ALL TESTS PASSED`

- [ ] **Step 7: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`. The existing client still works because `skins`, `accent` and `name` keep their shapes.

- [ ] **Step 8: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 9: Commit**

```bash
git add tests src/shared/CharacterCatalog.lua docs/superpowers/plans/assets/reference-intro-soldier-boy.jpg docs/superpowers/plans/2026-12-13-character-intro-presentation.md
git commit -m "feat: per-character skins and optional userId/gamepassId in the catalog"
```

---

### Task 2: Gamepass lock logic (test-first)

**Files:**
- Modify: `tests/catalog_test.luau`, `tests/state_test.luau`, `src/shared/CharacterCatalog.lua`, `src/shared/SelectionState.lua`

- [ ] **Step 1: Add to `tests/catalog_test.luau`** above the final `print("catalog ok")`

```lua
-- gamepass locks
local passCharacter = { gamepassId = 42 }
assert(catalog.isLocked(passCharacter, {}) == true, "locked without the pass")
assert(catalog.isLocked(passCharacter, { [42] = true }) == false, "unlocked with the pass")
assert(catalog.isLocked({}, {}) == false, "free characters are never locked")
```

- [ ] **Step 2: Add to `tests/state_test.luau`** above the final `print("state ok")`

```lua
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
```

- [ ] **Step 3: Run to verify it fails**

Run: `lune run tests/run`
Expected: FAIL, `attempt to call a nil value (field 'isLocked')`

- [ ] **Step 4: Add `isLocked` to `src/shared/CharacterCatalog.lua`**

Insert directly above `return CharacterCatalog`.

```lua
-- ownedPasses is a set of gamepass ids, [id] = true.
function CharacterCatalog.isLocked(char: { gamepassId: number? }, ownedPasses: { [number]: boolean }): boolean
	return char.gamepassId ~= nil and not ownedPasses[char.gamepassId]
end
```

- [ ] **Step 5: Extend `src/shared/SelectionState.lua`**

In `SelectionState.new`, add this line after `self.favoriteId = nil -- one favorite at a time`.

```lua
	self.ownedPasses = {} -- set of gamepass ids, [id] = true
```

Insert these methods above `return SelectionState`.

```lua
function SelectionState:setOwnedPasses(ownedPasses: { [number]: boolean })
	self.ownedPasses = ownedPasses
end

function SelectionState:isSelectedLocked(): boolean
	return self.catalog.isLocked(self:selectedCharacter(), self.ownedPasses)
end
```

- [ ] **Step 6: Run to verify it passes**

Run: `lune run tests/run`
Expected: `catalog ok`, `state ok`, `layout ok`, `ALL TESTS PASSED`

- [ ] **Step 7: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 8: Commit**

```bash
git add tests src/shared
git commit -m "feat: gamepass lock check in catalog and selection state"
```

---

### Task 3: Random pick (test-first)

**Files:**
- Modify: `tests/state_test.luau`, `src/shared/SelectionState.lua`

- [ ] **Step 1: Add to `tests/state_test.luau`** above the final `print("state ok")`

```lua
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
```

- [ ] **Step 2: Run to verify it fails**

Run: `lune run tests/run`
Expected: FAIL, `attempt to call a nil value (method 'selectRandom')`

- [ ] **Step 3: Add the method to `src/shared/SelectionState.lua`** above `return SelectionState`

```lua
-- pick(n) returns an integer in 1..n. The result is always a different character.
function SelectionState:selectRandom(pick: (number) -> number)
	local count = #self.catalog.characters
	if count < 2 then
		return
	end
	self:select(self.index + pick(count - 1))
end
```

- [ ] **Step 4: Run to verify it passes**

Run: `lune run tests/run`
Expected: `ALL TESTS PASSED`

- [ ] **Step 5: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 6: Commit**

```bash
git add tests src/shared/SelectionState.lua
git commit -m "feat: SelectionState random pick that never repeats the current character"
```


---

### Task 4: IntroOverlay (title)

The music line and subtitle quote are future work (see the Future work section).

**Files:**
- Create: `src/client/IntroOverlay.lua`
- Modify: `src/client/SelectionUI.lua`

- [ ] **Step 1: Create `src/client/IntroOverlay.lua`**

```lua
-- Big colored character name at the top-left of the screen.

local Widgets = require(script.Parent:WaitForChild("Widgets"))

local IntroOverlay = {}
IntroOverlay.__index = IntroOverlay

local TITLE_LIGHTEN = 0.25 -- titles are lightened toward white so dark accents stay readable

function IntroOverlay.new(parent: Instance)
	local self = setmetatable({}, IntroOverlay)

	self.title = Widgets.label("IntroTitle", "", 64, UDim2.new(0.34, 0, 0, 64), parent)
	self.title.Position = UDim2.new(0, 24, 0, 56)
	self.title.TextXAlignment = Enum.TextXAlignment.Left

	local stroke = self.title:FindFirstChildOfClass("UIStroke")
	stroke.Thickness = 3
	stroke.Transparency = 0
	return self
end

function IntroOverlay:show(character)
	self.title.Text = character.name
	self.title.TextColor3 = character.accent:Lerp(Color3.new(1, 1, 1), TITLE_LIGHTEN)
end

return IntroOverlay
```

- [ ] **Step 2: Wire it into `src/client/SelectionUI.lua`**

Add this line below the existing `local Carousel = require(...)` line.

```lua
local IntroOverlay = require(script.Parent:WaitForChild("IntroOverlay"))
```

In `SelectionUI.new`, add this line directly after `buildVignette(gui)`.

```lua
	self.intro = IntroOverlay.new(gui)
```

Add this method above `return SelectionUI`.

```lua
function SelectionUI:setIntro(character)
	self.intro:show(character)
end
```

- [ ] **Step 3: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`. The controller does not call `setIntro` yet, so the screen looks the same until Task 8.

- [ ] **Step 4: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 5: Commit**

```bash
git add src/client/IntroOverlay.lua src/client/SelectionUI.lua
git commit -m "feat: IntroOverlay with the character name title"
```

---

### Task 5: Carousel with random cell, lock badge and headshots

**Files:**
- Create: `src/client/Portraits.lua`
- Modify (full replacement): `src/client/Carousel.lua`
- Modify: `src/client/SelectionUI.lua`

- [ ] **Step 1: Create `src/client/Portraits.lua`**

```lua
-- Roblox avatar headshots for the carousel. Only successful loads are cached.

local Players = game:GetService("Players")

local Portraits = {}

local contentByUserId = {}

-- Yields. Returns an image content string, or nil when the headshot is not available.
function Portraits.load(userId: number): string?
	local cached = contentByUserId[userId]
	if cached then
		return cached
	end
	local ok, content, isReady = pcall(
		Players.GetUserThumbnailAsync,
		Players,
		userId,
		Enum.ThumbnailType.HeadShot,
		Enum.ThumbnailSize.Size100x100
	)
	if ok and isReady then
		contentByUserId[userId] = content
		return content
	end
	return nil
end

return Portraits
```

- [ ] **Step 2: Replace `src/client/Carousel.lua`**

```lua
-- Bottom bar: two rows of circular portraits plus a random "?" cell. Scrolls sideways when they do not fit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))
local Portraits = require(script.Parent:WaitForChild("Portraits"))
local CarouselLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarouselLayout"))

local Carousel = {}
Carousel.__index = Carousel

local LOCKED_TRANSPARENCY = 0.6

local function makeCircle(instance: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = instance
end

local function addBorder(instance: GuiObject, thickness: number, color: Color3)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = thickness
	stroke.Color = color
	stroke.Parent = instance
end

local function makeCellFrame(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	return frame
end

local function makeFace(frame: Frame): TextButton
	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, 0)
	face.BackgroundColor3 = Theme.portraitBackground
	face.AutoButtonColor = true
	face.Font = Theme.font
	face.TextScaled = true
	face.Parent = frame
	makeCircle(face)
	addBorder(face, 2, Theme.portraitBorder)
	return face
end

local function buildCell(index: number, character, parent: Instance, handlers)
	local frame = makeCellFrame("Cell_" .. character.id, parent)

	local face = makeFace(frame)
	face.Text = string.sub(character.name, 1, 1)
	face.TextColor3 = character.accent

	-- Hidden until a portrait asset or a headshot is available, so the initial shows meanwhile.
	local image = Instance.new("ImageLabel")
	image.Name = "Portrait"
	image.Size = UDim2.new(1, 0, 1, 0)
	image.BackgroundTransparency = 1
	image.Visible = false
	image.Parent = face
	makeCircle(image)
	if character.portrait ~= "" then
		image.Image = character.portrait
		image.Visible = true
	end

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = frame
	makeCircle(ring)
	addBorder(ring, 3, character.accent)

	local star = Widgets.label("FavoriteStar", "★", 18, UDim2.new(0.4, 0, 0.4, 0), frame)
	star.Font = Enum.Font.SourceSansBold
	star.TextColor3 = Theme.star
	star.Position = UDim2.new(0.62, 0, -0.1, 0)
	star.ZIndex = 3
	star.Visible = false

	local lock = Widgets.label("LockBadge", "🔒", 16, UDim2.new(0.45, 0, 0.45, 0), frame)
	lock.Font = Enum.Font.SourceSansBold
	lock.Position = UDim2.new(0.55, 0, 0.55, 0)
	lock.ZIndex = 3
	lock.Visible = false

	Widgets.onClick(face, handlers, "onCharacter", index)
	return { characterId = character.id, frame = frame, face = face, image = image, ring = ring, star = star, lock = lock }
end

local function buildRandomCell(parent: Instance, handlers): Frame
	local frame = makeCellFrame("Cell_Random", parent)
	local face = makeFace(frame)
	face.Text = "?"
	face.TextColor3 = Theme.text
	Widgets.onClick(face, handlers, "onRandom")
	return frame
end

local function placeCell(frame: Frame, index: number, layout)
	local x, y = CarouselLayout.cellPosition(index, layout)
	frame.Position = UDim2.new(0, x, 0, y)
	frame.Size = UDim2.new(0, layout.cell, 0, layout.cell)
end

function Carousel.new(parent: Instance, catalog, handlers)
	local self = setmetatable({}, Carousel)
	self.root = parent
	self.catalog = catalog
	self.selectedIndex = 1
	self.layout = nil

	self.bar = Instance.new("Frame")
	self.bar.Name = "CarouselBar"
	self.bar.AnchorPoint = Vector2.new(0, 1)
	self.bar.Position = UDim2.new(0, 0, 1, 0)
	self.bar.BackgroundColor3 = Color3.fromRGB(8, 10, 12)
	self.bar.BackgroundTransparency = 0.1
	self.bar.BorderSizePixel = 0
	self.bar.Parent = parent
	Widgets.line(self.bar)

	self.title = Widgets.label("CharactersTitle", "Characters", 20, UDim2.new(0, 220, 0, 24), parent)
	self.title.AnchorPoint = Vector2.new(0.5, 1)

	self.scroll = Instance.new("ScrollingFrame")
	self.scroll.Name = "Scroll"
	self.scroll.Size = UDim2.new(1, 0, 1, 0)
	self.scroll.BackgroundTransparency = 1
	self.scroll.BorderSizePixel = 0
	self.scroll.ScrollingDirection = Enum.ScrollingDirection.X
	self.scroll.ScrollBarThickness = 4
	self.scroll.ScrollBarImageColor3 = Theme.line
	self.scroll.Parent = self.bar

	self.cells = {}
	for i, character in catalog.characters do
		self.cells[i] = buildCell(i, character, self.scroll, handlers)
	end
	self.randomCell = buildRandomCell(self.scroll, handlers)

	self:_loadHeadshots()
	self:_layout()
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end)
	return self
end

-- Characters with a userId and no portrait asset get that user's headshot once it loads.
function Carousel:_loadHeadshots()
	for i, character in self.catalog.characters do
		if character.userId and character.portrait == "" then
			local cell = self.cells[i]
			task.spawn(function()
				local content = Portraits.load(character.userId)
				if content then
					cell.image.Image = content
					cell.image.Visible = true
				end
			end)
		end
	end
end

function Carousel:_layout()
	local cellCount = #self.catalog.characters + 1 -- the last cell is the random "?" cell
	local layout = CarouselLayout.compute(self.root.AbsoluteSize.Y, cellCount)
	self.layout = layout

	self.bar.Size = UDim2.new(1, 0, 0, layout.barHeight)
	self.title.Position = UDim2.new(0.5, 0, 1, -layout.barHeight - 4)
	self.scroll.CanvasSize = UDim2.new(0, layout.canvasWidth, 0, 0)

	local ringSize = layout.cell + 2 * layout.ringPad
	for i, cell in self.cells do
		placeCell(cell.frame, i, layout)
		cell.ring.Size = UDim2.new(0, ringSize, 0, ringSize)
		cell.ring.Position = UDim2.new(0, -layout.ringPad, 0, -layout.ringPad)
	end
	placeCell(self.randomCell, cellCount, layout)
	self:_scrollToSelected()
end

function Carousel:_scrollToSelected()
	-- AbsoluteSize is 0 until the GUI lays out, and scrolling then would jump to the canvas end.
	local viewportWidth = self.root.AbsoluteSize.X
	if viewportWidth > 0 then
		local scrollX = CarouselLayout.scrollX(self.selectedIndex, self.layout, viewportWidth)
		self.scroll.CanvasPosition = Vector2.new(scrollX, 0)
	end
end

function Carousel:setSelected(index: number)
	self.selectedIndex = index
	for i, cell in self.cells do
		cell.ring.Visible = (i == index)
	end
	self:_scrollToSelected()
end

-- characterId is nil when there is no favorite.
function Carousel:setFavoriteId(characterId: string?)
	for _, cell in self.cells do
		cell.star.Visible = (cell.characterId == characterId)
	end
end

-- lockedById maps character id to true when the character is locked.
function Carousel:setLockedCharacters(lockedById: { [string]: boolean })
	for _, cell in self.cells do
		local isLocked = lockedById[cell.characterId] == true
		cell.lock.Visible = isLocked
		cell.face.TextTransparency = if isLocked then LOCKED_TRANSPARENCY else 0
		cell.image.ImageTransparency = if isLocked then LOCKED_TRANSPARENCY else 0
	end
end

return Carousel
```

- [ ] **Step 3: Add `setLocked` to `src/client/SelectionUI.lua`**

Add this method above `return SelectionUI`.

```lua
function SelectionUI:setLocked(lockedById: { [string]: boolean })
	self.carousel:setLockedCharacters(lockedById)
end
```

- [ ] **Step 4: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 5: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 6: Commit**

```bash
git add src/client/Portraits.lua src/client/Carousel.lua src/client/SelectionUI.lua
git commit -m "feat: carousel random cell, lock badge and avatar headshots"
```

---

### Task 6: Avatar preview in the door and a closer camera

**Files:**
- Create: `src/client/PreviewRig.lua`
- Modify: `src/client/ShowcaseChamber.lua`, `src/client/ScreenSetup.lua`

- [ ] **Step 1: Create `src/client/PreviewRig.lua`**

```lua
-- Shows a Roblox user's avatar standing in front of the door. Models are built once per
-- user id and then reused. No animation, the avatar holds its default standing pose.

local Players = game:GetService("Players")

local PreviewRig = {}
PreviewRig.__index = PreviewRig

-- Anchors the model, turns it toward the camera (+Z) and stands it on the floor (y = 0).
local function prepareRig(model: Model)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	model:PivotTo(CFrame.Angles(0, math.pi, 0))
	local boxCFrame, boxSize = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() + Vector3.new(0, boxSize.Y / 2 - boxCFrame.Position.Y, 0))
end

function PreviewRig.new(parent: Instance)
	local self = setmetatable({}, PreviewRig)
	self.parent = parent
	self.rigsByUserId = {}
	self.visibleRig = nil
	self.requestId = 0
	return self
end

-- Yields while the avatar downloads. Returns nil when it cannot be loaded.
function PreviewRig:_loadRig(userId: number): Model?
	local cached = self.rigsByUserId[userId]
	if cached then
		return cached
	end

	local ok, modelOrError = pcall(Players.CreateHumanoidModelFromUserId, Players, userId)
	if not ok then
		warn("PreviewRig could not load avatar " .. userId .. ": " .. tostring(modelOrError))
		return nil
	end

	-- Two requests for the same user can overlap, keep the first model that finished.
	local existing = self.rigsByUserId[userId]
	if existing then
		modelOrError:Destroy()
		return existing
	end
	prepareRig(modelOrError)
	self.rigsByUserId[userId] = modelOrError
	return modelOrError
end

-- Replaces the visible avatar. onDone(true) means an avatar is showing,
-- onDone(false) means there is none (no userId or the download failed).
-- A newer show() call cancels the pending onDone of an older one.
function PreviewRig:show(userId: number?, onDone: (boolean) -> ())
	self.requestId += 1
	local requestId = self.requestId

	if self.visibleRig then
		self.visibleRig.Parent = nil
		self.visibleRig = nil
	end
	if not userId then
		onDone(false)
		return
	end

	task.spawn(function()
		local rig = self:_loadRig(userId)
		if requestId ~= self.requestId then
			return
		end
		if rig then
			rig.Parent = self.parent
			self.visibleRig = rig
		end
		onDone(rig ~= nil)
	end)
end

return PreviewRig
```

- [ ] **Step 2: Edit `src/client/ShowcaseChamber.lua`**

Add this line below the existing `local TweenService = game:GetService("TweenService")` line.

```lua
local PreviewRig = require(script.Parent:WaitForChild("PreviewRig"))
```

In `ShowcaseChamber.new`, replace

```lua
	self.mannequin = buildMannequin(model)
```

with

```lua
	self.mannequin = buildMannequin(model)
	self.rig = PreviewRig.new(model)
	self.shownKey = nil
```

Replace the whole `ShowcaseChamber:setSkin` function with

```lua
function ShowcaseChamber:_setMannequinVisible(visible: boolean)
	for _, part in self.mannequin do
		part.Transparency = if visible then 0 else 1
	end
end

-- Shows the character's avatar in front of the door, or the mannequin tinted with the skin
-- color when no avatar is set. Calling it again with the same character and skin does nothing.
function ShowcaseChamber:showCharacter(character, skin)
	local key = character.id .. "/" .. skin.name
	if key == self.shownKey then
		return
	end
	self.shownKey = key

	for _, part in self.mannequin do
		part.Color = skin.color
	end

	local userId = skin.userId or character.userId
	-- With a userId the mannequin stays hidden while the avatar downloads.
	self:_setMannequinVisible(userId == nil)
	self.rig:show(userId, function(avatarShown)
		self:_setMannequinVisible(not avatarShown)
	end)
end
```

- [ ] **Step 3: Move the camera closer in `src/client/ScreenSetup.lua`**

Replace the `CAMERA_CFRAME` line with

```lua
local CAMERA_CFRAME = CFrame.lookAt(Vector3.new(0, 5.4, 6.5), Vector3.new(0, 4.6, -3))
```

- [ ] **Step 4: Point the controller at the new method in `src/client/init.client.lua`**

In `refresh()`, replace

```lua
	chamber:setSkin(skin.color)
```

with

```lua
	chamber:showCharacter(state:selectedCharacter(), skin)
```

- [ ] **Step 5: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`. With no `userId` set anywhere, the mannequin shows exactly as before, tinted with the skin color, from the closer camera.

- [ ] **Step 6: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 7: Commit**

```bash
git add src/client/PreviewRig.lua src/client/ShowcaseChamber.lua src/client/ScreenSetup.lua src/client/init.client.lua
git commit -m "feat: avatar preview in the door and a closer camera"
```

---

### Task 7: Server gamepass ownership

**Files:**
- Create: `src/server/Entitlements.lua`
- Modify (full replacement): `src/server/init.server.lua`

- [ ] **Step 1: Create `src/server/Entitlements.lua`**

```lua
-- Gamepass ownership for locked characters. Owned passes are also published as player
-- attributes named Pass_<id> so the client can show locks without asking the server.

local MarketplaceService = game:GetService("MarketplaceService")

local Entitlements = {}

local ownedByPlayer = {} -- [Player] = { [gamepassId] = true }

function Entitlements.grant(player: Player, gamepassId: number)
	local owned = ownedByPlayer[player]
	if not owned then
		owned = {}
		ownedByPlayer[player] = owned
	end
	owned[gamepassId] = true
	player:SetAttribute("Pass_" .. gamepassId, true)
end

-- Yields on the first check for a pass. A failed lookup counts as not owned.
function Entitlements.owns(player: Player, gamepassId: number): boolean
	local owned = ownedByPlayer[player]
	if owned and owned[gamepassId] then
		return true
	end
	local ok, ownsPass = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, gamepassId)
	if ok and ownsPass then
		Entitlements.grant(player, gamepassId)
		return true
	end
	return false
end

function Entitlements.publish(player: Player, catalog)
	for _, character in catalog.characters do
		if character.gamepassId then
			Entitlements.owns(player, character.gamepassId)
		end
	end
end

function Entitlements.forget(player: Player)
	ownedByPlayer[player] = nil
end

return Entitlements
```

- [ ] **Step 2: Replace `src/server/init.server.lua`**

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))
local Entitlements = require(script:WaitForChild("Entitlements"))

local remote = Instance.new("RemoteEvent")
remote.Name = "ConfirmSelection"
remote.Parent = ReplicatedStorage

local function findCharacter(characterId: string)
	for _, c in catalog.characters do
		if c.id == characterId then
			return c
		end
	end
	return nil
end

remote.OnServerEvent:Connect(function(player, charId, skinName)
	if typeof(charId) ~= "string" or typeof(skinName) ~= "string" then
		return
	end
	local found = findCharacter(charId)
	if not found or not catalog.findSkin(found, skinName) then
		return
	end
	if found.gamepassId and not Entitlements.owns(player, found.gamepassId) then
		return
	end
	player:SetAttribute("chosenCharacter", charId)
	player:SetAttribute("chosenSkin", skinName)
	print(player.Name .. " chose " .. found.name .. " (" .. skinName .. ")")
end)

local function onPlayerAdded(player: Player)
	Entitlements.publish(player, catalog)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(Entitlements.forget)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamepassId, wasPurchased)
	if wasPurchased then
		Entitlements.grant(player, gamepassId)
	end
end)
```

- [ ] **Step 3: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 4: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 5: Commit**

```bash
git add src/server
git commit -m "feat: server gamepass ownership and locked-character rejection"
```

---

### Task 8: Controller wiring

Connects intro text, avatar preview, locks, owned passes and the random cell.

**Files:**
- Modify (full replacement): `src/client/init.client.lua`

- [ ] **Step 1: Replace `src/client/init.client.lua`**

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local catalog = require(shared:WaitForChild("CharacterCatalog"))
local SelectionState = require(shared:WaitForChild("SelectionState"))
catalog.validate()

local ScreenSetup = require(script:WaitForChild("ScreenSetup"))
local ShowcaseChamber = require(script:WaitForChild("ShowcaseChamber"))
local SelectionUI = require(script:WaitForChild("SelectionUI"))
local UiSounds = require(script:WaitForChild("UiSounds"))

local remote = ReplicatedStorage:WaitForChild("ConfirmSelection")
local player = Players.LocalPlayer
local random = Random.new()

ScreenSetup.start()

local chamber = ShowcaseChamber.new()
local ui = SelectionUI.new(catalog)
local sounds = UiSounds.new()
local state = SelectionState.new(catalog)

-- The server publishes owned gamepasses as Pass_<id> attributes on the player.
local function readOwnedPasses()
	local owned = {}
	for attributeName, value in player:GetAttributes() do
		local gamepassId = string.match(attributeName, "^Pass_(%d+)$")
		if gamepassId and value then
			owned[tonumber(gamepassId)] = true
		end
	end
	return owned
end

local function readLockedCharacters()
	local lockedById = {}
	for _, character in catalog.characters do
		lockedById[character.id] = catalog.isLocked(character, state.ownedPasses)
	end
	return lockedById
end

local function refresh()
	local character = state:selectedCharacter()
	local skin = state:selectedSkin()
	ui:setSelected(state.index)
	ui:setFavoriteId(state.favoriteId)
	ui:setFavorite(state:isFavoriteSelected())
	ui:setLocked(readLockedCharacters())
	ui:setIntro(character)
	ui:setSkins(character.skins)
	ui:setSelectedSkin(skin.name)
	ui:setMute(state.muted)
	sounds:setMuted(state.muted)
	chamber:showCharacter(character, skin)
end

-- Wraps a state change so every UI action plays the click and redraws.
local function clickThen(action)
	return function(argument)
		sounds:playClick()
		action(argument)
		refresh()
	end
end

ui.handlers.onCharacter = clickThen(function(index)
	state:select(index)
end)
ui.handlers.onPrev = clickThen(function()
	state:step(-1)
end)
ui.handlers.onNext = clickThen(function()
	state:step(1)
end)
ui.handlers.onRandom = clickThen(function()
	state:selectRandom(function(maxPick)
		return random:NextInteger(1, maxPick)
	end)
end)
ui.handlers.onSkin = clickThen(function(skinName)
	state:setSkin(skinName)
end)
ui.handlers.onMute = clickThen(function()
	state:toggleMute()
end)
ui.handlers.onFavorite = clickThen(function()
	state:toggleFavorite()
end)
ui.handlers.onConfirm = function()
	sounds:playClick()
	local character = state:selectedCharacter()
	if state:isSelectedLocked() then
		MarketplaceService:PromptGamePassPurchase(player, character.gamepassId)
		return
	end
	chamber:flash()
	remote:FireServer(character.id, state:selectedSkin().name)
end

local KEY_HANDLERS = {
	[Enum.KeyCode.Left] = ui.handlers.onPrev,
	[Enum.KeyCode.ButtonL1] = ui.handlers.onPrev,
	[Enum.KeyCode.Right] = ui.handlers.onNext,
	[Enum.KeyCode.ButtonR1] = ui.handlers.onNext,
	[Enum.KeyCode.Return] = ui.handlers.onConfirm,
}

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	local handler = KEY_HANDLERS[input.KeyCode]
	if handler then
		handler()
	end
end)

player.AttributeChanged:Connect(function()
	state:setOwnedPasses(readOwnedPasses())
	refresh()
end)

state:setOwnedPasses(readOwnedPasses())
refresh()
```

- [ ] **Step 2: Build and tests**

Run: `lune run tests/run` then `rojo build default.project.json -o out.rbxmx`
Expected: `ALL TESTS PASSED` and `Built project to out.rbxmx`

- [ ] **Step 3: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 4: Commit**

```bash
git add src/client/init.client.lua
git commit -m "feat: controller shows intro, avatar, locks and random pick"
```


---

### Task 9: Dimensional rift instead of the door, and pillar flags

Removes the door frame, keypad and picture board. In their place a glowing dimension core sits behind a broken-glass pattern, as if the character stepped in from another dimension. The picture becomes a flag hung over each blue pillar. The glass is built from static parts (wedge shards and thin crack lines) with fixed positions, so nothing animates.

**Files:**
- Create: `src/shared/RiftLayout.lua`, `tests/rift_test.luau`
- Modify: `tests/run.luau`
- Modify (full replacement): `src/client/ShowcaseChamber.lua`

- [ ] **Step 1: Create `tests/rift_test.luau`**

```lua
local RiftLayout = require("../src/shared/RiftLayout")

local RADIUS = 4.3
local shards = RiftLayout.shards(7, 28, RADIUS)
assert(#shards == 28, "shard count")

local quadrants = { 0, 0, 0, 0 }
for _, shard in shards do
	local distance = math.sqrt(shard.x * shard.x + shard.y * shard.y)
	assert(distance >= RADIUS * 0.85 - 1e-9 and distance <= RADIUS * 1.4 + 1e-9, "shard distance " .. distance)
	assert(shard.width >= 0.4 and shard.width <= 1.6, "shard width " .. shard.width)
	assert(shard.height >= 0.6 and shard.height <= 2, "shard height " .. shard.height)
	assert(shard.roll >= 0 and shard.roll < 360, "shard roll")
	assert(math.abs(shard.tiltX) <= 20 and math.abs(shard.tiltY) <= 20, "shard tilt")
	assert(math.abs(shard.depth) <= 0.4, "shard depth")
	local quadrant = (if shard.x >= 0 then 1 else 0) + (if shard.y >= 0 then 2 else 0) + 1
	quadrants[quadrant] += 1
end
for quadrant, total in quadrants do
	assert(total >= 1, "no shards in quadrant " .. quadrant)
end

-- same seed, same layout. different seed, different layout
local again = RiftLayout.shards(7, 28, RADIUS)
assert(again[5].x == shards[5].x and again[5].roll == shards[5].roll, "deterministic")
assert(RiftLayout.shards(8, 28, RADIUS)[5].x ~= shards[5].x, "seed changes the layout")

local cracks = RiftLayout.cracks(7, 14, RADIUS)
assert(#cracks == 14, "crack count")
for _, crack in cracks do
	assert(crack.angle >= 0 and crack.angle < 360, "crack angle")
	assert(crack.innerRadius >= RADIUS * 0.25 - 1e-9 and crack.innerRadius <= RADIUS * 0.5 + 1e-9, "crack start")
	assert(crack.outerRadius >= RADIUS and crack.outerRadius <= RADIUS * 1.4 + 1e-9, "crack end")
	assert(crack.outerRadius > crack.innerRadius, "crack has length")
end

print("rift ok")
```

- [ ] **Step 2: Add it to `tests/run.luau`**

```lua
require("./catalog_test")
require("./state_test")
require("./layout_test")
require("./rift_test")

print("ALL TESTS PASSED")
```

- [ ] **Step 3: Run to verify it fails**

Run: `lune run tests/run`
Expected: FAIL, module `../src/shared/RiftLayout` cannot be resolved.

- [ ] **Step 4: Create `src/shared/RiftLayout.lua`**

```lua
-- Deterministic positions for the broken-glass shards and cracks around the dimension rift.
-- Pure math with a seeded generator so the rift looks the same every run and runs under lune.
-- Coordinates are studs relative to the rift center, angles are degrees.

local MODULUS = 2147483647
local MULTIPLIER = 48271

local function makeRandom(seed: number): () -> number
	local state = seed % MODULUS
	if state == 0 then
		state = 1
	end
	return function(): number
		state = (state * MULTIPLIER) % MODULUS
		return state / MODULUS
	end
end

local RiftLayout = {}

-- Shards sit in a ring that straddles the rim, 0.85 to 1.4 rift radii from the center.
function RiftLayout.shards(seed: number, count: number, riftRadius: number)
	local nextRandom = makeRandom(seed)
	local shards = {}
	for index = 1, count do
		local angle = ((index - 1) + nextRandom() * 0.8) / count * 2 * math.pi
		local distance = riftRadius * (0.85 + nextRandom() * 0.55)
		table.insert(shards, {
			x = math.cos(angle) * distance,
			y = math.sin(angle) * distance,
			width = 0.4 + nextRandom() * 1.2,
			height = 0.6 + nextRandom() * 1.4,
			roll = nextRandom() * 360,
			tiltX = (nextRandom() - 0.5) * 40,
			tiltY = (nextRandom() - 0.5) * 40,
			depth = (nextRandom() - 0.5) * 0.8,
		})
	end
	return shards
end

-- Cracks run from near the center out past the rim, like lines radiating from an impact.
function RiftLayout.cracks(seed: number, count: number, riftRadius: number)
	local nextRandom = makeRandom(seed)
	local cracks = {}
	for index = 1, count do
		table.insert(cracks, {
			angle = ((index - 1) + nextRandom() * 0.8) / count * 360,
			innerRadius = riftRadius * (0.25 + nextRandom() * 0.25),
			outerRadius = riftRadius * (1 + nextRandom() * 0.4),
		})
	end
	return cracks
end

return RiftLayout
```

- [ ] **Step 5: Run to verify it passes**

Run: `lune run tests/run`
Expected: `catalog ok`, `state ok`, `layout ok`, `rift ok`, `ALL TESTS PASSED`

- [ ] **Step 6: Replace `src/client/ShowcaseChamber.lua`**

This version already includes the avatar preview from Task 6 (`PreviewRig`, `showCharacter`). The door frame, keypad and picture board are gone.

```lua
-- 3D showcase: a glowing dimension rift behind broken glass, picture flags on the pillars,
-- and the selected character standing in front. No animation, everything is static.
-- shortcut: the mannequin stands in for characters that have no userId.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PreviewRig = require(script.Parent:WaitForChild("PreviewRig"))
local RiftLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RiftLayout"))

local PORTAL_BRIGHTNESS = 6

local RIFT_CENTER = Vector3.new(0, 5, -3)
local RIFT_RADIUS = 4.3
local RIFT_SEED = 20261213
local SHARD_COUNT = 28
local CRACK_COUNT = 14

-- Picture hung over each pillar (uploaded copy of assets/portal-board.png, 405x720).
local FLAG_IMAGE_ID = "rbxassetid://121929675964482"
local FLAG_WIDTH = 2.4
local FLAG_HEIGHT = FLAG_WIDTH * 720 / 405

local DARK_STEEL = Color3.fromRGB(34, 42, 50)
local CYAN = Color3.fromRGB(30, 200, 215)
local GLASS_COLOR = Color3.fromRGB(190, 230, 255)

-- Concentric discs from the outside in. Neon plus bloom turns them into a glowing core.
local RIFT_RINGS = {
	{ scale = 1.0, color = Color3.fromRGB(90, 40, 190) },
	{ scale = 0.8, color = Color3.fromRGB(70, 120, 255) },
	{ scale = 0.55, color = Color3.fromRGB(150, 225, 255) },
	{ scale = 0.3, color = Color3.fromRGB(255, 255, 255) },
}

local ShowcaseChamber = {}
ShowcaseChamber.__index = ShowcaseChamber

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

local function addGlow(parent: Instance, color: Color3, brightness: number, range: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Parent = parent
	return light
end

local function buildWalls(model: Model)
	makePart("Floor", Vector3.new(60, 1, 60), CFrame.new(0, -0.5, 0), Color3.fromRGB(38, 44, 52), Enum.Material.Concrete, model)
	makePart("BackWall", Vector3.new(60, 24, 1), CFrame.new(0, 12, -10), Color3.fromRGB(58, 70, 80), Enum.Material.Concrete, model)
	makePart("WallBandHigh", Vector3.new(60, 1.4, 0.2), CFrame.new(0, 16, -9.4), Color3.fromRGB(22, 28, 34), Enum.Material.Metal, model)
	makePart("WallBandLow", Vector3.new(60, 0.6, 0.2), CFrame.new(0, 13.6, -9.4), Color3.fromRGB(22, 28, 34), Enum.Material.Metal, model)

	for _, x in { -12, 12 } do
		for _, y in { 3.5, 10.5 } do
			local rivet = makePart(
				"Rivet",
				Vector3.new(0.3, 0.6, 0.6),
				CFrame.new(x, y, -9.35) * CFrame.Angles(0, math.rad(90), 0),
				Color3.fromRGB(70, 90, 140), Enum.Material.Metal, model
			)
			rivet.Shape = Enum.PartType.Cylinder
		end
	end
end

-- Returns the light that ShowcaseChamber:flash() brightens.
local function buildRiftCore(model: Model): PointLight
	local innermostDisc
	for index, ring in RIFT_RINGS do
		local diameter = RIFT_RADIUS * 2 * ring.scale
		innermostDisc = makePart(
			"RiftRing" .. index,
			Vector3.new(0.1, diameter, diameter),
			CFrame.new(RIFT_CENTER + Vector3.new(0, 0, index * 0.04)) * CFrame.Angles(0, math.rad(90), 0),
			ring.color, Enum.Material.Neon, model
		)
		innermostDisc.Shape = Enum.PartType.Cylinder
	end
	return addGlow(innermostDisc, Color3.fromRGB(200, 220, 255), PORTAL_BRIGHTNESS, 40)
end

-- Triangular glass shards around the rim. A wedge's triangle lies in its Y/Z plane, so the
-- final 90 degree turn about Y puts that triangle facing the camera before the random roll and tilt.
local function buildShards(model: Model)
	for index, shard in RiftLayout.shards(RIFT_SEED, SHARD_COUNT, RIFT_RADIUS) do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "GlassShard" .. index
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.Size = Vector3.new(0.06, shard.height, shard.width)
		wedge.CFrame = CFrame.new(RIFT_CENTER + Vector3.new(shard.x, shard.y, shard.depth))
			* CFrame.Angles(0, 0, math.rad(shard.roll))
			* CFrame.Angles(math.rad(shard.tiltX), math.rad(shard.tiltY), 0)
			* CFrame.Angles(0, math.rad(90), 0)
		wedge.Color = GLASS_COLOR
		wedge.Material = Enum.Material.Glass
		wedge.Transparency = 0.35
		wedge.Reflectance = 0.15
		wedge.Parent = model
	end
end

local function buildCracks(model: Model)
	for index, crack in RiftLayout.cracks(RIFT_SEED + 1, CRACK_COUNT, RIFT_RADIUS) do
		local angle = math.rad(crack.angle)
		local length = crack.outerRadius - crack.innerRadius
		local middle = (crack.innerRadius + crack.outerRadius) / 2
		makePart(
			"GlassCrack" .. index,
			Vector3.new(length, 0.07, 0.05),
			CFrame.new(RIFT_CENTER + Vector3.new(math.cos(angle) * middle, math.sin(angle) * middle, 0.25))
				* CFrame.Angles(0, 0, angle),
			Color3.new(1, 1, 1), Enum.Material.Neon, model
		)
	end
end

local function buildPillars(model: Model)
	for _, x in { -8.8, 8.8 } do
		local tube = makePart("PillarTube", Vector3.new(0.9, 10, 0.9), CFrame.new(x, 6, -3), CYAN, Enum.Material.Neon, model)
		addGlow(tube, CYAN, 3, 24)
		makePart("PillarBase", Vector3.new(2.2, 1, 2.2), CFrame.new(x, 0.5, -3), DARK_STEEL, Enum.Material.Metal, model)
		makePart("PillarCollar", Vector3.new(1.6, 0.6, 1.6), CFrame.new(x, 8.6, -3), DARK_STEEL, Enum.Material.Metal, model)
		makePart("PillarCap", Vector3.new(1.6, 0.5, 1.6), CFrame.new(x, 11.25, -3), DARK_STEEL, Enum.Material.Metal, model)
	end
end

-- One picture flag per pillar, hung from a thin bar in front of the glowing tube.
local function buildFlags(model: Model)
	local flagCenterY = 6
	for _, x in { -8.8, 8.8 } do
		local flag = makePart(
			"PillarFlag",
			Vector3.new(FLAG_WIDTH, FLAG_HEIGHT, 0.05),
			CFrame.new(x, flagCenterY, -2.4),
			Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model
		)

		-- The camera looks down -Z, so the visible face is the Back face.
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Back
		surface.LightInfluence = 0
		surface.Parent = flag

		local image = Instance.new("ImageLabel")
		image.Size = UDim2.new(1, 0, 1, 0)
		image.BackgroundTransparency = 1
		image.Image = FLAG_IMAGE_ID
		image.Parent = surface

		makePart(
			"FlagBar",
			Vector3.new(FLAG_WIDTH + 0.4, 0.15, 0.15),
			CFrame.new(x, flagCenterY + FLAG_HEIGHT / 2 + 0.08, -2.4),
			DARK_STEEL, Enum.Material.Metal, model
		)
	end
end

local function buildMannequin(model: Model)
	local gray = Color3.fromRGB(120, 120, 130)
	local function limb(name: string, size: Vector3, position: Vector3): Part
		return makePart(name, size, CFrame.new(position), gray, Enum.Material.SmoothPlastic, model)
	end
	return {
		Head = limb("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 5.1, 0)),
		Torso = limb("Torso", Vector3.new(1.6, 2, 0.9), Vector3.new(0, 3.5, 0)),
		ArmL = limb("ArmL", Vector3.new(0.5, 1.8, 0.5), Vector3.new(-1.1, 3.6, 0)),
		ArmR = limb("ArmR", Vector3.new(0.5, 1.8, 0.5), Vector3.new(1.1, 3.6, 0)),
		LegL = limb("LegL", Vector3.new(0.6, 2.4, 0.6), Vector3.new(-0.45, 1.3, 0)),
		LegR = limb("LegR", Vector3.new(0.6, 2.4, 0.6), Vector3.new(0.45, 1.3, 0)),
	}
end

-- Dark ambient light plus bloom so the neon parts glow.
local function applyLighting()
	Lighting.Ambient = Color3.fromRGB(100, 118, 134)
	Lighting.OutdoorAmbient = Color3.fromRGB(100, 118, 134)
	Lighting.ClockTime = 0
	Lighting.Brightness = 0 -- no directional sun or moon light, only the ambient light and the chamber lights

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "ChamberBloom"
	bloom.Intensity = 0.5
	bloom.Size = 28
	bloom.Threshold = 0.9
	bloom.Parent = Lighting
end

function ShowcaseChamber.new()
	local self = setmetatable({}, ShowcaseChamber)
	local model = Instance.new("Model")
	model.Name = "SelectionChamber"

	buildWalls(model)
	self.portalLight = buildRiftCore(model)
	buildShards(model)
	buildCracks(model)
	buildPillars(model)
	buildFlags(model)
	self.mannequin = buildMannequin(model)
	self.rig = PreviewRig.new(model)
	self.shownKey = nil

	applyLighting()
	model.Parent = workspace
	self.model = model
	return self
end

function ShowcaseChamber:_setMannequinVisible(visible: boolean)
	for _, part in self.mannequin do
		part.Transparency = if visible then 0 else 1
	end
end

-- Shows the character's avatar in front of the rift, or the mannequin tinted with the skin
-- color when no avatar is set. Calling it again with the same character and skin does nothing.
function ShowcaseChamber:showCharacter(character, skin)
	local key = character.id .. "/" .. skin.name
	if key == self.shownKey then
		return
	end
	self.shownKey = key

	for _, part in self.mannequin do
		part.Color = skin.color
	end

	local userId = skin.userId or character.userId
	-- With a userId the mannequin stays hidden while the avatar downloads.
	self:_setMannequinVisible(userId == nil)
	self.rig:show(userId, function(avatarShown)
		self:_setMannequinVisible(not avatarShown)
	end)
end

function ShowcaseChamber:flash()
	self.portalLight.Brightness = PORTAL_BRIGHTNESS * 3
	local tween = TweenService:Create(self.portalLight, TweenInfo.new(0.6), { Brightness = PORTAL_BRIGHTNESS })
	tween:Play()
end

return ShowcaseChamber
```

- [ ] **Step 7: Build check**

Run: `lune run tests/run` then `rojo build default.project.json -o out.rbxmx`
Expected: `ALL TESTS PASSED` and `Built project to out.rbxmx`

- [ ] **Step 8: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 9: Commit**

```bash
git add tests src/shared/RiftLayout.lua src/client/ShowcaseChamber.lua
git commit -m "feat: broken-glass dimension rift replaces the door, picture flags on the pillars"
```

---

### Task 10: Studio verification and final review

**Files:** none unless a check fails.

- [ ] **Step 1: Headless tests**

Run: `lune run tests/run`
Expected: `catalog ok`, `state ok`, `layout ok`, `rift ok`, `ALL TESTS PASSED`

- [ ] **Step 2: Chamber, title and skins (no ids set)**

Run `rojo serve default.project.json`, connect, Play.
Expected:
- There is no door frame, keypad or picture board. A glowing core (white center, blue ring, violet edge) hangs in the middle with triangular glass shards around its rim and thin white crack lines radiating from the center past the rim. The shards look like broken glass in front of another dimension.
- Each blue pillar has the picture hung over it as a flag, upright and not mirrored, with a thin dark bar across the top. If the picture is too dark in the dim room, raise `surface.LightInfluence` in `buildFlags` or leave it at `0`.
- If the shards look like thin rectangles or are edge-on to the camera, change the last rotation in `buildShards` from `math.rad(90)` to `math.rad(-90)`.
- A large title with the character name and a thick dark outline sits top-left, colored from the character's accent.
- Clicking a different portrait, `<<` or `>>` changes the title. The Skins panel lists that character's own skins (for example Detective shows Classic, Noir, Rookie) and picking one tints the mannequin.
- The mannequin is larger on screen than before.
- The "?" cell is the last portrait. Clicking it moves to a different character every time.
- Confirm Selection brightens the core and settles back.
- No errors in Output.

- [ ] **Step 3: Avatars and headshots**

Temporarily edit the first line of `CharacterCatalog.characters` in `src/shared/CharacterCatalog.lua`, adding `userId = 156,` inside the detective spec table (user 156 is a public Roblox account). Rojo syncs it, then stop and Play again.
Expected:
- The Detective carousel cell shows that account's headshot instead of the letter D.
- The mannequin is hidden and that avatar stands in front of the rift, facing the camera, feet on the floor, upright and still.
- Clicking another character brings the mannequin back, and clicking Detective again shows the avatar immediately (cached).
- Clicking several characters quickly never leaves a stale avatar on screen.

If the avatar looks too small or too large, change the camera distance in `ScreenSetup.lua` (`6.5`), not the avatar.

- [ ] **Step 4: Gamepass lock**

Temporarily add `gamepassId = 1,` to the cadet spec table. Stop and Play again.
Expected:
- Cadet's cell shows the 🔒 badge and a faded initial. If the glyph renders as a box, change the badge text in `Carousel.lua` to `"X"`.
- Selecting Cadet and pressing Confirm Selection opens the Roblox gamepass purchase prompt and prints nothing on the server. Cancel the prompt.
- The server also rejects a locked confirm. `Entitlements.owns` in `init.server.lua` returns false for a pass the player does not own.

- [ ] **Step 5: Restore the catalog**

Remove the temporary `userId` and `gamepassId` edits.

Run: `git diff --stat`
Expected: no changes under `src/`.

- [ ] **Step 6: Whole-branch review**

Dispatch a fresh DeepSeek v4.1 Flash review subagent over `git diff 0a95a9e..HEAD`. Fix findings until it confirms.

- [ ] **Step 7: Mark this plan's checkboxes complete and commit**

```bash
git add docs/superpowers/plans
git commit -m "docs: mark character intro presentation plan complete"
```

---

## Self-review

**Spec coverage**

| Request or video element | Task |
|---|---|
| Colored name title | 4 |
| Per-character skin names | 1 |
| Avatar in front of the rift, closer camera | 6 |
| Avatar headshots in the carousel | 5 |
| "?" random cell | 3 (logic), 5 (UI), 8 (wiring) |
| Gamepass characters | 1 (data), 2 (logic), 5 (badge), 7 (server), 8 (purchase prompt) |
| Door removed, broken glass rift as if from another dimension | 9 |
| Picture as a flag over each blue pillar (two flags) | 9 |
| Music line and subtitle quote | Moved to Future work |
| Camera push-in, title and subtitle fades | Future work (animation needs approval) |

**Placeholder scan:** no TBD or TODO. Every code step has the full code. The only values left to you are real `userId` and `gamepassId` numbers, which the catalog comment explains.

**Type consistency:** `catalog.isLocked(character, ownedPasses)` (Task 2) is called by `SelectionState:isSelectedLocked` (Task 2) and by `readLockedCharacters` (Task 8). `SelectionUI:setLocked` (Task 5) forwards to `Carousel:setLockedCharacters` (Task 5). `SelectionUI:setIntro` (Task 4) forwards to `IntroOverlay:show` (Task 4). `chamber:showCharacter(character, skin)` (Task 6) is called with the same arguments in Tasks 6 and 8, and Task 9 keeps it unchanged. `PreviewRig:show(userId, onDone)` (Task 6) matches its caller in `ShowcaseChamber:showCharacter`. `RiftLayout.shards` and `RiftLayout.cracks` (Task 9) return the fields (`x`, `y`, `width`, `height`, `roll`, `tiltX`, `tiltY`, `depth`, `angle`, `innerRadius`, `outerRadius`) that `buildShards` and `buildCracks` read. `Pass_<id>` attributes are written by `Entitlements.grant` (Task 7) and read by `readOwnedPasses` (Task 8).
