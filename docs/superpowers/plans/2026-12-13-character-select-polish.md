# Character Select Visual Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bring the existing character-select screen to the look and layout of the reference screenshot: a metal sci-fi chamber with a chamfered glowing portal door, pixel-font flat UI, an Options panel with a one-at-a-time favorite star, a Skins list, and a full-width two-row circular portrait carousel with 36 characters.

**Architecture:** Pure logic (catalog, selection state, carousel layout math) lives in `src/shared` and is tested headless with lune. Client views are split into one small ModuleScript per UI region (top bar, options, skins, carousel) built from shared `Theme` and `Widgets` helpers. `SelectionUI` composes them and keeps the public API the controller already uses. `init.client.lua` stays the single state-owning controller and delegates state to `SelectionState`.

**Tech Stack:** Roblox Studio (Luau), Rojo 7, lune 0.11 (headless tests), git.

**Reference screenshot:** `docs/superpowers/plans/assets/reference-select-screen.jpg`

**Builds on:** `docs/superpowers/plans/2026-12-13-character-select.md` (tasks 1-7 done, committed through `0369fb0`).

---

## Gap analysis (current vs reference)

| Area | Current | Reference |
|---|---|---|
| Carousel | 12 characters, 8 columns, 96px square-ish cells, row-major | 36 characters, 18 columns, small circular portraits, spans full width, black bar with a top line |
| Selection ring | Accent ring, scrolls into view | Large pale ring around the selected portrait |
| Top bar | Three boxed buttons | Flat pixel-font `<<  Confirm Selection  >>` over a dim plate |
| Options panel | Two boxed toggle buttons ("Favorite: Off", "Mute: Off") | Star icon, "Favorite Selected", "(One at a time)" hint, divider lines, "Mute-On" |
| Skins panel | 2-column button grid | Tall dark panel, header with underline, list rows |
| Font | Code / GothamBold | Pixel font (Enum.Font.Arcade) |
| Chamber | Flat white rectangle, two thin pillars, blank wall | Chamfered metal door frame, chamfered glowing portal, keypad, pillars with base and collar, wall bands, rivets, bloom |
| Screen dim | None | Dark vignette over the whole scene |
| Favorite | Boolean toggle with no effect | One favorite at a time, star shown on that portrait |
| Mute | Label only | Silences UI sounds |
| Input | Mouse only | Mouse plus arrow keys, Return, L1/R1 |
| Pending work | Avatar-hiding and camera code sits uncommitted inside `init.client.lua` | Own module |

## Decisions made without explicit guidance

- No tweens or animation are added anywhere (Agents.md restricts animation work). The existing `ShowcaseChamber:flash()` tween stays untouched.
- Real portrait images and the real-franchise characters in the screenshot are not recreated. The catalog gets 24 original placeholder characters and portraits stay initials until `rbxassetid://` ids are pasted into `portrait`.
- The carousel fills column by column (index 1 top, index 2 below it, index 3 next column) so `<<` / `>>` walk left to right across the screen.
- "Mute-On" means audio is muted. The label shows the current state.
- Favorite is session-only. Saving it needs a DataStore, which is out of scope.
- Click sound uses `rbxasset://sounds/button.wav` as a built-in placeholder. Task 10 checks that it loads in Studio.
- After every task, a fresh review subagent on the model named in Agents.md (Opencode DeepSeek v4.1 Flash) reviews the diff. A new session each task, never resumed. Repeat until it confirms.

## File Structure

```
Roblox/
  tests/
    shim.luau                       # NEW  Color3 stand-in so shared modules load under lune
    run.luau                        # NEW  requires every *_test file, prints ALL TESTS PASSED
    catalog_test.luau               # NEW
    state_test.luau                 # NEW
    layout_test.luau                # NEW
  src/
    shared/
      CharacterCatalog.lua          # MODIFY 36 characters, unique-id validation
      SelectionState.lua            # NEW    pure state (index, skins, mute, one favorite)
      CarouselLayout.lua            # NEW    pure layout math for the two-row carousel
    client/
      init.client.lua               # MODIFY slim controller using SelectionState, keyboard input
      ScreenSetup.lua               # NEW    hide avatar + lock camera (extracted from init.client.lua)
      Theme.lua                     # NEW    fonts and colors
      Widgets.lua                   # NEW    label, textButton, line, panel, onClick
      TopBar.lua                    # NEW    << Confirm Selection >>
      OptionsPanel.lua              # NEW    favorite star + mute
      SkinsPanel.lua                # NEW    skin list
      Carousel.lua                  # NEW    circular portrait carousel
      SelectionUI.lua               # MODIFY composes the regions + vignette, same public API
      ShowcaseChamber.lua           # MODIFY rebuilt chamber
      UiSounds.lua                  # NEW    click sound + mute group
      Tests.client.lua              # unchanged
```

Run all headless tests from the repo root with `lune run tests/run`. Build check is `rojo build default.project.json -o out.rbxmx` (expected output `Built project to out.rbxmx`). Studio checks use `rojo serve default.project.json`, **Connect** in the Rojo plugin, then **Play**.

---

### Task 1: Extract avatar hiding and camera lock into ScreenSetup

The uncommitted code in `src/client/init.client.lua` (lines 11-80) hides the real avatar and locks the camera. It moves into its own module so the controller shrinks, then both are committed together.

**Files:**
- Create: `src/client/ScreenSetup.lua`
- Modify: `src/client/init.client.lua`

- [ ] **Step 1: Create `src/client/ScreenSetup.lua`**

