-- Copies the current Workspace.BattleGroundMap to
-- ServerStorage.BattleGroundMap_Backup (only if that backup does not already
-- exist), verifies the backup, then clears Arena, Spires and Decor.
-- ArenaSpawn is never touched. Idempotent: a second run does not overwrite
-- the backup. Aborts without clearing if the backup has < 900 descendants.
-- Returns descendant/child counts before and after.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local map = Workspace:FindFirstChild("BattleGroundMap")
if map == nil then
	error("Workspace.BattleGroundMap does not exist; aborting without changes")
end

local folderNames = { "Arena", "Spires", "Decor" }
local function folder(name: string): Instance
	local found = map:FindFirstChild(name)
	if found == nil then
		found = Instance.new("Folder")
		found.Name = name
		found.Parent = map
	end
	return found
end

local mapDescendantsBefore = #map:GetDescendants()
local childrenBefore: { [string]: number } = {}
for _, name in folderNames do
	childrenBefore[name] = #folder(name):GetChildren()
end

local backup = ServerStorage:FindFirstChild("BattleGroundMap_Backup")
local backupDescendantsBefore = if backup then #backup:GetDescendants() else 0
local createdBackup = false
if backup == nil then
	local clone = map:Clone()
	clone.Name = "BattleGroundMap_Backup"
	clone.Parent = ServerStorage
	backup = clone
	createdBackup = true
end

local backupDescendants = #backup:GetDescendants()
if backupDescendants < 900 then
	error(
		"backup has only "
			.. backupDescendants
			.. " descendants (< 900); aborting before clearing anything"
	)
end

for _, name in folderNames do
	folder(name):ClearAllChildren()
end

local mapDescendantsAfter = #map:GetDescendants()
local childrenAfter: { [string]: number } = {}
for _, name in folderNames do
	childrenAfter[name] = #folder(name):GetChildren()
end

return string.format(
	"createdBackup=%s backupDescendantsBefore=%d backupDescendants=%d mapDescendantsBefore=%d mapDescendantsAfter=%d ArenaChildrenBefore=%d ArenaChildrenAfter=%d SpiresChildrenBefore=%d SpiresChildrenAfter=%d DecorChildrenBefore=%d DecorChildrenAfter=%d",
	tostring(createdBackup),
	backupDescendantsBefore,
	backupDescendants,
	mapDescendantsBefore,
	mapDescendantsAfter,
	childrenBefore.Arena,
	childrenAfter.Arena,
	childrenBefore.Spires,
	childrenAfter.Spires,
	childrenBefore.Decor,
	childrenAfter.Decor
)
