-- Keeps the real avatar out of the showcase and holds the camera on the chamber.
-- The engine spawns the avatar at the origin, which lands inside the chamber on
-- top of the mannequin preview, so the avatar is hidden and frozen. The engine
-- re-adds accessories and clothing after CharacterAdded fires, so descendants
-- are hidden as they appear as well as in the initial sweep.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

-- Wide view with nothing selected, close view once a character is picked.
local FAR_POSITION = Vector3.new(0, 5.6, 9.5)
local FAR_TARGET = Vector3.new(0, 4.4, -3)
local NEAR_POSITION = Vector3.new(0, 4.2, 5.2)
local NEAR_TARGET = Vector3.new(0, 3.4, -1)
local ZOOM_SPEED = 6 -- higher is quicker, the camera closes about 63% of the gap in 1/6 s

local ScreenSetup = {}

local activeHideConnection = nil
local characterAddedConnection = nil
local characterPropertyConnection = nil
local adoptedCharacter = nil -- last character adopted after exitShowcase, dedupes its hooks
local renderConnection = nil
local exitedShowcase = false
local originalState = setmetatable({}, { __mode = "k" }) -- [instance] = {transparency, castShadow, enabled}
local savedLighting = nil -- Lighting values captured in start(), before the showcase overwrites them
local zoomTarget = 0 -- 0 = wide, 1 = close
local zoom = 0

local function hideDescendant(descendant: Instance)
	if descendant:IsA("BasePart") then
		if not originalState[descendant] then
			originalState[descendant] = { transparency = descendant.Transparency, castShadow = descendant.CastShadow }
		end
		descendant.Transparency = 1
		descendant.CastShadow = false
	elseif descendant:IsA("Decal") or descendant:IsA("Texture") then
		if not originalState[descendant] then
			originalState[descendant] = { transparency = descendant.Transparency }
		end
		descendant.Transparency = 1
	elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Trail") or descendant:IsA("Beam")
		or descendant:IsA("BillboardGui") or descendant:IsA("SurfaceGui") then
		if not originalState[descendant] then
			originalState[descendant] = { enabled = descendant.Enabled }
		end
		descendant.Enabled = false
	end
end

local function showDescendant(descendant: Instance)
	local orig = originalState[descendant]
	if descendant:IsA("BasePart") then
		-- Only restore what hideDescendant actually hid. Forcing Transparency 0 on a
		-- part with no saved state would reveal the rig's deliberately hidden
		-- LowerTorso (Transparency 1 under the visible LowerTorsoCover).
		if orig then
			descendant.Transparency = orig.transparency
			descendant.CastShadow = orig.castShadow
		end
		if descendant.Name == "HumanoidRootPart" then
			descendant.Transparency = 1
			descendant.CastShadow = false
		end
	elseif descendant:IsA("Decal") or descendant:IsA("Texture") then
		if orig then
			descendant.Transparency = orig.transparency
		end
	elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Trail") or descendant:IsA("Beam")
		or descendant:IsA("BillboardGui") or descendant:IsA("SurfaceGui") then
		if orig then
			descendant.Enabled = orig.enabled
		end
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
	if exitedShowcase then
		return
	end
	if root then
		root.Anchored = true
	end
	local humanoid = character:WaitForChild("Humanoid", 5)
	if exitedShowcase then
		return
	end
	if humanoid then
		humanoid.WalkSpeed = 0
	end
end