```lua
-- Keeps the real avatar out of the showcase and holds the camera on the chamber.
-- The engine spawns the avatar at the origin, which lands inside the chamber on
-- top of the mannequin preview, so the avatar is hidden and frozen. The engine
-- re-adds accessories and clothing after CharacterAdded fires, so descendants
-- are hidden as they appear as well as in the initial sweep.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CAMERA_CFRAME = CFrame.lookAt(Vector3.new(0, 6, 12), Vector3.new(0, 4, -3))

local ScreenSetup = {}

local activeHideConnection = nil

local function hideDescendant(descendant: Instance)
	if descendant:IsA("BasePart") then
		descendant.Transparency = 1
		descendant.CastShadow = false
	elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Trail") or descendant:IsA("Beam")
		or descendant:IsA("BillboardGui") or descendant:IsA("SurfaceGui") then
		descendant.Enabled = false
	end
end

local function hideCharacter(character: Model)
	if activeHideConnection then
		activeHideConnection:Disconnect()
	end
	-- Connect before the sweep so parts added mid-sweep are still caught.
	activeHideConnection = character.DescendantAdded:Connect(hideDescendant)
	for _, descendant in character:GetDescendants() do
		hideDescendant(descendant)
	end
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if root then
		root.Anchored = true
	end
	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.WalkSpeed = 0
	end
end

-- The camera module resets CameraType to Custom when the character spawns, so
-- the lock is re-applied every frame instead of once.
local function lockCamera()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.CFrame = CAMERA_CFRAME
end

function ScreenSetup.start()
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(hideCharacter)
	if player.Character then
		task.spawn(hideCharacter, player.Character)
	end
	RunService.RenderStepped:Connect(lockCamera)
end

return ScreenSetup
```

- [ ] **Step 2: Replace the top of `src/client/init.client.lua`**

Delete everything above the line `local chamber = ShowcaseChamber.new()` and put this in its place (the rest of the file stays for now):

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))
catalog.validate()

local ScreenSetup = require(script:WaitForChild("ScreenSetup"))
local ShowcaseChamber = require(script:WaitForChild("ShowcaseChamber"))
local SelectionUI = require(script:WaitForChild("SelectionUI"))

local remote = ReplicatedStorage:WaitForChild("ConfirmSelection")

ScreenSetup.start()

```

- [ ] **Step 3: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 4: Studio check**

Run `rojo serve default.project.json`, connect, Play.
Expected: same behavior as before the extraction. The real avatar is invisible, the camera sits in front of the portal and stays there after respawn (reset character from the menu), no errors in Output.

- [ ] **Step 5: Review**

Dispatch a fresh DeepSeek v4.1 Flash review subagent on `git diff` for the two files. Fix findings until it confirms.

- [ ] **Step 6: Commit**

```bash
git add src/client/ScreenSetup.lua src/client/init.client.lua
git commit -m "refactor: extract avatar hiding and camera lock into ScreenSetup"
```

---

### Task 2: Test harness and 36-character catalog (test-first)

**Files:**
- Create: `tests/shim.luau`, `tests/run.luau`, `tests/catalog_test.luau`
- Modify: `src/shared/CharacterCatalog.lua`

- [ ] **Step 1: Create `tests/shim.luau`**

```lua
-- Minimal stand-in for the Roblox global the shared modules touch, so they load under lune.
Color3 = {
	fromRGB = function(r, g, b)
		return { R = r / 255, G = g / 255, B = b / 255 }
	end,
}

return {}
```

- [ ] **Step 2: Create `tests/catalog_test.luau`**

```lua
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
```

- [ ] **Step 3: Create `tests/run.luau`**

```lua
require("./catalog_test")

print("ALL TESTS PASSED")
```

- [ ] **Step 4: Run the test to verify it fails**

Run: `lune run tests/run`
Expected: FAIL with `expected 36 characters, got 12`

- [ ] **Step 5: Replace `src/shared/CharacterCatalog.lua` with**

```lua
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
```

- [ ] **Step 6: Run the test to verify it passes**

Run: `lune run tests/run`
Expected: `catalog ok` then `ALL TESTS PASSED`

- [ ] **Step 7: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 8: Commit**

```bash
git add tests src/shared/CharacterCatalog.lua
git commit -m "feat: lune test harness and 36-character catalog with unique-id validation"
```

---

### Task 3: SelectionState (test-first)

Moves state out of the controller into a pure module. Adds the one-at-a-time favorite.

**Files:**
- Create: `tests/state_test.luau`, `src/shared/SelectionState.lua`
- Modify: `tests/run.luau`

- [ ] **Step 1: Create `tests/state_test.luau`**

```lua
require("./shim")
local catalog = require("../src/shared/CharacterCatalog")
local SelectionState = require("../src/shared/SelectionState")

local count = #catalog.characters
local state = SelectionState.new(catalog)

-- index
assert(state.index == 1, "starts on the first character")
state:step(-1)
assert(state.index == count, "step back wraps to the last character")
state:step(1)
assert(state.index == 1, "step forward wraps to the first character")
state:select(5)
assert(state.index == 5, "select sets the index")
state:select(count + 2)
assert(state.index == 2, "select wraps past the end")
assert(state:selectedCharacter().id == "cadet", "selectedCharacter follows the index")

-- skins are remembered per character
state:select(1)
assert(state:selectedSkin().name == catalog.characters[1].skins[1].name, "default skin is the first")
state:setSkin("Bones")
assert(state:selectedSkin().name == "Bones", "setSkin applies")
state:select(2)
assert(state:selectedSkin().name == catalog.characters[2].skins[1].name, "other character keeps its default")
state:select(1)
assert(state:selectedSkin().name == "Bones", "first character remembers its skin")
state:setSkin("not-a-skin")
assert(state:selectedSkin().name == "Bones", "unknown skin names are ignored")

-- favorite: one at a time
assert(state.favoriteId == nil, "no favorite at start")
state:select(1)
state:toggleFavorite()
assert(state.favoriteId == "detective", "favorite set")
assert(state:isFavoriteSelected(), "selected character is the favorite")
state:select(2)
assert(not state:isFavoriteSelected(), "other character is not the favorite")
state:toggleFavorite()
assert(state.favoriteId == "cadet", "new favorite replaces the old one")
state:select(1)
assert(not state:isFavoriteSelected(), "old favorite is cleared")
state:select(2)
state:toggleFavorite()
assert(state.favoriteId == nil, "toggling the favorite again clears it")

