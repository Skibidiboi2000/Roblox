-- Keeps the real avatar out of the showcase and holds the camera on the chamber.
-- The engine spawns the avatar at the origin, which lands inside the chamber on
-- top of the mannequin preview, so the avatar is hidden and frozen. The engine
-- re-adds accessories and clothing after CharacterAdded fires, so descendants
-- are hidden as they appear as well as in the initial sweep.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CAMERA_CFRAME = CFrame.lookAt(Vector3.new(0, 5.6, 9.5), Vector3.new(0, 4.4, -3))

local ScreenSetup = {}

local activeHideConnection = nil

local function hideDescendant(descendant: Instance)
	if descendant:IsA("BasePart") then
		descendant.Transparency = 1
		descendant.CastShadow = false
	elseif descendant:IsA("Decal") or descendant:IsA("Texture") then
		descendant.Transparency = 1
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