-- The camera module resets CameraType to Custom when the character spawns, so
-- the lock is re-applied every frame instead of once.
local function lockCamera(deltaTime: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	zoom += (zoomTarget - zoom) * (1 - math.exp(-ZOOM_SPEED * deltaTime))
	camera.CFrame = CFrame.lookAt(FAR_POSITION:Lerp(NEAR_POSITION, zoom), FAR_TARGET:Lerp(NEAR_TARGET, zoom))
end

-- true eases the camera in on the character, false eases it back out.
function ScreenSetup.setZoomed(zoomed: boolean)
	zoomTarget = if zoomed then 1 else 0
end

-- Restores a character that arrives after the showcase, e.g. the server
-- spawning the custom rig at Confirm or an engine respawn swapping it in.
-- The showcase CharacterAdded handler may have hidden and anchored it first
-- (enteredBattleGround can replicate after player.Character changes), so
-- this runs the same show sweep exitShowcase used and re-points the camera.
local function adoptCurrentCharacter(character: Model?)
	if not character or adoptedCharacter == character then
		return
	end
	adoptedCharacter = character
	-- Parts added after the show sweep (e.g. engine accessories) still get
	-- their saved showcase state back; showDescendant no-ops without it.
	character.DescendantAdded:Connect(showDescendant)
	for _, descendant in ipairs(character:GetDescendants()) do
		showDescendant(descendant)
	end
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart then
		rootPart.Anchored = false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
	if not humanoid or not exitedShowcase then
		return
	end
	if humanoid.WalkSpeed == 0 then
		humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
	end
end

-- The server teleports the avatar to the battleground after Confirm and sets
-- the enteredBattleGround attribute. From then on the real avatar stays
-- visible, movable and camera-controlled outside the showcase.
function ScreenSetup.exitShowcase()
	if exitedShowcase then
		return
	end
	exitedShowcase = true
	if activeHideConnection then
		activeHideConnection:Disconnect()
		activeHideConnection = nil
	end
	if characterAddedConnection then
		characterAddedConnection:Disconnect()
		characterAddedConnection = nil
	end
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	local player = Players.LocalPlayer
	-- The character assigned at Confirm may reach this client before or
	-- after enteredBattleGround, and CharacterAdded may not fire at all for
	-- a server-assigned player.Character, so watch both signals and adopt
	-- whichever character is current now.
	if player then
		characterAddedConnection = player.CharacterAdded:Connect(adoptCurrentCharacter)
		characterPropertyConnection = player:GetPropertyChangedSignal("Character"):Connect(function()
			adoptCurrentCharacter(player.Character)
		end)
		task.spawn(adoptCurrentCharacter, player.Character)
	end
	-- Restore the daylight the showcase replaced: the values captured in
	-- start() before applyLighting() ran, with the battleground defaults
	-- as fallback.
	local saved = savedLighting
	Lighting.ClockTime = saved and saved.clockTime or 14.2
	Lighting.Brightness = saved and saved.brightness or 2
	Lighting.FogStart = saved and saved.fogStart or 200
	Lighting.FogEnd = saved and saved.fogEnd or 1150
	Lighting.FogColor = saved and saved.fogColor or Color3.fromRGB(200, 226, 238)
	Lighting.Ambient = saved and saved.ambient or Color3.fromRGB(90, 102, 112)
	Lighting.OutdoorAmbient = saved and saved.outdoorAmbient or Color3.fromRGB(138, 156, 166)
	local bloom = Lighting:FindFirstChild("ChamberBloom")
	if bloom then
		bloom:Destroy()
	end
	-- CameraSubject/CameraType are set by adoptCurrentCharacter above; by the
	-- time a later character arrives the old block would point at a stale humanoid.
end

function ScreenSetup.start()
	-- ShowcaseChamber.applyLighting() overwrites these on the client; save
	-- the battleground daylight now so exitShowcase() can restore it.
	if Lighting.Brightness > 0 then
		savedLighting = {
			clockTime = Lighting.ClockTime,
			brightness = Lighting.Brightness,
			fogStart = Lighting.FogStart,
			fogEnd = Lighting.FogEnd,
			fogColor = Lighting.FogColor,
			ambient = Lighting.Ambient,
			outdoorAmbient = Lighting.OutdoorAmbient,
		}
	end
	local player = Players.LocalPlayer
	characterAddedConnection = player.CharacterAdded:Connect(hideCharacter)
	if player.Character then
		task.spawn(hideCharacter, player.Character)
	end
	renderConnection = RunService.RenderStepped:Connect(lockCamera)
end

return ScreenSetup