-- mute
assert(state.muted == false, "unmuted at start")
state:toggleMute()
assert(state.muted == true, "mute toggles on")
state:toggleMute()
assert(state.muted == false, "mute toggles off")

print("state ok")
```

- [ ] **Step 2: Add it to `tests/run.luau`**

```lua
require("./catalog_test")
require("./state_test")

print("ALL TESTS PASSED")
```

- [ ] **Step 3: Run to verify it fails**

Run: `lune run tests/run`
Expected: FAIL, module `../src/shared/SelectionState` not found.

- [ ] **Step 4: Create `src/shared/SelectionState.lua`**

```lua
-- Selection state for the character-select screen. Pure data with no instances,
-- so it runs under lune as well as in Studio. The catalog is injected.

local SelectionState = {}
SelectionState.__index = SelectionState

function SelectionState.new(catalog)
	local self = setmetatable({}, SelectionState)
	self.catalog = catalog
	self.index = 1
	self.skinByCharacter = {} -- [characterId] = skinName
	self.muted = false
	self.favoriteId = nil -- one favorite at a time
	return self
end

function SelectionState:selectedCharacter()
	return self.catalog.characters[self.index]
end

function SelectionState:select(index: number)
	self.index = self.catalog.wrapIndex(index, #self.catalog.characters)
end

function SelectionState:step(direction: number)
	self.index = self.catalog.nextIndex(self.index, direction)
end

function SelectionState:selectedSkin()
	local character = self:selectedCharacter()
	local chosenName = self.skinByCharacter[character.id]
	return (chosenName and self.catalog.findSkin(character, chosenName)) or character.skins[1]
end

function SelectionState:setSkin(skinName: string)
	local character = self:selectedCharacter()
	if self.catalog.findSkin(character, skinName) then
		self.skinByCharacter[character.id] = skinName
	end
end

function SelectionState:toggleMute()
	self.muted = not self.muted
end

function SelectionState:toggleFavorite()
	local characterId = self:selectedCharacter().id
	self.favoriteId = if self.favoriteId == characterId then nil else characterId
end

function SelectionState:isFavoriteSelected(): boolean
	return self.favoriteId == self:selectedCharacter().id
end

return SelectionState
```

- [ ] **Step 5: Run to verify it passes**

Run: `lune run tests/run`
Expected: `catalog ok`, `state ok`, `ALL TESTS PASSED`

- [ ] **Step 6: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 7: Commit**

```bash
git add tests src/shared/SelectionState.lua
git commit -m "feat: SelectionState with per-character skins and one-at-a-time favorite"
```

---

### Task 4: CarouselLayout (test-first)

Pure math for the two-row carousel. At the reference's 1280x591 it gives 50px cells, a 10px gap and an 18-column canvas that fits the screen. Taller screens grow the cells, narrower ones scroll.

**Files:**
- Create: `tests/layout_test.luau`, `src/shared/CarouselLayout.lua`
- Modify: `tests/run.luau`

- [ ] **Step 1: Create `tests/layout_test.luau`**

```lua
local CarouselLayout = require("../src/shared/CarouselLayout")

-- Reference size, 1280x591 with 36 characters
local layout = CarouselLayout.compute(591, 36)
assert(layout.barHeight == 130, "barHeight " .. layout.barHeight)
assert(layout.gap == 10, "gap " .. layout.gap)
assert(layout.cell == 50, "cell " .. layout.cell)
assert(layout.columns == 18, "columns " .. layout.columns)
assert(layout.ringPad == 5, "ringPad " .. layout.ringPad)
assert(layout.canvasWidth == 1090, "canvasWidth " .. layout.canvasWidth)

-- Tall screen grows the cells
local tall = CarouselLayout.compute(1080, 36)
assert(tall.barHeight == 237 and tall.gap == 18 and tall.cell == 91, "tall layout")
assert(tall.canvasWidth == 1980, "tall canvasWidth " .. tall.canvasWidth)

-- Short screen clamps the bar height
local short = CarouselLayout.compute(300, 36)
assert(short.barHeight == 120 and short.cell == 46, "short layout")

-- Odd counts round the column count up
assert(CarouselLayout.compute(591, 5).columns == 3, "odd count columns")

-- Cells fill column by column
local x, y = CarouselLayout.cellPosition(1, layout)
assert(x == 10 and y == 10, "cell 1")
x, y = CarouselLayout.cellPosition(2, layout)
assert(x == 10 and y == 70, "cell 2 sits under cell 1")
x, y = CarouselLayout.cellPosition(3, layout)
assert(x == 70 and y == 10, "cell 3 starts the next column")
x, y = CarouselLayout.cellPosition(36, layout)
assert(x == 1030 and y == 70, "cell 36")

-- Scroll target centers the cell and stays inside the canvas
assert(CarouselLayout.scrollX(1, layout, 800) == 0, "first cell clamps to 0")
assert(CarouselLayout.scrollX(36, layout, 800) == 290, "last cell clamps to the canvas end")
assert(CarouselLayout.scrollX(19, layout, 400) == 375, "middle cell is centered")
assert(CarouselLayout.scrollX(36, layout, 1280) == 0, "no scroll when the canvas fits")

print("layout ok")
```

- [ ] **Step 2: Add it to `tests/run.luau`**

```lua
require("./catalog_test")
require("./state_test")
require("./layout_test")

print("ALL TESTS PASSED")
```

- [ ] **Step 3: Run to verify it fails**

Run: `lune run tests/run`
Expected: FAIL, module `../src/shared/CarouselLayout` not found.

- [ ] **Step 4: Create `src/shared/CarouselLayout.lua`**

```lua
-- Pure layout math for the two-row character carousel. No instances.

local ROWS = 2

local CarouselLayout = {}

function CarouselLayout.compute(viewportHeight: number, count: number)
	local barHeight = math.clamp(math.floor(viewportHeight * 0.22), 120, 240)
	local gap = math.max(6, math.floor(barHeight * 0.08))
	local cell = math.floor((barHeight - gap * (ROWS + 1)) / ROWS)
	local columns = math.ceil(count / ROWS)
	return {
		barHeight = barHeight,
		gap = gap,
		cell = cell,
		columns = columns,
		ringPad = math.floor(gap / 2), -- the selection ring grows into the gap
		canvasWidth = columns * (cell + gap) + gap,
	}
end

-- Top-left corner of a 1-based cell index. Cells fill column by column.
function CarouselLayout.cellPosition(index: number, layout): (number, number)
	local column = math.floor((index - 1) / ROWS)
	local row = (index - 1) % ROWS
	return layout.gap + column * (layout.cell + layout.gap), layout.gap + row * (layout.cell + layout.gap)
end

-- Horizontal scroll that centers a cell, clamped to the canvas.
function CarouselLayout.scrollX(index: number, layout, viewportWidth: number): number
	local cellX = CarouselLayout.cellPosition(index, layout)
	local target = cellX + layout.cell / 2 - viewportWidth / 2
	local maxScroll = math.max(0, layout.canvasWidth - viewportWidth)
	return math.clamp(target, 0, maxScroll)
end

return CarouselLayout
```

- [ ] **Step 5: Run to verify it passes**

Run: `lune run tests/run`
Expected: `catalog ok`, `state ok`, `layout ok`, `ALL TESTS PASSED`

- [ ] **Step 6: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 7: Commit**

```bash
git add tests src/shared/CarouselLayout.lua
git commit -m "feat: CarouselLayout pure layout math"
```


---

### Task 5: Theme and Widgets

Shared look (pixel font, colors) and small builders so the four regions do not repeat styling code.

**Files:**
- Create: `src/client/Theme.lua`, `src/client/Widgets.lua`

- [ ] **Step 1: Create `src/client/Theme.lua`**

```lua
-- Fonts and colors shared by every selection-screen region.
return {
	font = Enum.Font.Arcade,
	text = Color3.fromRGB(235, 240, 245),
	mutedText = Color3.fromRGB(150, 160, 170),
	panel = Color3.fromRGB(12, 16, 20),
	panelTransparency = 0.3,
	line = Color3.fromRGB(200, 210, 215),
	cyan = Color3.fromRGB(120, 240, 235),
	star = Color3.fromRGB(255, 200, 60),
	portraitBackground = Color3.fromRGB(26, 30, 36),
	portraitBorder = Color3.fromRGB(8, 10, 12),
}
```

- [ ] **Step 2: Create `src/client/Widgets.lua`**

```lua
-- Small builders for the flat pixel-font look used across the selection screen.

local Theme = require(script.Parent:WaitForChild("Theme"))

local Widgets = {}

local function styleText(label, text: string, maxTextSize: number)
	label.Text = text
	label.Font = Theme.font
	label.TextColor3 = Theme.text
	label.TextScaled = true
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0

	local sizeLimit = Instance.new("UITextSizeConstraint")
	sizeLimit.MaxTextSize = maxTextSize
	sizeLimit.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.3
	stroke.Parent = label
end

function Widgets.label(name: string, text: string, maxTextSize: number, size: UDim2, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	styleText(label, text, maxTextSize)
	label.Parent = parent
	return label
end

function Widgets.textButton(name: string, text: string, maxTextSize: number, size: UDim2, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = size
	button.AutoButtonColor = false
	styleText(button, text, maxTextSize)
	button.Parent = parent
	return button
end

-- Thin horizontal divider, full width of its parent. Callers set Position or LayoutOrder.
function Widgets.line(parent: Instance): Frame
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.Size = UDim2.new(1, 0, 0, 2)
	line.BackgroundColor3 = Theme.line
	line.BackgroundTransparency = 0.5
	line.BorderSizePixel = 0
	line.Parent = parent
	return line
end

function Widgets.panel(name: string, size: UDim2, position: UDim2, parent: Instance): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Size = size
	panel.Position = position
	panel.BackgroundColor3 = Theme.panel
	panel.BackgroundTransparency = Theme.panelTransparency
	panel.BorderSizePixel = 0
	panel.Parent = parent
	return panel
end

-- Calls handlers[handlerName](argument) when the button is clicked. Handlers are
-- looked up at click time because the controller assigns them after the UI is built.
function Widgets.onClick(button: GuiButton, handlers, handlerName: string, argument: any?)
	button.MouseButton1Click:Connect(function()
		local handler = handlers[handlerName]
		if handler then
			handler(argument)
		end
	end)
end

return Widgets
```

- [ ] **Step 3: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 4: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 5: Commit**

```bash
git add src/client/Theme.lua src/client/Widgets.lua
git commit -m "feat: shared Theme and Widgets for the pixel-font UI"
```

---

### Task 6: TopBar, OptionsPanel, SkinsPanel

These modules are wired into the screen in Task 8, so this task only needs the build check.

**Files:**
- Create: `src/client/TopBar.lua`, `src/client/OptionsPanel.lua`, `src/client/SkinsPanel.lua`

- [ ] **Step 1: Create `src/client/TopBar.lua`**

```lua
-- "<<  Confirm Selection  >>" across the top of the screen.

local Widgets = require(script.Parent:WaitForChild("Widgets"))

local TopBar = {}
TopBar.__index = TopBar

local ARROW_WIDTH = 60

function TopBar.new(parent: Instance, handlers)
	local self = setmetatable({}, TopBar)

	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.Size = UDim2.new(0, 480, 0, 40)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 12)
	bar.BackgroundTransparency = 1
	bar.Parent = parent

	local prevButton = Widgets.textButton("Prev", "<<", 28, UDim2.new(0, ARROW_WIDTH, 1, 0), bar)

	local nextButton = Widgets.textButton("Next", ">>", 28, UDim2.new(0, ARROW_WIDTH, 1, 0), bar)
	nextButton.AnchorPoint = Vector2.new(1, 0)
	nextButton.Position = UDim2.new(1, 0, 0, 0)

	local plate = Widgets.panel(
		"ConfirmPlate",
		UDim2.new(1, -2 * (ARROW_WIDTH + 10), 1, 0),
		UDim2.new(0, ARROW_WIDTH + 10, 0, 0),
		bar
	)
	self.confirmButton = Widgets.textButton("Confirm", "Confirm Selection", 26, UDim2.new(1, 0, 1, 0), plate)

	Widgets.onClick(prevButton, handlers, "onPrev")
	Widgets.onClick(nextButton, handlers, "onNext")
	Widgets.onClick(self.confirmButton, handlers, "onConfirm")
	return self
end

return TopBar
```

- [ ] **Step 2: Create `src/client/OptionsPanel.lua`**

```lua
-- Left panel: favorite star (one favorite at a time) and mute toggle.

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local OptionsPanel = {}
OptionsPanel.__index = OptionsPanel

function OptionsPanel.new(parent: Instance, handlers)
	local self = setmetatable({}, OptionsPanel)

	local panel = Widgets.panel("OptionsPanel", UDim2.new(0, 160, 0, 0), UDim2.new(0, 40, 0.5, 0), parent)
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.AutomaticSize = Enum.AutomaticSize.Y

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	local header = Widgets.label("Header", "Options", 22, UDim2.new(1, 0, 0, 26), panel)
	header.LayoutOrder = 1
	Widgets.line(panel).LayoutOrder = 2

	local favoriteBlock = Instance.new("Frame")
	favoriteBlock.Name = "FavoriteBlock"
	favoriteBlock.Size = UDim2.new(1, 0, 0, 84)
	favoriteBlock.BackgroundTransparency = 1
	favoriteBlock.LayoutOrder = 3
	favoriteBlock.Parent = panel

	-- Source Sans carries the star glyph, the pixel font may not.
	self.star = Widgets.label("Star", "★", 24, UDim2.new(1, 0, 0, 24), favoriteBlock)
	self.star.Font = Enum.Font.SourceSansBold

	self.favoriteButton = Widgets.textButton("Favorite", "Favorite Selected", 20, UDim2.new(1, 0, 0, 40), favoriteBlock)
	self.favoriteButton.Position = UDim2.new(0, 0, 0, 26)
	self.favoriteButton.TextWrapped = true

	local hint = Widgets.label("Hint", "(One at a time)", 12, UDim2.new(1, 0, 0, 14), favoriteBlock)
	hint.Position = UDim2.new(0, 0, 0, 70)
	hint.TextColor3 = Theme.mutedText

	Widgets.line(panel).LayoutOrder = 4

	self.muteButton = Widgets.textButton("Mute", "Mute-Off", 20, UDim2.new(1, 0, 0, 32), panel)
	self.muteButton.LayoutOrder = 5

	Widgets.line(panel).LayoutOrder = 6

	Widgets.onClick(self.favoriteButton, handlers, "onFavorite")
	Widgets.onClick(self.muteButton, handlers, "onMute")

	self:setFavorite(false)
	return self
end

-- on = the selected character is the current favorite
function OptionsPanel:setFavorite(on: boolean)
	self.star.TextColor3 = if on then Theme.star else Theme.mutedText
end

function OptionsPanel:setMute(on: boolean)
	self.muteButton.Text = if on then "Mute-On" else "Mute-Off"
end

return OptionsPanel
```

- [ ] **Step 3: Create `src/client/SkinsPanel.lua`**

```lua
-- Right panel: list of skins for the selected character.

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local SkinsPanel = {}
SkinsPanel.__index = SkinsPanel

local SELECTED_ROW_COLOR = Color3.fromRGB(30, 70, 75)

function SkinsPanel.new(parent: Instance, handlers)
	local self = setmetatable({}, SkinsPanel)
	self.handlers = handlers
	self.rows = {} -- [skinName] = TextButton
	self.lastSkins = nil

	local panel = Widgets.panel("SkinsPanel", UDim2.new(0, 170, 0, 250), UDim2.new(1, -40, 0.5, 0), parent)
	panel.AnchorPoint = Vector2.new(1, 0.5)

	local header = Widgets.label("Header", "Skins", 22, UDim2.new(1, -16, 0, 26), panel)
	header.Position = UDim2.new(0, 8, 0, 8)

	local underline = Widgets.line(panel)
	underline.Size = UDim2.new(1, -16, 0, 2)
	underline.Position = UDim2.new(0, 8, 0, 38)

	self.list = Instance.new("ScrollingFrame")
	self.list.Name = "SkinList"
	self.list.Size = UDim2.new(1, -16, 1, -56)
	self.list.Position = UDim2.new(0, 8, 0, 48)
	self.list.BackgroundTransparency = 1
	self.list.BorderSizePixel = 0
	self.list.ScrollBarThickness = 4
	self.list.CanvasSize = UDim2.new(0, 0, 0, 0)
	self.list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	self.list.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = self.list

	return self
end

function SkinsPanel:setSkins(skins)
	if self.lastSkins == skins then
		return
	end
	self.lastSkins = skins
	for _, row in self.rows do
		row:Destroy()
	end
	self.rows = {}
	for i, skin in skins do
		local row = Widgets.textButton("Skin_" .. skin.name, skin.name, 18, UDim2.new(1, -8, 0, 30), self.list)
		row.LayoutOrder = i
		row.BackgroundColor3 = SELECTED_ROW_COLOR
		Widgets.onClick(row, self.handlers, "onSkin", skin.name)
		self.rows[skin.name] = row
	end
end

function SkinsPanel:setSelectedSkin(name: string)
	for rowName, row in self.rows do
		local isSelected = rowName == name
		row.BackgroundTransparency = if isSelected then 0.5 else 1
		row.TextColor3 = if isSelected then Theme.cyan else Theme.text
	end
end

return SkinsPanel
```

- [ ] **Step 4: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 5: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 6: Commit**

```bash
git add src/client/TopBar.lua src/client/OptionsPanel.lua src/client/SkinsPanel.lua
git commit -m "feat: TopBar, OptionsPanel and SkinsPanel regions"
```

---

### Task 7: Carousel

36 circular portraits in two rows, a larger ring on the selected one, a star badge on the favorite, and a bar that resizes with the screen.

**Files:**
- Create: `src/client/Carousel.lua`

- [ ] **Step 1: Create `src/client/Carousel.lua`**

```lua
-- Bottom bar: two rows of circular portraits that scroll sideways when they do not fit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))
local CarouselLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarouselLayout"))

