-- Pure layout math for the BattleGround map makeover: platform tiles, steps, spires,
-- scatter positions for trees/rocks/mesas, dirt patches and boundary walls.
-- No Roblox globals, so it runs under lune like RiftLayout. All coordinates are
-- world studs; angles are degrees.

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

local MapLayout = {}

MapLayout.ARENA = {
	centerX = 0,
	centerZ = -1000,
	size = 200,
	top = 7,
	tileSize = 10,
	grout = 0.3,
	rimWidth = 3,
	rimHeight = 0.6,
}

MapLayout.SPAWN = { x = 0, y = 7.3, z = -950 }

MapLayout.VALLEY = { minX = -490, maxX = 490, minZ = -1490, maxZ = -510 }

MapLayout.CLEAR_MARGIN = 60
MapLayout.TREE_VARIANTS = 3
MapLayout.ROCK_VARIANTS = 3
MapLayout.MESA_VARIANTS = 1
MapLayout.DEFAULT_SEED = 1216

-- Gentle pockets near the valley edges where full-size (150-250 stud across)
-- mesas sit on flat ground without overhanging steep hills. Checked against the
-- live BattleGround terrain: at every scale 1.7-2.8 the terrain drops at most
-- 18% of the mesa height (the scatter sink) across the whole footprint, every
-- point keeps clear of the arena and stays inside the valley bounds.
MapLayout.MESA_SITES = {
	{ name = "South", x0 = -170, x1 = 170, z0 = -692, z1 = -638 },
	{ name = "SouthWide", x0 = -190, x1 = 190, z0 = -668, z1 = -640 },
	{ name = "East", x0 = 292, x1 = 316, z0 = -910, z1 = -848 },
	{ name = "EastSouth", x0 = 292, x1 = 338, z0 = -870, z1 = -850 },
	{ name = "EastNorth", x0 = 292, x1 = 304, z0 = -1070, z1 = -1040 },
	{ name = "West", x0 = -352, x1 = -296, z0 = -920, z1 = -882 },
	{ name = "WestNorth", x0 = -316, x1 = -292, z0 = -940, z1 = -904 },
	{ name = "NorthWestA", x0 = -88, x1 = -60, z0 = -1308, z1 = -1290 },
	{ name = "NorthWestB", x0 = -108, x1 = -84, z0 = -1318, z1 = -1298 },
	{ name = "NorthWestC", x0 = -134, x1 = -118, z0 = -1334, z1 = -1318 },
	{ name = "NorthEast", x0 = 124, x1 = 176, z0 = -1360, z1 = -1354 },
}

local ARENA = MapLayout.ARENA
local HALF = ARENA.size / 2

-- 20x20 grid of tile centres, 10 studs apart across the 200x200 platform.
function MapLayout.tiles()
	local tiles = {}
	for i = 0, 19 do
		for j = 0, 19 do
			table.insert(tiles, {
				x = ARENA.centerX - 95 + 10 * i,
				z = ARENA.centerZ - 95 + 10 * j,
			})
		end
	end
	return tiles
end

