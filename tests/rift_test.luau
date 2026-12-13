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