local Carousel = {}
Carousel.__index = Carousel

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

local function buildCell(index: number, character, parent: Instance, handlers)
	local frame = Instance.new("Frame")
	frame.Name = "Cell_" .. character.id
	frame.BackgroundTransparency = 1
	frame.Parent = parent

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, 0)
	face.BackgroundColor3 = Theme.portraitBackground
	face.AutoButtonColor = true
	face.Text = string.sub(character.name, 1, 1)
	face.Font = Theme.font
	face.TextScaled = true
	face.TextColor3 = character.accent
	face.Parent = frame
	makeCircle(face)
	addBorder(face, 2, Theme.portraitBorder)

	if character.portrait ~= "" then
		local image = Instance.new("ImageLabel")
		image.Size = UDim2.new(1, 0, 1, 0)
		image.BackgroundTransparency = 1
		image.Image = character.portrait
		image.Parent = face
		makeCircle(image)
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

	Widgets.onClick(face, handlers, "onCharacter", index)
	return { characterId = character.id, frame = frame, ring = ring, star = star }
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

	self:_layout()
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end)
	return self
end

function Carousel:_layout()
	local layout = CarouselLayout.compute(self.root.AbsoluteSize.Y, #self.catalog.characters)
	self.layout = layout

	self.bar.Size = UDim2.new(1, 0, 0, layout.barHeight)
	self.title.Position = UDim2.new(0.5, 0, 1, -layout.barHeight - 4)
	self.scroll.CanvasSize = UDim2.new(0, layout.canvasWidth, 0, 0)

	local ringSize = layout.cell + 2 * layout.ringPad
	for i, cell in self.cells do
		local x, y = CarouselLayout.cellPosition(i, layout)
		cell.frame.Position = UDim2.new(0, x, 0, y)
		cell.frame.Size = UDim2.new(0, layout.cell, 0, layout.cell)
		cell.ring.Size = UDim2.new(0, ringSize, 0, ringSize)
		cell.ring.Position = UDim2.new(0, -layout.ringPad, 0, -layout.ringPad)
	end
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

return Carousel
```

- [ ] **Step 2: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 3: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 4: Commit**

```bash
git add src/client/Carousel.lua
git commit -m "feat: circular two-row Carousel sized from CarouselLayout"
```

---

### Task 8: Compose the regions in SelectionUI and add the vignette

The public API the controller uses stays the same (`handlers`, `setSelected`, `setSkins`, `setSelectedSkin`, `setMute`, `setFavorite`), plus `setFavoriteId`. The existing controller keeps working, so this is the first Studio-visible step.

**Files:**
- Modify (full replacement): `src/client/SelectionUI.lua`

- [ ] **Step 1: Replace `src/client/SelectionUI.lua` with**

```lua
-- Composes the selection screen from its regions. No state ownership: the controller
-- assigns callbacks on self.handlers and pushes state via the setters below.

local Players = game:GetService("Players")

local TopBar = require(script.Parent:WaitForChild("TopBar"))
local OptionsPanel = require(script.Parent:WaitForChild("OptionsPanel"))
local SkinsPanel = require(script.Parent:WaitForChild("SkinsPanel"))
local Carousel = require(script.Parent:WaitForChild("Carousel"))

local SelectionUI = {}
SelectionUI.__index = SelectionUI

-- Darkens the whole scene, heaviest at the left and right edges.
local function buildVignette(parent: Instance)
	local dim = Instance.new("Frame")
	dim.Name = "Vignette"
	dim.Size = UDim2.new(1, 0, 1, 0)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BorderSizePixel = 0
	dim.Parent = parent

	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.85),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	gradient.Parent = dim
