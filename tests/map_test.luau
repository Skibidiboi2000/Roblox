local L = require("../tools/map/MapLayout")

local A = L.ARENA
local half = A.size / 2
-- tiles
local tiles = L.tiles()
assert(#tiles == 400, "tile count")
local seen = {}
for _, t in tiles do
	assert(math.abs(t.x - A.centerX) <= half - A.tileSize / 2 + 1e-9, "tile x inside")
	assert(math.abs(t.z - A.centerZ) <= half - A.tileSize / 2 + 1e-9, "tile z inside")
	local key = t.x .. "," .. t.z
	assert(not seen[key], "duplicate tile"); seen[key] = true
end
-- spawn on the platform
assert(L.distanceToArena(L.SPAWN.x, L.SPAWN.z) == 0 and L.SPAWN.y == 7.3, "spawn on platform")
-- spires: 4, 6 studs in from each corner
local spires = L.spires()
assert(#spires == 4, "spire count")
for _, s in spires do
	assert(math.abs(math.abs(s.x - A.centerX) - (half - 6)) < 1e-9, s.name .. " x")
	assert(math.abs(math.abs(s.z - A.centerZ) - (half - 6)) < 1e-9, s.name .. " z")
end
-- steps sit outside the platform, touching its edge, 2 per side
assert(#L.steps() == 8, "step count")
-- scatter
local s = L.scatter(L.DEFAULT_SEED)
assert(#s.trees >= 6 and #s.trees <= 10, "tree count")
assert(#s.rocks >= 10 and #s.rocks <= 20, "rock count")
assert(#s.mesas >= 2 and #s.mesas <= 4, "mesa count")
assert(#s.dirt >= 4 and #s.dirt <= 8, "dirt count")
local V = L.VALLEY
for kind, list in { trees = s.trees, rocks = s.rocks, mesas = s.mesas } do
	for i, it in list do
		assert(L.distanceToArena(it.x, it.z) >= L.CLEAR_MARGIN + it.radius, kind .. i .. " too close to arena")
		assert(it.x - it.radius >= V.minX and it.x + it.radius <= V.maxX, kind .. i .. " outside valley x")
		assert(it.z - it.radius >= V.minZ and it.z + it.radius <= V.maxZ, kind .. i .. " outside valley z")
		assert(it.variant >= 1, kind .. " variant")
	end
end
for _, it in s.trees do assert(it.variant <= L.TREE_VARIANTS, "tree variant") end
for _, it in s.rocks do assert(it.variant <= L.ROCK_VARIANTS, "rock variant") end
for _, it in s.mesas do assert(it.variant <= L.MESA_VARIANTS, "mesa variant") end
-- rocks and mesas are big features, visible from the arena
local bigRocks = 0
for i, it in s.rocks do
	local diameter = 2 * it.radius
	assert(diameter >= 20 and diameter <= 50, "rock " .. i .. " diameter " .. diameter .. " outside 20-50")
	if diameter >= 35 then bigRocks += 1 end
end
assert(bigRocks >= 3, "expected at least 3 rocks with diameter >= 35, got " .. bigRocks)
for i, it in s.mesas do
	local diameter = 2 * it.radius
	assert(diameter >= 150 and diameter <= 260, "mesa " .. i .. " diameter " .. diameter .. " outside 150-260")
end
-- nothing overlaps: any two items are at least the sum of their radii apart
local all = {}
for _, list in { s.trees, s.rocks, s.mesas } do for _, it in list do table.insert(all, it) end end
for i = 1, #all do for j = i + 1, #all do
	local a, b = all[i], all[j]
	assert(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) >= a.radius + b.radius, "overlap " .. i .. "/" .. j)
end end
-- trees come in clumps: every tree has another tree within 30 studs
for i, a in s.trees do
	local near = false
	for j, b in s.trees do
		if i ~= j and math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) <= 30 then near = true end
	end
	assert(near, "tree " .. i .. " is not in a clump")
end
-- deterministic
local again = L.scatter(L.DEFAULT_SEED)
assert(again.rocks[3].x == s.rocks[3].x and again.trees[2].yaw == s.trees[2].yaw, "deterministic")
assert(L.scatter(L.DEFAULT_SEED + 1).rocks[3].x ~= s.rocks[3].x, "seed changes layout")
-- walls enclose the valley
local walls = L.walls()
assert(#walls == 4, "wall count")
-- dirt has its own random stream, so changing rocks/mesas can't move it
local d = L.dirt(L.DEFAULT_SEED)
assert(#d == #s.dirt, "dirt() matches scatter().dirt count")
for i, patch in d do
	assert(patch.x == s.dirt[i].x and patch.z == s.dirt[i].z, "dirt() matches scatter().dirt " .. i)
end
print("map ok")
