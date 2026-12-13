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