end

function SelectionUI.new(catalog)
	local self = setmetatable({}, SelectionUI)
	self.handlers = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "CharacterSelectGui"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.root = gui

	buildVignette(gui)
	self.topBar = TopBar.new(gui, self.handlers)
	self.options = OptionsPanel.new(gui, self.handlers)
	self.skins = SkinsPanel.new(gui, self.handlers)
	self.carousel = Carousel.new(gui, catalog, self.handlers)
	return self
end

function SelectionUI:setSelected(index: number)
	self.carousel:setSelected(index)
end

function SelectionUI:setFavoriteId(characterId: string?)
	self.carousel:setFavoriteId(characterId)
end

function SelectionUI:setFavorite(on: boolean)
	self.options:setFavorite(on)
end

function SelectionUI:setMute(on: boolean)
	self.options:setMute(on)
end

function SelectionUI:setSkins(skins)
	self.skins:setSkins(skins)
end

function SelectionUI:setSelectedSkin(name: string)
	self.skins:setSelectedSkin(name)
end

return SelectionUI
```

- [ ] **Step 2: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 3: Studio check**

Run `rojo serve default.project.json`, connect, Play. Compare with `assets/reference-select-screen.jpg`.
Expected:
- Pixel-font `<<  Confirm Selection  >>` at the top center over a dim plate.
- Options panel on the left with a gray star, "Favorite Selected", "(One at a time)", "Mute-Off", and divider lines. The star glyph renders (if it shows a box, change `Font` on the star labels in `OptionsPanel.lua` and `Carousel.lua` to `Enum.Font.GothamBold`).
- Skins panel on the right with a header underline and six rows. The first row is highlighted in cyan.
- A bottom bar with 36 round initials in two rows (18 columns at 1280x591) and a ring around the first one. Click any portrait and the ring moves. `>>` and `<<` walk left to right and wrap.
- Resize the Studio viewport and the bar height and cell size adjust.
- Favorite and Mute still toggle through the old controller and the star turns gold while Favorite is on. The portrait star badge and one-at-a-time behavior arrive in Task 10.

- [ ] **Step 4: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 5: Commit**

```bash
git add src/client/SelectionUI.lua
git commit -m "feat: compose selection UI from regions with vignette"
```


---

### Task 9: Rebuild the showcase chamber

Chamfered metal door frame, chamfered glowing portal, keypad, pillars with base and collar, wall bands, rivets and bloom. The chamfer is built from two overlapping rectangles plus a square rotated 45 degrees at each top corner, so no WedgeParts are needed. The public API (`new`, `setSkin`, `flash`) is unchanged.

**Files:**
- Modify (full replacement): `src/client/ShowcaseChamber.lua`

- [ ] **Step 1: Replace `src/client/ShowcaseChamber.lua` with**

```lua
-- 3D showcase: metal chamber with a chamfered glowing portal door, keypad, neon
-- pillars and a mannequin preview.
-- shortcut: the mannequin stands in for real character models and portal VFX.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local PORTAL_BRIGHTNESS = 6
local SQRT2 = math.sqrt(2)

