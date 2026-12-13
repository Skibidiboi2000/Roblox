# Character Selection Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Recreate the reference screenshot's character-select screen in Roblox: a 3D showcase chamber with a glowing portal, a "Confirm Selection" top bar with `<<`/`>>` arrows, an Options panel (left), a Skins panel (right), and a bottom two-row scrolling character carousel with selection rings.

**Architecture:** New Rojo project, all UI and 3D built programmatically in Luau (nothing hand-placed in Studio, so everything is versioned). Pure data + pure logic live in a shared `CharacterCatalog` ModuleScript (testable); client view layers (`SelectionUI`, `ShowcaseChamber`) are ModuleScripts with no state ownership; the `init.client.lua` LocalScript is the single state owner/controller; a server script validates confirmations via a RemoteEvent.

**Tech Stack:** Roblox Studio (Luau), Rojo 7 (`*.lua` → ModuleScript, `*.client.lua` → LocalScript, `*.server.lua` → Script), git.

**Reference screenshot:** `/var/folders/1j/pkt3lvq51nq7d2h048h1vvkr0000gn/T/TemporaryItems/NSIRD_screencaptureui_DQscU9/Screenshot 2026-12-13 at 15.06.34.png`

**Skipped on purpose (say so, don't build):** real portrait images (placeholder initials unless you paste `rbxassetid://` decals), real character models (blocky mannequin placeholder), diagonal light-ray VFX/fog, the native Roblox top-left buttons (chat/menu are core UI), any animation (AGENTS.md forbids it).

---

## File Structure

```
Roblox/
  default.project.json                  # Rojo project map (DataModel tree)
  .gitignore                            # ignore build output
  src/
    shared/
      CharacterCatalog.lua              # ModuleScript: character/skin data + pure index/skin helpers + validate()
    server/
      init.server.lua                   # Script: creates ConfirmSelection RemoteEvent, validates + records choice
    client/
      init.client.lua                   # LocalScript: state owner, wires UI handlers -> catalog/chamber/remote
      SelectionUI.lua                   # ModuleScript: builds ScreenGui (top bar, panels, carousel), exposes setters
      ShowcaseChamber.lua               # ModuleScript: builds 3D chamber (floor, wall, portal glow, pillars, mannequin)
      Tests.client.lua                 # LocalScript: assert-based self-checks, Studio-only gate
```

- `CharacterCatalog` owns all data; nothing else hardcodes names/colors.
- `SelectionUI` and `ShowcaseChamber` are dumb views: controller pushes state in via methods, views call back via `handlers`.
- `init.client.lua` owns selection state (`index`, per-character `skin`, `muted`, `favorite`).

**Prerequisites:** Roblox Studio installed, a blank place open, Rojo plugin installed in Studio, `rojo` on PATH (`rojo --version`). Run `rojo serve default.project.json` from the project root and click **Connect** in Studio. After every `rojo serve` connection, press **Play** in Studio to verify; the Output window is the test console.

---

### Task 1: Rojo project scaffold

**Files:**
- Create: `default.project.json`
- Create: `.gitignore`
- Create: `src/shared/CharacterCatalog.lua` (stub)
- Create: `src/server/init.server.lua` (stub)
- Create: `src/client/init.client.lua` (stub)
- Create: `src/client/SelectionUI.lua` (stub)
- Create: `src/client/ShowcaseChamber.lua` (stub)

- [x] **Step 1: git init**

```bash
cd /Users/khangdeptrai/Desktop/Roblox
git init
```

- [x] **Step 2: Create `default.project.json`**

```json
{
	"name": "character-select",
	"tree": {
		"$className": "DataModel",
		"ReplicatedStorage": {
			"$className": "ReplicatedStorage",
			"Shared": { "$path": "src/shared" }
		},
		"ServerScriptService": {
			"$className": "ServerScriptService",
			"Server": { "$path": "src/server" }
		},
		"StarterPlayer": {
			"$className": "StarterPlayer",
			"StarterPlayerScripts": {
				"$className": "StarterPlayerScripts",
				"Client": { "$path": "src/client" }
			}
		}
	}
}
```

- [x] **Step 3: Create `.gitignore`**

```
out.rbxmx
.DS_Store
```

- [x] **Step 4: Create stubs so `rojo build` has real sources**

`src/shared/CharacterCatalog.lua`:

```lua
return {}
```

`src/server/init.server.lua`:

```lua
print("SERVER SKELETON")
```

`src/client/init.client.lua`:

```lua
print("CLIENT SKELETON")
```

`src/client/SelectionUI.lua`:

```lua
return {}
```

`src/client/ShowcaseChamber.lua`:

```lua
return {}
```

- [x] **Step 5: Build headless to verify the project file is valid**

Run: `cd /Users/khangdeptrai/Desktop/Roblox && rojo build default.project.json -o out.rbxmx`
Expected: exit code 0, `out.rbxmx` written. (No rojo errors about `$path`.)

- [x] **Step 6: Sync into Studio and run**

Run `rojo serve default.project.json`, connect from the Studio Rojo plugin, press **Play**.
Expected: Output shows `CLIENT SKELETON` and `SERVER SKELETON`. Explorer shows `ReplicatedStorage.Shared.CharacterCatalog` (ModuleScript), `ServerScriptService.Server` (Script), `StarterPlayerScripts.Client` (LocalScript) with the stub modules as children.

- [x] **Step 7: Commit**

```bash
git add default.project.json .gitignore src
git commit -m "chore: scaffold rojo project for character select"
```

---

### Task 2: CharacterCatalog (test-first)

**Files:**
- Create: `src/client/Tests.client.lua`
- Modify: `src/shared/CharacterCatalog.lua` (replace stub)

- [x] **Step 1: Write the failing test**

`src/client/Tests.client.lua` (Studio-only gate so it never runs in a live game):

```lua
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
```

- [x] **Step 2: Run test to verify it fails**

Play in Studio.
Expected: Output error like `CharacterCatalog.lua:... attempt to call nil (validate)` — the stub returns `{}`, so `catalog.validate` is nil. That is the failing state we want.

- [x] **Step 3: Implement `src/shared/CharacterCatalog.lua` (replace stub)**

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
```

- [x] **Step 4: Run test to verify it passes**

Play in Studio.
Expected: Output contains exactly `ALL TESTS PASSED` and no errors.

- [x] **Step 5: Commit**

```bash
git add src/shared/CharacterCatalog.lua src/client/Tests.client.lua
git commit -m "feat: character catalog with data + pure index/skin helpers"
```

---

### Task 3: Showcase chamber (3D view)

**Files:**
- Modify: `src/client/ShowcaseChamber.lua` (replace stub)
- Modify: `src/client/init.client.lua` (require + instantiate)

- [x] **Step 1: Implement `src/client/ShowcaseChamber.lua` (replace stub)**

```lua
-- 3D showcase: dark room, bright portal glow, neon pillars, mannequin preview.
-- shortcut: mannequin + flat glow stand in for real character models and portal VFX.

local TweenService = game:GetService("TweenService")

local PORTAL_BRIGHTNESS = 6

local ShowcaseChamber = {}
ShowcaseChamber.__index = ShowcaseChamber

local function makePart(name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	return p
end

local function addGlow(parent: Instance, color: Color3, brightness: number, range: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Parent = parent
	return l
end

function ShowcaseChamber.new()
	local self = setmetatable({}, ShowcaseChamber)
	local model = Instance.new("Model")
	model.Name = "SelectionChamber"

	makePart("Floor", Vector3.new(60, 1, 60), Vector3.new(0, -0.5, 0), Color3.fromRGB(38, 44, 52), Enum.Material.Concrete).Parent = model
	makePart("BackWall", Vector3.new(60, 18, 1), Vector3.new(0, 9, -10), Color3.fromRGB(52, 60, 70), Enum.Material.Concrete).Parent = model

	self.portal = makePart("Portal", Vector3.new(7, 8, 0.5), Vector3.new(0, 4.5, -3), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
	self.portal.Parent = model
	self.portalLight = addGlow(self.portal, Color3.fromRGB(220, 235, 255), PORTAL_BRIGHTNESS, 40)

	for _, x in { -8, 8 } do
		local pillar = makePart("Pillar", Vector3.new(0.6, 9, 0.6), Vector3.new(x, 4.5, -2), Color3.fromRGB(140, 240, 235), Enum.Material.Neon)
		pillar.Parent = model
		addGlow(pillar, Color3.fromRGB(140, 240, 235), 3, 24)
	end

	self.mannequin = {
		Head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 5.1, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		Torso = makePart("Torso", Vector3.new(1.6, 2, 0.9), Vector3.new(0, 3.5, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		ArmL = makePart("ArmL", Vector3.new(0.5, 1.8, 0.5), Vector3.new(-1.1, 3.6, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		ArmR = makePart("ArmR", Vector3.new(0.5, 1.8, 0.5), Vector3.new(1.1, 3.6, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		LegL = makePart("LegL", Vector3.new(0.6, 2.4, 0.6), Vector3.new(-0.45, 1.3, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
		LegR = makePart("LegR", Vector3.new(0.6, 2.4, 0.6), Vector3.new(0.45, 1.3, 0), Color3.fromRGB(120, 120, 130), Enum.Material.SmoothPlastic),
	}
	for _, p in self.mannequin do
		p.Parent = model
	end

	model.Parent = workspace
	self.model = model
	return self
end

function ShowcaseChamber:setSkin(color: Color3)
	for _, p in self.mannequin do
		p.Color = color
	end
	self.portal.Color = color:Lerp(Color3.new(1, 1, 1), 0.85)
end

function ShowcaseChamber:flash()
	self.portalLight.Brightness = PORTAL_BRIGHTNESS * 3
	local tween = TweenService:Create(self.portalLight, TweenInfo.new(0.6), { Brightness = PORTAL_BRIGHTNESS })
	tween:Play()
end

return ShowcaseChamber
```

- [x] **Step 2: Wire it in `src/client/init.client.lua` (replace stub)**

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))
catalog.validate()

local ShowcaseChamber = require(script:WaitForChild("ShowcaseChamber"))

local chamber = ShowcaseChamber.new()
print("CHAMBER READY")
```

- [x] **Step 3: Run in Studio and verify visually**

Play in Studio.
Expected: Output shows `ALL TESTS PASSED` then `CHAMBER READY`. In the viewport: dark floor + back wall, a white glowing portal panel, two cyan neon pillars, and a grey blocky mannequin standing in front of the portal.

- [x] **Step 4: Commit**

```bash
git add src/client/ShowcaseChamber.lua src/client/init.client.lua
git commit -m "feat: showcase chamber with portal glow and mannequin preview"
```

---

### Task 4: SelectionUI top bar + side panels

**Files:**
- Modify: `src/client/SelectionUI.lua` (replace stub)
- Modify: `src/client/init.client.lua` (create UI, wire handlers)

- [x] **Step 1: Implement `src/client/SelectionUI.lua` (replace stub)**

```lua
-- View layer for the selection screen. No state ownership: the controller
-- assigns callbacks on self.handlers and pushes state via setters.

local Players = game:GetService("Players")

local SelectionUI = {}
SelectionUI.__index = SelectionUI

local function makeButton(name: string, text: string, size: UDim2, pos: UDim2, parent: Instance): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = text
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	b.BackgroundTransparency = 0.15
	b.TextColor3 = Color3.fromRGB(235, 240, 245)
	b.Font = Enum.Font.Code
	b.TextScaled = true
	b.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	return b
end

local function makeHeader(text: string, parent: Instance): TextLabel
	local h = Instance.new("TextLabel")
	h.Name = "Header"
	h.Text = text
	h.Font = Enum.Font.Code
	h.TextColor3 = Color3.fromRGB(235, 240, 245)
	h.TextScaled = true
	h.Size = UDim2.new(1, -16, 0, 30)
	h.Position = UDim2.new(0, 8, 0, 6)
	h.BackgroundTransparency = 1
	h.Parent = parent
	return h
end

function SelectionUI.new()
	local self = setmetatable({}, SelectionUI)
	self.handlers = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "CharacterSelectGui"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.root = gui

	self:_buildTopBar()
	self:_buildSidePanels()
	return self
end

function SelectionUI:_buildTopBar()
	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.Size = UDim2.new(0, 620, 0, 48)
	bar.Position = UDim2.new(0.5, -310, 0, 24)
	bar.BackgroundTransparency = 1
	bar.Parent = self.root

	local prev = makeButton("Prev", "<<", UDim2.new(0, 70, 0, 48), UDim2.new(0, 0, 0, 0), bar)
	local next = makeButton("Next", ">>", UDim2.new(0, 70, 0, 48), UDim2.new(1, -70, 0, 0), bar)
	self.confirmButton = makeButton("Confirm", "Confirm Selection", UDim2.new(0, 380, 0, 48), UDim2.new(0.5, -190, 0, 0), bar)

	prev.MouseButton1Click:Connect(function()
		if self.handlers.onPrev then self.handlers.onPrev() end
	end)
	next.MouseButton1Click:Connect(function()
		if self.handlers.onNext then self.handlers.onNext() end
	end)
	self.confirmButton.MouseButton1Click:Connect(function()
		if self.handlers.onConfirm then self.handlers.onConfirm() end
	end)
end

function SelectionUI:_buildSidePanels()
	local left = Instance.new("Frame")
	left.Name = "OptionsPanel"
	left.Size = UDim2.new(0, 200, 0, 150)
	left.Position = UDim2.new(0, 24, 0.5, -75)
	left.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
	left.BackgroundTransparency = 0.25
	left.Parent = self.root
	Instance.new("UICorner").Parent = left
	makeHeader("Options", left)

	self.favoriteButton = makeButton("Favorite", "Favorite: Off", UDim2.new(1, -16, 0, 40), UDim2.new(0, 8, 0, 42), left)
	self.muteButton = makeButton("Mute", "Mute: Off", UDim2.new(1, -16, 0, 40), UDim2.new(0, 8, 0, 90), left)

	self.favoriteButton.MouseButton1Click:Connect(function()
		if self.handlers.onFavorite then self.handlers.onFavorite() end
	end)
	self.muteButton.MouseButton1Click:Connect(function()
		if self.handlers.onMute then self.handlers.onMute() end
	end)

	local right = Instance.new("Frame")
	right.Name = "SkinsPanel"
	right.Size = UDim2.new(0, 260, 0, 300)
	right.Position = UDim2.new(1, -284, 0.5, -150)
	right.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
	right.BackgroundTransparency = 0.25
	right.Parent = self.root
	Instance.new("UICorner").Parent = right
	makeHeader("Skins", right)

	self.skinGridBox = Instance.new("Frame")
	self.skinGridBox.Name = "SkinsGrid"
	self.skinGridBox.Size = UDim2.new(1, -16, 1, -52)
	self.skinGridBox.Position = UDim2.new(0, 8, 0, 44)
	self.skinGridBox.BackgroundTransparency = 1
	self.skinGridBox.Parent = right

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -4, 0, 44)
	grid.CellPadding = UDim2.new(0, 8, 0, 8)
	grid.Parent = self.skinGridBox
end

function SelectionUI:setSkins(skins: { any })
	for _, b in self.skinGridBox:GetChildren() do
		if b:IsA("TextButton") then
			b:Destroy()
		end
	end
	self.skinButtons = {}
	self.selectedSkin = nil
	for i, s in skins do
		local b = makeButton("Skin_" .. s.name, s.name, UDim2.new(0.5, -4, 0, 44), UDim2.new(0, 0, 0, 0), self.skinGridBox)
		b.LayoutOrder = i
		self.skinButtons[s.name] = b
		b.MouseButton1Click:Connect(function()
			self:setSelectedSkin(s.name)
			if self.handlers.onSkin then self.handlers.onSkin(s.name) end
		end)
	end
end

function SelectionUI:setSelectedSkin(name: string)
	self.selectedSkin = name
	for n, b in self.skinButtons do
		b.BackgroundColor3 = (n == name) and Color3.fromRGB(60, 90, 120) or Color3.fromRGB(18, 22, 28)
	end
end

function SelectionUI:setMute(on: boolean)
	self.muteButton.Text = on and "Mute: On" or "Mute: Off"
end

function SelectionUI:setFavorite(on: boolean)
	self.favoriteButton.Text = on and "Favorite: On" or "Favorite: Off"
end

return SelectionUI
```

- [x] **Step 2: Wire handlers in `src/client/init.client.lua`**

Replace the `print("CHAMBER READY")` line with the state + wiring block (keep the requires above it):

```lua
local SelectionUI = require(script:WaitForChild("SelectionUI"))

local ui = SelectionUI.new()

local state = {
	index = 1,
	skin = {}, -- [charId] = skinName
	muted = false,
	favorite = false,
}

local function selectedChar()
	return catalog.characters[state.index]
end

local function selectedSkin()
	local c = selectedChar()
	local name = state.skin[c.id] or c.skins[1].name
	return catalog.findSkin(c, name) or c.skins[1]
end

local function refresh()
	ui:setSelected(state.index)
	ui:setSkins(selectedChar().skins)
	ui:setSelectedSkin(selectedSkin().name)
	ui:setMute(state.muted)
	ui:setFavorite(state.favorite)
	chamber:setSkin(selectedSkin().color)
	print("SELECTED", selectedChar().name, selectedSkin().name)
end

ui.handlers.onPrev = function()
	state.index = catalog.nextIndex(state.index, -1)
	refresh()
end
ui.handlers.onNext = function()
	state.index = catalog.nextIndex(state.index, 1)
	refresh()
end
ui.handlers.onSkin = function(name)
	state.skin[selectedChar().id] = name
	refresh()
end
ui.handlers.onMute = function()
	state.muted = not state.muted
	refresh()
end
ui.handlers.onFavorite = function()
	state.favorite = not state.favorite
	refresh()
end
ui.handlers.onConfirm = function()
	chamber:flash()
end

refresh()
```

Note: `ui:setSelected` does not exist yet (Task 5) — for this task add a temporary no-op at the top of SelectionUI: `function SelectionUI:setSelected() end`, and delete it in Task 5.

- [x] **Step 3: Run in Studio and verify**

Play in Studio.
Expected: top bar with `<<`, `Confirm Selection`, `>>`; left `Options` panel with two toggle buttons; right `Skins` panel with six skin buttons in a 2-column grid, first one highlighted. Clicking `>>` prints `SELECTED Cadet ...` in a loop that wraps to `Detective` after the 12th; `Mute`/`Favorite` labels toggle On/Off; skin buttons highlight when clicked and print `SELECTED ... <skin>`.

- [x] **Step 4: Commit**

```bash
git add src/client/SelectionUI.lua src/client/init.client.lua
git commit -m "feat: top bar, options panel and skins panel with controller wiring"
```

---

### Task 5: Character carousel with selection ring

**Files:**
- Modify: `src/client/SelectionUI.lua` (add carousel, real `setSelected`)
- Modify: `src/client/init.client.lua` (wire `onCharacter`)

- [x] **Step 1: Add carousel constants + builder to `src/client/SelectionUI.lua`**

Add near the top (after the `SelectionUI.__index` line):

```lua
local CELL = 96 -- portrait size in px
local GAP = 12  -- spacing between cells
local COLS = 8  -- cells per row; 12 characters => two rows like the reference
```

Change `SelectionUI.new()` to take the catalog and build the carousel:

```lua
function SelectionUI.new(catalog: { any })
```

and inside, after `self:_buildSidePanels()` add `self:_buildCarousel(catalog)`.

Then add the builder (and replace the Task 4 temporary no-op `setSelected` with the real one):

```lua
function SelectionUI:_buildCarousel(catalog)
	local barH = 2 * CELL + 3 * GAP + 24

	local title = Instance.new("TextLabel")
	title.Name = "CharactersTitle"
	title.Text = "Characters"
	title.Font = Enum.Font.Code
	title.TextColor3 = Color3.fromRGB(235, 240, 245)
	title.TextScaled = true
	title.Size = UDim2.new(0, 200, 0, 28)
	title.Position = UDim2.new(0.5, -100, 1, -barH - 32)
	title.BackgroundTransparency = 1
	title.Parent = self.root

	local bar = Instance.new("Frame")
	bar.Name = "CarouselBar"
	bar.Size = UDim2.new(1, 0, 0, barH)
	bar.Position = UDim2.new(0, 0, 1, 0)
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	bar.BackgroundTransparency = 0.2
	bar.Parent = self.root

	self.scroll = Instance.new("ScrollingFrame")
	self.scroll.Name = "Scroll"
	self.scroll.Size = UDim2.new(1, 0, 1, 0)
	self.scroll.BackgroundTransparency = 1
	self.scroll.ScrollBarThickness = 6
	self.scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	self.scroll.Parent = bar

	local rows = math.ceil(#catalog.characters / COLS)
	self.content = Instance.new("Frame")
	self.content.Name = "Content"
	self.content.BackgroundTransparency = 1
	self.content.Size = UDim2.new(0, COLS * (CELL + GAP) + GAP, 0, rows * (CELL + GAP) + GAP)
	self.content.Parent = self.scroll
	self.scroll.CanvasSize = UDim2.new(0, self.content.Size.X.Offset, 0, self.content.Size.Y.Offset)

	self.cells = {}
	for i, c in catalog.characters do
		local col = (i - 1) % COLS
		local row = math.floor((i - 1) / COLS)

		local cell = Instance.new("Frame")
		cell.Name = "Cell_" .. c.id
		cell.Size = UDim2.new(0, CELL, 0, CELL)
		cell.Position = UDim2.new(0, GAP + col * (CELL + GAP), 0, GAP + row * (CELL + GAP))
		cell.BackgroundTransparency = 1
		cell.Parent = self.content

		local face = Instance.new("TextButton")
		face.Name = "Face"
		face.Size = UDim2.new(1, 0, 1, 0)
		face.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
		face.Text = string.sub(c.name, 1, 1)
		face.Font = Enum.Font.GothamBold
		face.TextScaled = true
		face.TextColor3 = c.accent
		face.Parent = cell
		Instance.new("UICorner").Parent = face

		if c.portrait ~= "" then
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.new(1, 0, 1, 0)
			img.BackgroundTransparency = 1
			img.Image = c.portrait
			img.Parent = face
			Instance.new("UICorner").Parent = img
		end

		local ring = Instance.new("Frame")
		ring.Name = "Ring"
		ring.Size = UDim2.new(0, CELL + 18, 0, CELL + 18)
		ring.Position = UDim2.new(0, -9, 0, -9)
		ring.BackgroundTransparency = 1
		ring.Visible = false
		ring.Parent = cell
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = c.accent
		stroke.Parent = ring
		Instance.new("UICorner").Parent = ring

		face.MouseButton1Click:Connect(function()
			if self.handlers.onCharacter then self.handlers.onCharacter(i) end
		end)

		self.cells[i] = { ring = ring }
	end
end

function SelectionUI:setSelected(index: number)
	for i, cell in self.cells do
		cell.ring.Visible = (i == index)
	end
	local col = (index - 1) % COLS
	local targetX = math.max(0, GAP + col * (CELL + GAP) - self.scroll.AbsoluteSize.X / 2)
	self.scroll.CanvasPosition = Vector2.new(targetX, 0)
end
```

- [x] **Step 2: Change `SelectionUI.new()` call site in `src/client/init.client.lua`**

```lua
local ui = SelectionUI.new(catalog)
```

and add the carousel handler inside the wiring block:

```lua
ui.handlers.onCharacter = function(i)
	state.index = i
	refresh()
end
```

- [x] **Step 3: Run in Studio and verify**

Play in Studio.
Expected: bottom dark bar with `Characters` title above it; 12 round portraits in two rows (initials in each character's accent color); a glowing ring around the selected portrait; clicking any portrait moves the ring and prints `SELECTED <name>`; `>>` also moves the ring and scrolls it into view; mannequin + portal tint change to the selected skin color on every selection.

- [x] **Step 4: Commit**

```bash
git add src/client/SelectionUI.lua src/client/init.client.lua
git commit -m "feat: two-row character carousel with selection ring and scroll-into-view"
```

---

### Task 6: Confirm flow (client -> server)

**Files:**
- Create logic in: `src/server/init.server.lua` (replace stub)
- Modify: `src/client/init.client.lua` (fire remote on confirm)

- [ ] **Step 1: Replace `src/server/init.server.lua`**

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))

local remote = Instance.new("RemoteEvent")
remote.Name = "ConfirmSelection"
remote.Parent = ReplicatedStorage

remote.OnServerEvent:Connect(function(player, charId, skinName)
	if typeof(charId) ~= "string" or typeof(skinName) ~= "string" then
		return
	end
	local found
	for _, c in catalog.characters do
		if c.id == charId then
			found = c
			break
		end
	end
	if not found then
		return
	end
	local skinOk = false
	for _, s in found.skins do
		if s.name == skinName then
			skinOk = true
			break
		end
	end
	if not skinOk then
		return
	end
	player:SetAttribute("chosenCharacter", charId)
	player:SetAttribute("chosenSkin", skinName)
	print(player.Name .. " chose " .. found.name .. " (" .. skinName .. ")")
end)
```

- [ ] **Step 2: Fire the remote from the client confirm handler in `src/client/init.client.lua`**

```lua
local remote = ReplicatedStorage:WaitForChild("ConfirmSelection")

ui.handlers.onConfirm = function()
	chamber:flash()
	remote:FireServer(selectedChar().id, selectedSkin().name)
end
```

(Place `local remote = ...` next to the other requires at the top of the file.)

- [ ] **Step 3: Run in Studio and verify**

Play in Studio.
Expected: clicking `Confirm Selection` makes the portal flash bright then settle, and the Output (server side) prints e.g. `Player chose Detective (Pilot)`. Explorer on the Player shows attributes `chosenCharacter` / `chosenSkin`.

- [ ] **Step 4: Commit**

```bash
git add src/server/init.server.lua src/client/init.client.lua
git commit -m "feat: confirm selection remote with server-side validation"
```

---

### Task 7: Review pass (required by AGENTS.md)

**Files:**
- Any file the review flags

- [ ] **Step 1: Dispatch a subagent to review the whole diff**

Give the reviewer: this plan, `git log --oneline`, and the full `src/` tree. Ask for: correctness bugs, Rojo file-type mistakes, client/server trust-boundary issues, and anything that breaks under the 12-character data set.

- [ ] **Step 2: Fix findings, re-run the Studio checks (ALL TESTS PASSED + full click-through), commit**

```bash
git add -A src
git commit -m "fix: review findings from character select pass"
```

Repeat until the reviewer confirms.

---

## Self-review notes

- Spec coverage: top bar + arrows (Task 4), confirm (Tasks 4/6), options panel with mute/favorite (Task 4), skins panel (Tasks 4/5), carousel with rings + two rows (Task 5), 3D chamber with portal glow + pillars (Task 3), tests (Task 2), review (Task 7). Portrait decals, real models, light rays, native top-left buttons are listed as skipped.
- Placeholder scan: no TBD/TODO; every step has full code.
- Type consistency: `setSelected`/`setSkins`/`setSelectedSkin`/`setMute`/`setFavorite`, handlers `onPrev/onNext/onCharacter/onSkin/onMute/onFavorite/onConfirm`, catalog `validate/wrapIndex/nextIndex/findSkin`, chamber `new/setSkin/flash` are used identically everywhere; Task 4's temporary no-op `setSelected` is explicitly deleted in Task 5.
