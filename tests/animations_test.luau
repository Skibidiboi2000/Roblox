require("./shim")
local sets = require("../src/shared/CharacterAnimationSets")

sets.validate()

local STEPS = { "idle", "walk", "run", "jump", "fall" }
local EXPECTED_LOOP = { idle = true, walk = true, run = true, jump = false, fall = true }
local EXPECTED_PRIORITY = { walk = "Movement", run = "Movement" }

local function fileExists(path: string): boolean
	local ok, fs = pcall(require, "@lune/fs")
	if not ok or not fs then
		return false
	end
	local existsOk, exists = pcall(fs.exists, path)
	return existsOk and exists == true
end

local function loadBaked(moduleName: string)
	local fromRoot = "src/shared/animations/" .. moduleName .. ".luau"
	local fromTests = "tests/../src/shared/animations/" .. moduleName .. ".luau"
	if not fileExists(fromRoot) and not fileExists(fromTests) then
		-- Also let a failed dynamic require speak for itself when fs is unavailable.
		local ok, data = pcall(require, "../src/shared/animations/" .. moduleName)
		assert(ok, "missing baked animation module " .. moduleName .. " (expected " .. fromRoot .. "): " .. tostring(data))
		return data
	end
	local ok, data = pcall(require, "../src/shared/animations/" .. moduleName)
	assert(ok, "baked animation module " .. moduleName .. " failed to load: " .. tostring(data))
	return data
end

local function checkBaked(step: string, moduleName: string)
	local data = loadBaked(moduleName)
	local label = step .. " (" .. moduleName .. ")"

	assert(type(data) == "table", label .. " must return a table")
	assert(type(data.name) == "string" and #data.name > 0, label .. " has no name")
	assert(type(data.fps) == "number" and data.fps > 0, label .. " has a bad fps")
	assert(type(data.frameCount) == "number" and data.frameCount > 0 and data.frameCount == math.floor(data.frameCount), label .. " has a bad frameCount")
	assert(type(data.joints) == "table" and #data.joints == 15, label .. " must have 15 joints")

	local seenParents = { HumanoidRootPart = true }
	for _, joint in data.joints do
		assert(type(joint.part) == "string" and #joint.part > 0, label .. " joint has no part")
		assert(seenParents[joint.parent] == true, label .. " joint " .. tostring(joint.part) .. " has an unknown parent " .. tostring(joint.parent))
		seenParents[joint.part] = true
	end

	assert(type(data.tracks) == "table", label .. " has no tracks")
	for _, joint in data.joints do
		local track = data.tracks[joint.part]
		assert(type(track) == "table", label .. " is missing the track for " .. joint.part)
		assert(#track == data.frameCount * 7, label .. " track for " .. joint.part .. " must have frameCount * 7 values")
		for index, value in track do
			assert(type(value) == "number", label .. " track for " .. joint.part .. " entry " .. index .. " is not a number")
		end
	end

	assert(type(data.loop) == "boolean", label .. " must declare loop")
	assert(data.loop == EXPECTED_LOOP[step], label .. " loop must be " .. tostring(EXPECTED_LOOP[step]))
	assert(data.priority == "Idle" or data.priority == "Movement" or data.priority == "Action", label .. " must declare a valid priority")
	local expectedPriority = EXPECTED_PRIORITY[step]
	if expectedPriority then
		assert(data.priority == expectedPriority, label .. " priority must be " .. expectedPriority)
	end
	if step == "walk" or step == "run" then
		assert(type(data.referenceSpeed) == "number" and data.referenceSpeed > 0, label .. " must declare referenceSpeed > 0")
	end
end

for characterId, set in sets do
	if type(set) == "table" then
		for _, step in STEPS do
			local clip = set[step]
			assert(type(clip) == "table", characterId .. "." .. step .. " is missing")
			checkBaked(step, clip.module)
		end
	end
end

-- usesAssets: true only when every clip in the set has an assetId.
assert(sets.usesAssets(sets.truonggiang) == true, "truonggiang plays its uploaded Animation assets")
local assetSet = {
	idle = { module = "A", assetId = "rbxassetid://1" },
	walk = { module = "B", assetId = "rbxassetid://2" },
	run = { module = "C", assetId = "rbxassetid://3" },
	jump = { module = "D", assetId = "rbxassetid://4" },
	fall = { module = "E", assetId = "rbxassetid://5" },
}
assert(sets.usesAssets(assetSet) == true, "all-asset sets must report usesAssets")
assetSet.fall.assetId = nil
assert(sets.usesAssets(assetSet) == false, "one baked clip is enough to fall back to baked playback")

-- validate rejects bad clip data
local originalModule = sets.truonggiang.walk.module
sets.truonggiang.walk.module = ""
local acceptedModule = pcall(sets.validate)
sets.truonggiang.walk.module = originalModule
assert(not acceptedModule, "validate must reject an empty module")

local originalAsset = sets.truonggiang.run.assetId
sets.truonggiang.run.assetId = "not-an-asset"
local acceptedAsset = pcall(sets.validate)
sets.truonggiang.run.assetId = originalAsset
assert(not acceptedAsset, "validate must reject a bad assetId")

print("animations ok")