local STEEL = Color3.fromRGB(150, 165, 175)
local DARK_STEEL = Color3.fromRGB(34, 42, 50)
local CYAN = Color3.fromRGB(140, 240, 235)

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

-- Rectangle with both top corners cut at 45 degrees. Returns the parts, the full-height
-- center rectangle is second. A square rotated 45 degrees centered on each cut corner
-- fills exactly the triangle that the two rectangles leave empty.
local function makeChamferedPanel(
	name: string,
	width: number,
	height: number,
	chamfer: number,
	bottomY: number,
	z: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): { Part }
	local lower = makePart(
		name .. "Lower",
		Vector3.new(width, height - chamfer, thickness),
		CFrame.new(0, bottomY + (height - chamfer) / 2, z),
		color, material, parent
	)
	local center = makePart(
		name .. "Center",
		Vector3.new(width - 2 * chamfer, height, thickness),
		CFrame.new(0, bottomY + height / 2, z),
		color, material, parent
	)
	local parts = { lower, center }
	for _, side in { -1, 1 } do
		local corner = makePart(
			name .. "Corner",
			Vector3.new(chamfer * SQRT2, chamfer * SQRT2, thickness),
			CFrame.new(side * (width / 2 - chamfer), bottomY + height - chamfer, z) * CFrame.Angles(0, 0, math.rad(45)),
			color, material, parent
		)
		table.insert(parts, corner)
	end
	return parts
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

