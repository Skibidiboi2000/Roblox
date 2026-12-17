--!strict
-- Locomotion clips per in-game character, as baked module names in
-- ReplicatedStorage.Shared.animations (same data format as TruongGiangHome,
-- plus loop/priority/referenceSpeed header fields). A clip may carry an
-- optional assetId (uploaded Animation); when every clip in a set has one,
-- only the owning client animates its own character and Animator replication
-- shows it to others. Otherwise every client drives every matching rig
-- locally from the baked data. Pure data, no Roblox APIs, so lune can load it.

export type AnimationClip = {
	module: string,
	assetId: string?,
}

export type AnimationSet = {
	idle: AnimationClip,
	walk: AnimationClip,
	run: AnimationClip,
	jump: AnimationClip,
	fall: AnimationClip,
}

export type CharacterAnimationSetsModule = {
	[string]: AnimationSet,
	validate: () -> (),
	usesAssets: (AnimationSet) -> boolean,
}

local STEPS: { string } = { "idle", "walk", "run", "jump", "fall" }

local function validateClip(characterId: string, step: string, clip)
	assert(type(clip) == "table", characterId .. "." .. step .. " is missing")
	assert(type(clip.module) == "string" and #clip.module > 0, characterId .. "." .. step .. " has a bad module")
	assert(
		clip.assetId == nil or (type(clip.assetId) == "string" and string.match(clip.assetId, "^rbxassetid://%d+$")),
		characterId .. "." .. step .. " has a bad assetId"
	)
end

local CharacterAnimationSets: CharacterAnimationSetsModule
CharacterAnimationSets = {
	truonggiang = {
		-- Uploaded from Characters/Giang_Prime/Animation/export/*.rbxmx (tools/character/lua_to_rbxmx.py).
		-- The idle asset stores priority Movement; the animator sets each track's priority itself.
		idle = { module = "TruongGiangIdle", assetId = "rbxassetid://75266653315806" },
		walk = { module = "TruongGiangWalkSlow", assetId = "rbxassetid://121798317887378" },
		run = { module = "TruongGiangRunForward", assetId = "rbxassetid://78454557856338" },
		jump = { module = "TruongGiangJump", assetId = "rbxassetid://74773481205636" },
		fall = { module = "TruongGiangFall", assetId = "rbxassetid://104599332618842" },
	},

	validate = function()
		for characterId, set in CharacterAnimationSets do
			if type(set) == "table" then
				assert(type(characterId) == "string" and #characterId > 0, "animation set has no character id")
				for _, step in STEPS do
					validateClip(characterId, step, set[step])
				end
			end
		end
	end,

	-- True only when every clip in the set has an uploaded Animation asset, so
	-- the owning client alone can drive the character (Animator replicates).
	usesAssets = function(set: AnimationSet): boolean
		for _, step in STEPS do
			local clip = (set :: any)[step]
			if not clip or not clip.assetId then
				return false
			end
		end
		return true
	end,
}

return CharacterAnimationSets