-- Distance from a point to the platform's square footprint: 0 inside, otherwise
-- the distance to the nearest edge (or corner).
function MapLayout.distanceToArena(x: number, z: number): number
	local dx = math.max(math.abs(x - ARENA.centerX) - HALF, 0)
	local dz = math.max(math.abs(z - ARENA.centerZ) - HALF, 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- 4 spires, 6 studs in from each corner. N = -Z, E = +X.
function MapLayout.spires()
	local inset = HALF - 6
	return {
		{ name = "Spire_NE", x = ARENA.centerX + inset, z = ARENA.centerZ - inset },
		{ name = "Spire_NW", x = ARENA.centerX - inset, z = ARENA.centerZ - inset },
		{ name = "Spire_SE", x = ARENA.centerX + inset, z = ARENA.centerZ + inset },
		{ name = "Spire_SW", x = ARENA.centerX - inset, z = ARENA.centerZ + inset },
	}
end

-- Two steps in the middle of each side, outside the platform edge.
-- StepHigh: height 4.7, 5 deep, 28 wide, centred 2.5 studs outside the edge.
-- StepLow:  height 2.3, 5 deep, 28 wide, centred 7.5 studs outside the edge.
function MapLayout.steps()
	local steps = {}
	local function addSide(side: string, cx: number, cz: number, dx: number, dz: number, sizeX: number, sizeZ: number)
		table.insert(steps, {
			name = "StepHigh_" .. side,
			x = cx + dx * 2.5,
			z = cz + dz * 2.5,
			sizeX = sizeX,
			sizeZ = sizeZ,
			height = 4.7,
		})
		table.insert(steps, {
			name = "StepLow_" .. side,
			x = cx + dx * 7.5,
			z = cz + dz * 7.5,
			sizeX = sizeX,
			sizeZ = sizeZ,
			height = 2.3,
		})
	end
	-- N side (-Z edge), S side (+Z edge): steps are 28 wide in X, 5 deep in Z.
	addSide("N", ARENA.centerX, ARENA.centerZ - HALF, 0, -1, 28, 5)
	addSide("S", ARENA.centerX, ARENA.centerZ + HALF, 0, 1, 28, 5)
	-- E side (+X edge), W side (-X edge): steps are 5 deep in X, 28 wide in Z.
	addSide("E", ARENA.centerX + HALF, ARENA.centerZ, 1, 0, 5, 28)
	addSide("W", ARENA.centerX - HALF, ARENA.centerZ, -1, 0, 5, 28)
	return steps
end

-- 4 invisible boundary slabs just inside the terrain edges, 10 thick, overlapping
-- at the corners. X walls span the full Z range plus overlap; Z walls span the
-- valley width plus overlap.
function MapLayout.walls()
	local V = MapLayout.VALLEY
	local thickness = 10
	local wallX = 495
	local northZ = -1495
	local southZ = -505
	local zSpan = (southZ - northZ) + thickness * 2
	local xSpan = (V.maxX - V.minX) + thickness * 2
	return {
		{ name = "WallW", x = -wallX, z = (northZ + southZ) / 2, sizeX = thickness, sizeZ = zSpan },
		{ name = "WallE", x = wallX, z = (northZ + southZ) / 2, sizeX = thickness, sizeZ = zSpan },
		{ name = "WallN", x = 0, z = northZ, sizeX = xSpan, sizeZ = thickness },
		{ name = "WallS", x = 0, z = southZ, sizeX = xSpan, sizeZ = thickness },
	}
end

local MAX_TRIES = 200

-- A spot fits if the item's whole footprint is inside the valley, it clears the
-- arena by CLEAR_MARGIN, and it does not overlap anything already placed.
local function fits(x: number, z: number, radius: number, placed: { any }): boolean
	local V = MapLayout.VALLEY
	if x - radius < V.minX or x + radius > V.maxX then
		return false
	end
	if z - radius < V.minZ or z + radius > V.maxZ then
		return false
	end
	if MapLayout.distanceToArena(x, z) < MapLayout.CLEAR_MARGIN + radius then
		return false
	end
	for _, other in placed do
		local dx = x - other.x
		local dz = z - other.z
		if math.sqrt(dx * dx + dz * dz) < radius + other.radius then
			return false
		end
	end
	return true
end

-- The rotated bounding box of a halfX x halfZ footprint at yaw must keep
-- CLEAR_MARGIN from the arena.
local function boxClearsArena(x: number, z: number, yaw: number, halfX: number, halfZ: number): boolean
	local c = math.abs(math.cos(math.rad(yaw)))
	local s = math.abs(math.sin(math.rad(yaw)))
	local hx = halfX * c + halfZ * s
	local hz = halfX * s + halfZ * c
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			if MapLayout.distanceToArena(x + sx * hx, z + sz * hz) < MapLayout.CLEAR_MARGIN then
				return false
			end
		end
	end
	return true
end

-- Deterministic scatter. Trees come in 3 clumps (2-4 trees, 8 total) whose centres
-- are picked near the valley edges; trees sit 12-25 studs from their clump centre
-- and each later tree also sits within 30 studs of a clump-mate, so the clump
-- really reads as a clump. 14 large rocks are rejection-sampled anywhere valid
-- in the valley and 3 big mesas are sampled inside the gentle MESA_SITES.
-- Dirt comes from MapLayout.dirt(seed) (its own random stream).
function MapLayout.scatter(seed: number)
	local nextRandom = makeRandom(seed)
	local V = MapLayout.VALLEY
	local placed: { any } = {}

	local function randVariant(variants: number): number
		return 1 + math.floor(nextRandom() * variants)
	end

	-- Place one item by rejection sampling. With annulusMax > 0 the candidate is
	-- sampled in an annulus around (centerX, centerZ); otherwise uniformly in
	-- the valley. When `nearList` is given and non-empty, the candidate must
	-- also be within `nearDist` of one of those items (tree-clump cohesion).
	-- When halfX/halfZ are given (model footprint half sizes at this scale),
	-- the rotated bounding box must also keep CLEAR_MARGIN from the arena, so
	-- large rotated mesas and rocks never poke into the clear zone.
	local function placeItem(
		kind: string,
		radius: number,
		scale: number,
		variant: number,
		centerX: number?,
		centerZ: number?,
		annulusMin: number,
		annulusMax: number,
		nearList: { any }?,
		nearDist: number?,
		halfX: number?,
		halfZ: number?
	)
		for _ = 1, MAX_TRIES do
			local x, z
			if annulusMax > 0 then
				local angle = nextRandom() * 2 * math.pi
				local dist = annulusMin + nextRandom() * (annulusMax - annulusMin)
				x = (centerX or 0) + math.cos(angle) * dist
				z = (centerZ or 0) + math.sin(angle) * dist
			else
				x = V.minX + nextRandom() * (V.maxX - V.minX)
				z = V.minZ + nextRandom() * (V.maxZ - V.minZ)
			end
			if fits(x, z, radius, placed) then
				local yaw: number? = nil
				local boxOk = true
				if halfX ~= nil and halfZ ~= nil then
					yaw = nextRandom() * 360
					boxOk = boxClearsArena(x, z, yaw, halfX, halfZ)
				end
				local nearOk = true
				if nearList ~= nil and #nearList > 0 then
					nearOk = false
					for _, other in nearList do
						local dx = x - other.x
						local dz = z - other.z
						if math.sqrt(dx * dx + dz * dz) <= (nearDist or 30) then
							nearOk = true
							break
						end
					end
				end
				if boxOk and nearOk then
					local item = {
						x = x,
						z = z,
						yaw = yaw or (nextRandom() * 360),
						scale = scale,
						variant = variant,
						radius = radius,
					}
					table.insert(placed, item)
					return item
				end
			end
		end
		error(kind .. " could not be placed after " .. MAX_TRIES .. " tries")
	end

	-- Tree clump centres: near a valley edge, well separated from each other,
	-- at least 40 studs inside the valley walls (annulus reach 25 + biggest tree
	-- radius 10.4, rounded up, so annulus trees are never squeezed against a
	-- wall), and far enough from the arena that a whole tree at the annulus
	-- edge still clears it.
	local clumps = {}
	local tries = 0
	while #clumps < 3 do
		tries += 1
		if tries > 10000 then
			error("tree clump centres could not be placed")
		end
		local cx = V.minX + nextRandom() * (V.maxX - V.minX)
		local cz = V.minZ + nextRandom() * (V.maxZ - V.minZ)
		local nearEdge = math.min(cx - V.minX, V.maxX - cx, cz - V.minZ, V.maxZ - cz) <= 160
		local farApart = true
		for _, c in clumps do
			if math.sqrt((cx - c.x) ^ 2 + (cz - c.z) ^ 2) < 200 then
				farApart = false
			end
		end
		local insideWalls = cx >= V.minX + 40 and cx <= V.maxX - 40 and cz >= V.minZ + 40 and cz <= V.maxZ - 40
		if nearEdge and farApart and insideWalls and MapLayout.distanceToArena(cx, cz) >= MapLayout.CLEAR_MARGIN + 25 + 8 * 1.3 then
			table.insert(clumps, { x = cx, z = cz })
		end
	end

	-- Trees: clump sizes 3, 3, 2 (8 total). Scale is rolled before placement so
	-- the footprint (radius = 8 * scale) used for fitting is the real one.
	local trees = {}
	local clumpSizes = { 3, 3, 2 }
	for index, centre in clumps do
		local mates = {}
		for _ = 1, clumpSizes[index] do
			local scale = 0.9 + nextRandom() * 0.4
			local item = placeItem("tree", 8 * scale, scale, randVariant(MapLayout.TREE_VARIANTS), centre.x, centre.z, 12, 25, mates, 30)
			table.insert(mates, item)
			table.insert(trees, item)
		end
	end

	-- Mesas: 3 large formations, radius = 45 * scale (half the 90-stud template
	-- width). Scale 1.7-2.8 -> 153-252 studs across. Placed before the rocks
	-- because their huge footprints are the hardest to fit. Sites are shuffled
	-- with the seed and sampled in order until one fits, so mesas land on
	-- gentle valley-edge ground and never hang over steep hills.
	local order = {}
	for i = 1, #MapLayout.MESA_SITES do
		order[i] = i
	end
	for i = #order, 2, -1 do
		local j = 1 + math.floor(nextRandom() * i)
		order[i], order[j] = order[j], order[i]
	end
	local mesas = {}
	for _ = 1, 3 do
		local scale = 1.7 + nextRandom() * 1.1
		local radius = 45 * scale
		local halfX, halfZ = 45 * scale, 43.3 * scale
		local item: any? = nil
		for _, siteIndex in order do
			local site = MapLayout.MESA_SITES[siteIndex]
			for _ = 1, MAX_TRIES do
				local x = site.x0 + nextRandom() * (site.x1 - site.x0)
				local z = site.z0 + nextRandom() * (site.z1 - site.z0)
				local yaw = nextRandom() * 360
				if fits(x, z, radius, placed) and boxClearsArena(x, z, yaw, halfX, halfZ) then
					item = {
						x = x,
						z = z,
						yaw = yaw,
						scale = scale,
						variant = randVariant(MapLayout.MESA_VARIANTS),
						radius = radius,
					}
					table.insert(placed, item)
					break
				end
			end
			if item ~= nil then
				break
			end
		end
		if item == nil then
			error("mesa could not be placed in any gentle site")
		end
		table.insert(mesas, item)
	end

	-- Rocks: 14 anywhere valid. Radius is the honest footprint: half the
	-- template's widest XZ size (8 studs at scale 1) times scale. 4 big rocks
	-- (scale 4.5-6.1 -> 36-49 studs across) and 10 medium ones (scale 2.6-4.2
	-- -> 21-34 studs across).
	local rocks = {}
	for index = 1, 14 do
		local scale
		if index <= 4 then
			scale = 4.5 + nextRandom() * 1.6
		else
			scale = 2.6 + nextRandom() * 1.6
		end
		table.insert(rocks, placeItem("rock", 4 * scale, scale, randVariant(MapLayout.ROCK_VARIANTS), nil, nil, 0, 0, nil, nil, 4 * scale, 4 * scale))
	end

	return { trees = trees, rocks = rocks, mesas = mesas, dirt = MapLayout.dirt(seed) }
end

-- Dirt: 6 ellipses anywhere in the valley, radii 25-70. They use their own
-- random stream so retuning trees/rocks/mesas never moves the painted dirt.
function MapLayout.dirt(seed: number)
	local nextRandom = makeRandom(seed * 31 + 7)
	local V = MapLayout.VALLEY
	local dirt = {}
	for _ = 1, 6 do
		table.insert(dirt, {
			x = V.minX + nextRandom() * (V.maxX - V.minX),
			z = V.minZ + nextRandom() * (V.maxZ - V.minZ),
			rx = 25 + nextRandom() * 45,
			rz = 25 + nextRandom() * 45,
		})
	end
	return dirt
end

return MapLayout