local function buildKeypad(model: Model)
	makePart("KeypadPlate", Vector3.new(1.6, 2.2, 0.2), CFrame.new(-5.4, 5, -3), DARK_STEEL, Enum.Material.Metal, model)
	for row = 0, 3 do
		for column = -1, 1 do
			makePart(
				"KeypadKey",
				Vector3.new(0.32, 0.32, 0.05),
				CFrame.new(-5.4 + column * 0.4, 5.55 - row * 0.4, -2.88),
				CYAN, Enum.Material.Neon, model
			)
		end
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

-- Dark ambient light plus bloom so the neon parts glow like the reference.
local function applyLighting()
	Lighting.Ambient = Color3.fromRGB(46, 56, 66)
	Lighting.OutdoorAmbient = Color3.fromRGB(46, 56, 66)

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "ChamberBloom"
	bloom.Intensity = 0.8
	bloom.Size = 28
	bloom.Threshold = 0.9
	bloom.Parent = Lighting
end

function ShowcaseChamber.new()
	local self = setmetatable({}, ShowcaseChamber)
	local model = Instance.new("Model")
	model.Name = "SelectionChamber"

	buildWalls(model)
	makeChamferedPanel("DoorFrame", 13, 11, 2.5, 0, -3.6, 1, STEEL, Enum.Material.Metal, model)

	-- The portal sits 0.25 studs in front of the frame face.
	self.portalParts = makeChamferedPanel("Portal", 8.8, 8.4, 1.8, 0.8, -3, 0.3, Color3.new(1, 1, 1), Enum.Material.Neon, model)
	self.portalLight = addGlow(self.portalParts[2], Color3.fromRGB(220, 235, 255), PORTAL_BRIGHTNESS, 40)

	buildKeypad(model)
	buildPillars(model)
	self.mannequin = buildMannequin(model)

	applyLighting()
	model.Parent = workspace
	self.model = model
	return self
end

function ShowcaseChamber:setSkin(color: Color3)
	for _, part in self.mannequin do
		part.Color = color
	end
	local portalColor = color:Lerp(Color3.new(1, 1, 1), 0.85)
	for _, part in self.portalParts do
		part.Color = portalColor
	end
end

function ShowcaseChamber:flash()
	self.portalLight.Brightness = PORTAL_BRIGHTNESS * 3
	local tween = TweenService:Create(self.portalLight, TweenInfo.new(0.6), { Brightness = PORTAL_BRIGHTNESS })
	tween:Play()
end

return ShowcaseChamber
```

- [ ] **Step 2: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 3: Studio check**

Play and compare with the reference.
Expected:
- A light steel door frame with both top corners cut diagonally, and a white glowing chamfered portal inside it with a visible bloom halo.
- A cyan keypad grid on the left side of the door frame.
- Two cyan pillars outside the frame, each with a dark base, collar and cap.
- Two dark horizontal bands near the top of the back wall and four blue rivets.
- The gray mannequin stands silhouetted against the portal and tints with the selected skin. The portal tints to a very light version of the skin color.
- No gaps or notches along the diagonal edges of the frame and portal. If a gap shows, the corner square is not centered on the cut corner, so recheck the `side * (width / 2 - chamfer)` and `bottomY + height - chamfer` terms.
- The keypad and pillars are not hidden behind the vignette so heavily that they disappear. If they are, lower the `0.35` end keypoints in `SelectionUI.lua` buildVignette to `0.5`.

- [ ] **Step 4: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 5: Commit**

```bash
git add src/client/ShowcaseChamber.lua
git commit -m "feat: metal chamber with chamfered portal door, keypad, pillars and bloom"
```

---

### Task 10: UiSounds, controller on SelectionState, keyboard input

Wires favorite (one at a time, star badge), mute (silences clicks) and keyboard control.

**Files:**
- Create: `src/client/UiSounds.lua`
- Modify (full replacement): `src/client/init.client.lua`

- [ ] **Step 1: Create `src/client/UiSounds.lua`**

```lua
-- UI click sound routed through a SoundGroup so Mute can silence it.

local SoundService = game:GetService("SoundService")

local CLICK_SOUND_ID = "rbxasset://sounds/button.wav" -- built-in placeholder, swap for a custom asset id

local UiSounds = {}
UiSounds.__index = UiSounds

function UiSounds.new()
	local self = setmetatable({}, UiSounds)

	self.group = Instance.new("SoundGroup")
	self.group.Name = "SelectionAudio"
	self.group.Parent = SoundService

	self.click = Instance.new("Sound")
	self.click.Name = "Click"
	self.click.SoundId = CLICK_SOUND_ID
	self.click.SoundGroup = self.group
	self.click.Parent = SoundService
	return self
end

function UiSounds:playClick()
	self.click.TimePosition = 0
	self.click:Play()
end

function UiSounds:setMuted(muted: boolean)
	self.group.Volume = if muted then 0 else 1
end

return UiSounds
```

- [ ] **Step 2: Replace `src/client/init.client.lua` with**

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

ScreenSetup.start()

local chamber = ShowcaseChamber.new()
local ui = SelectionUI.new(catalog)
local sounds = UiSounds.new()
local state = SelectionState.new(catalog)

local function refresh()
	local skin = state:selectedSkin()
	ui:setSelected(state.index)
	ui:setFavoriteId(state.favoriteId)
	ui:setFavorite(state:isFavoriteSelected())
	ui:setSkins(state:selectedCharacter().skins)
	ui:setSelectedSkin(skin.name)
	ui:setMute(state.muted)
	sounds:setMuted(state.muted)
	chamber:setSkin(skin.color)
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
	chamber:flash()
	remote:FireServer(state:selectedCharacter().id, state:selectedSkin().name)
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

refresh()
```

- [ ] **Step 3: Build check**

Run: `rojo build default.project.json -o out.rbxmx`
Expected: `Built project to out.rbxmx`

- [ ] **Step 4: Studio check**

Play with the Output window open.
Expected:
- Clicking any button or portrait plays a short click and there is no "Failed to load sound" warning. If there is one, replace `CLICK_SOUND_ID` in `UiSounds.lua` with an `rbxassetid://` id.
- Favorite Selected turns the star gold and shows a gold star badge on the selected portrait. Selecting another character and favoriting it moves the badge. Favoriting the same character again clears it.
- Mute switches the label to `Mute-On` and the click goes silent. Switching back restores it.
- Left and Right arrows move the ring and wrap, Return flashes the portal and the server prints `<Player> chose <Name> (<Skin>)`.
- Typing in chat does not trigger the arrow keys or Return.
- No errors in Output.

- [ ] **Step 5: Review** with a fresh DeepSeek v4.1 Flash subagent until it confirms.

- [ ] **Step 6: Commit**

```bash
git add src/client/UiSounds.lua src/client/init.client.lua
git commit -m "feat: controller on SelectionState with favorite badge, mute and keyboard input"
```

---

### Task 11: Final verification

**Files:** none unless a check fails.

- [ ] **Step 1: Headless tests**

Run: `lune run tests/run`
Expected: `catalog ok`, `state ok`, `layout ok`, `ALL TESTS PASSED`

- [ ] **Step 2: Studio self-check suite**

Play and look for `ALL TESTS PASSED` from `Tests.client.lua` in Output (it still validates the 36-character catalog).

- [ ] **Step 3: Side-by-side with the reference**

Open `assets/reference-select-screen.jpg` next to the Play view at 1280x591 (Studio emulator, landscape phone) and a 1920x1080 window. Check each row of the gap-analysis table at the top of this plan. Fix any mismatch in the file named in that row.

- [ ] **Step 4: Edge cases**

- Reset the character from the Roblox menu. The avatar stays hidden and the camera stays locked.
- Narrow the window until the bar scrolls. Selecting character 36 scrolls it into view and the first character scrolls back to the start.
- Confirm twice in a row. Both reach the server and the portal flash restarts.

- [ ] **Step 5: Whole-branch review**

Dispatch a fresh DeepSeek v4.1 Flash review subagent over `git diff 0369fb0..HEAD`. Fix findings until it confirms.

- [ ] **Step 6: Mark this plan's checkboxes complete and commit**

```bash
git add docs/superpowers/plans
git commit -m "docs: mark character select polish plan complete"
```

