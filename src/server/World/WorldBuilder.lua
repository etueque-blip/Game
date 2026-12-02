-- Procedurally builds the Dubai map: desert terrain, sea, Downtown with the
-- Sky Tower, Dubai Marina, the Palm islands, World islands, the port, the
-- airport, desert highways and city landmarks.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locations = require(Shared.Locations)

local Kit = require(Shared.Models.ModelKit)

local WorldBuilder = {}

local LAND = Locations.LAND_Y
local rng = Random.new(2026)

local C = {
	sand = Color3.fromRGB(226, 196, 140),
	asphalt = Color3.fromRGB(48, 48, 54),
	line = Color3.fromRGB(240, 240, 240),
	yellow = Color3.fromRGB(240, 200, 60),
	concrete = Color3.fromRGB(205, 200, 190),
	darkConcrete = Color3.fromRGB(150, 145, 140),
	glassBlue = Color3.fromRGB(110, 160, 200),
	glassTeal = Color3.fromRGB(90, 170, 170),
	glassSilver = Color3.fromRGB(190, 200, 210),
	glassGold = Color3.fromRGB(200, 170, 110),
	glassDark = Color3.fromRGB(50, 70, 90),
	white = Color3.fromRGB(245, 245, 245),
	gold = Color3.fromRGB(212, 175, 55),
	warmLight = Color3.fromRGB(255, 220, 160),
	grass = Color3.fromRGB(80, 150, 70),
	wood = Color3.fromRGB(150, 110, 70),
}

local refs = {}

-- Collision groups ------------------------------------------------------------------
local function setupCollisionGroups()
	local function register(name)
		pcall(function()
			PhysicsService:RegisterCollisionGroup(name)
		end)
	end
	register("BoatWater")
	register("Boats")
	register("NPC")
	register("Players")
	-- the invisible boat water plane only supports boats
	PhysicsService:CollisionGroupSetCollidable("BoatWater", "Default", false)
	PhysicsService:CollisionGroupSetCollidable("BoatWater", "NPC", false)
	PhysicsService:CollisionGroupSetCollidable("BoatWater", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("BoatWater", "Boats", true)
	-- bodyguards never block players or each other
	PhysicsService:CollisionGroupSetCollidable("NPC", "NPC", false)
	PhysicsService:CollisionGroupSetCollidable("NPC", "Players", false)
end

-- Terrain ---------------------------------------------------------------------------
-- Fills an axis-aligned box in chunks so no single call touches too many voxels.
local function fillChunked(T: Terrain, center: Vector3, size: Vector3, material: Enum.Material)
	local CHUNK = 512
	local nx = math.ceil(size.X / CHUNK)
	local nz = math.ceil(size.Z / CHUNK)
	local sx, sz = size.X / nx, size.Z / nz
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			local x = center.X - size.X / 2 + sx * (ix + 0.5)
			local z = center.Z - size.Z / 2 + sz * (iz + 0.5)
			T:FillBlock(CFrame.new(x, center.Y, z), Vector3.new(sx, size.Y, sz), material)
		end
	end
end

local function buildTerrain()
	local T = Workspace.Terrain
	T.WaterColor = Color3.fromRGB(40, 150, 170)
	T.WaterTransparency = 0.45
	T.WaterReflectance = 0.6
	T.WaterWaveSize = 0.12
	T.WaterWaveSpeed = 8
	pcall(function()
		T:SetMaterialColor(Enum.Material.Sand, C.sand)
	end)

	-- desert land: x -900..1800, z -1200..1200, top at y = 4
	fillChunked(T, Vector3.new(450, -6, 0), Vector3.new(2700, 20, 2400), Enum.Material.Sand)
	-- sea: x -3000..-900
	fillChunked(T, Vector3.new(-1950, -24, 0), Vector3.new(2100, 8, 2800), Enum.Material.Sand)
	fillChunked(T, Vector3.new(-1950, -10, 0), Vector3.new(2100, 20, 2800), Enum.Material.Water)
	-- stepped beach
	local steps = { { -910, 1 }, { -930, -4 }, { -950, -10 }, { -970, -16 } }
	for _, s in ipairs(steps) do
		local top = s[2]
		local bottom = -20
		fillChunked(T, Vector3.new(s[1], (top + bottom) / 2, 0), Vector3.new(20, top - bottom, 2800), Enum.Material.Sand)
	end

	-- desert dunes (away from roads and plots)
	local duneZones = {
		{ xMin = 100, xMax = 1750, zMin = -1150, zMax = -540 },
		{ xMin = 1000, xMax = 1750, zMin = 540, zMax = 1150 },
		{ xMin = 1720, xMax = 1780, zMin = -480, zMax = -140 },
		{ xMin = 1720, xMax = 1780, zMin = 140, zMax = 480 },
	}
	for _, zone in ipairs(duneZones) do
		for _ = 1, 16 do
			local x = rng:NextNumber(zone.xMin, zone.xMax)
			local z = rng:NextNumber(zone.zMin, zone.zMax)
			local r = rng:NextNumber(28, 70)
			T:FillBall(Vector3.new(x, LAND - r * 0.62, z), r, Enum.Material.Sand)
		end
	end

	-- Burj lake (water surface at y=0, banks at y=4)
	T:FillBlock(CFrame.new(-480, 0, 65), Vector3.new(130, 8, 70), Enum.Material.Air)
	T:FillBlock(CFrame.new(-480, -2, 65), Vector3.new(130, 4, 70), Enum.Material.Water)

	-- Marina canal & basin
	-- (the canal runs through the beach so boats can reach the open sea)
	T:FillBlock(CFrame.new(-790, -6, -700), Vector3.new(308, 20, 80), Enum.Material.Air)
	T:FillBlock(CFrame.new(-640, -6, -700), Vector3.new(120, 20, 200), Enum.Material.Air)
	T:FillBlock(CFrame.new(-790, -8, -700), Vector3.new(308, 16, 80), Enum.Material.Water)
	T:FillBlock(CFrame.new(-640, -8, -700), Vector3.new(120, 16, 200), Enum.Material.Water)

	-- Palm island: trunk, fronds and crescent
	T:FillBlock(CFrame.new(-1200, -8, 0), Vector3.new(600, 24, 70), Enum.Material.Sand)
	for i = 1, 8 do
		local dir = Locations.frondDirection(i)
		local base = Locations.frondBase(i)
		local center = Vector3.new(base.X, -8, base.Z) + dir * (Locations.FROND_LENGTH / 2)
		T:FillBlock(
			CFrame.lookAt(center, center + dir),
			Vector3.new(Locations.FROND_WIDTH, 24, Locations.FROND_LENGTH),
			Enum.Material.Sand
		)
	end
	local cx, cz, radius = -1250, 0, 560
	local segments = 26
	for i = 0, segments - 1 do
		local a = math.rad(100 + (160 / segments) * (i + 0.5))
		local pos = Vector3.new(cx + radius * math.cos(a), -9, cz + radius * math.sin(a))
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		T:FillBlock(CFrame.lookAt(pos, pos + tangent), Vector3.new(36, 22, 76), Enum.Material.Sand)
	end

	-- World islands (private islands)
	for i = 1, Locations.MAX_PLOTS do
		local cf = Locations.islandCFrame(i)
		T:FillCylinder(CFrame.new(cf.Position.X, -8, cf.Position.Z), 24, Locations.ISLAND_RADIUS, Enum.Material.Sand)
	end
	-- Sail hotel island
	local sh = Locations.SAIL_HOTEL
	T:FillCylinder(CFrame.new(sh.X, -8, sh.Z), 24, 50, Enum.Material.Sand)
end

-- Invisible walls & boat water plane ------------------------------------------------
local function buildBoundaries(parent)
	local f = Kit.folder("Boundaries", parent)
	local function wall(center, size)
		Kit.box(f, size, CFrame.new(center), C.white, Enum.Material.ForceField, {
			Transparency = 1,
			CanQuery = false,
		})
	end
	local h = 1600
	wall(Vector3.new(1810, h / 2, 0), Vector3.new(20, h, 2400)) -- east
	wall(Vector3.new(-1050, h / 2, 1210), Vector3.new(2048, h, 20)) -- south (west half)
	wall(Vector3.new(450, h / 2, 1210), Vector3.new(2048, h, 20)) -- south (mid)
	wall(Vector3.new(1400, h / 2, 1210), Vector3.new(820, h, 20)) -- south (east)
	wall(Vector3.new(-1050, h / 2, -1210), Vector3.new(2048, h, 20))
	wall(Vector3.new(450, h / 2, -1210), Vector3.new(2048, h, 20))
	wall(Vector3.new(1400, h / 2, -1210), Vector3.new(820, h, 20))
	wall(Vector3.new(-3010, h / 2, 0), Vector3.new(20, h, 2048)) -- far west
	wall(Vector3.new(-3010, h / 2, 1200), Vector3.new(20, h, 400))
	wall(Vector3.new(-3010, h / 2, -1200), Vector3.new(20, h, 400))
	wall(Vector3.new(-2500, h / 2, 1410), Vector3.new(1100, h, 20)) -- sea south/north
	wall(Vector3.new(-1450, h / 2, 1410), Vector3.new(1100, h, 20))
	wall(Vector3.new(-2500, h / 2, -1410), Vector3.new(1100, h, 20))
	wall(Vector3.new(-1450, h / 2, -1410), Vector3.new(1100, h, 20))
	wall(Vector3.new(450, 1610, 0), Vector3.new(2048, 20, 2048)) -- ceiling
	wall(Vector3.new(-1950, 1610, 0), Vector3.new(2048, 20, 2048))

	-- invisible plane boats float on
	local water = Kit.folder("BoatWater", parent)
	local function plane(center: Vector3, size: Vector3)
		Kit.box(water, size, CFrame.new(center), C.white, Enum.Material.SmoothPlastic, {
			Transparency = 1,
			CanQuery = false,
			CollisionGroup = "BoatWater",
			CastShadow = false,
		})
	end
	plane(Vector3.new(-1425, -1.5, -700), Vector3.new(1050, 1, 1400))
	plane(Vector3.new(-2475, -1.5, -700), Vector3.new(1050, 1, 1400))
	plane(Vector3.new(-1425, -1.5, 700), Vector3.new(1050, 1, 1400))
	plane(Vector3.new(-2475, -1.5, 700), Vector3.new(1050, 1, 1400))
	plane(Vector3.new(-790, -1.5, -700), Vector3.new(308, 1, 80))
	plane(Vector3.new(-640, -1.5, -700), Vector3.new(120, 1, 200))
end

-- Roads -----------------------------------------------------------------------------
local roadsFolder

local function road(x1: number, z1: number, x2: number, z2: number, width: number, lift: number?)
	local a = Vector3.new(x1, 0, z1)
	local b = Vector3.new(x2, 0, z2)
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	local y = LAND + 0.05 + (lift or 0)
	local cf = CFrame.lookAt(Vector3.new(mid.X, y - 0.25, mid.Z), Vector3.new(b.X, y - 0.25, b.Z))
	Kit.box(roadsFolder, Vector3.new(width, 0.5, length), cf, C.asphalt, Enum.Material.Asphalt)
	-- centre line
	Kit.box(
		roadsFolder,
		Vector3.new(0.6, 0.05, length - 2),
		cf * CFrame.new(0, 0.27, 0),
		width >= 50 and C.yellow or C.line,
		Enum.Material.SmoothPlastic,
		{ CanCollide = false, CanQuery = false }
	)
	if width >= 50 then
		for _, side in ipairs({ -1, 1 }) do
			Kit.box(
				roadsFolder,
				Vector3.new(0.5, 0.05, length - 2),
				cf * CFrame.new(side * (width / 2 - 2), 0.27, 0),
				C.line,
				Enum.Material.SmoothPlastic,
				{ CanCollide = false, CanQuery = false }
			)
		end
	end
end

local function buildRoads(parent)
	roadsFolder = Kit.folder("Roads", parent)
	-- Desert highway (Sheikh Zayed-style), east from the city
	road(-160, 0, 1790, 0, 64)
	-- City grid: vertical streets (along z)
	local xs = { -840, -700, -560, -400, -280, -160 }
	for _, x in ipairs(xs) do
		if x == -280 then
			road(x, -420, x, -280, 30, 0.01)
			road(x, -140, x, 280, 30, 0.01)
		else
			road(x, -420, x, 420, 30, 0.01)
		end
	end
	-- horizontal streets (along x)
	local zs = { -420, -280, -140, 0, 140, 280, 420 }
	for _, z in ipairs(zs) do
		if z == 0 or z == 140 then
			road(-840, z, -560, z, 30, 0.02)
			road(-400, z, -160, z, 30, 0.02)
		else
			road(-840, z, -160, z, 30, 0.02)
		end
	end
	-- Palm causeway and trunk boulevard
	road(-1495, 0, -840, 0, 30, 0.03)
	-- Marina streets
	road(-560, -420, -560, -820, 30, 0.01)
	road(-880, -560, -560, -560, 26, 0.02)
	-- Port road
	road(-700, 420, -700, 560, 30, 0.01)
	-- Airport roads
	road(-60, 32, -60, 640, 30, 0.01)
	road(-60, 640, 520, 640, 30, 0.02)
	-- Sail hotel bridge
	road(-905, 330, -972, 330, 16, 0.03)
	road(-840, 330, -905, 330, 16, 0.02)
	-- Plot access roads
	for i = 1, Locations.MAX_PLOTS do
		local cf = Locations.plotCFrame(i)
		local gate = (cf * CFrame.new(Locations.PlotLayout.gate)).Position
		local sign = gate.Z < 0 and -1 or 1
		road(gate.X, sign * 32, gate.X, gate.Z, 30, 0.01)
	end
	-- Highway street lamps
	for x = -100, 1760, 130 do
		Kit.lamp(roadsFolder, Vector3.new(x, LAND, -36), 16, Vector3.new(0, 0, 1))
		Kit.lamp(roadsFolder, Vector3.new(x + 65, LAND, 36), 16, Vector3.new(0, 0, -1))
	end
	-- Highway gantry sign
	local gantry = Kit.model("HighwaySign", roadsFolder)
	for _, z in ipairs({ -36, 36 }) do
		Kit.box(gantry, Vector3.new(1.5, 24, 1.5), CFrame.new(60, LAND + 12, z), C.darkConcrete, Enum.Material.Metal)
	end
	local board = Kit.box(gantry, Vector3.new(2, 9, 74), CFrame.new(60, LAND + 22, 0), Color3.fromRGB(20, 110, 60), Enum.Material.SmoothPlastic)
	Kit.sign(board, Enum.NormalId.Left, "← DOWNTOWN DUBAI  ·  OIL FIELDS →", { pps = 10 })
	Kit.sign(board, Enum.NormalId.Right, "← OIL FIELDS  ·  DOWNTOWN DUBAI →", { pps = 10 })
end

-- Buildings ---------------------------------------------------------------------------
local GLASS = { C.glassBlue, C.glassTeal, C.glassSilver, C.glassGold, C.glassDark }

local WINDOW_DAY = Color3.fromRGB(48, 58, 70)

-- Horizontal floor band that lights up as windows at night (client-side)
local function windowBand(m, size: Vector3, cf: CFrame, round: boolean?)
	local band
	if round then
		band = Kit.vcyl(m, size.Y, size.X, cf, WINDOW_DAY, Enum.Material.Glass, { CanCollide = false, CanQuery = false })
	else
		band = Kit.box(m, size, cf, WINDOW_DAY, Enum.Material.Glass, { CanCollide = false, CanQuery = false })
	end
	band:SetAttribute("Seed", rng:NextNumber())
	CollectionService:AddTag(band, "WindowBand")
	return band
end

local function nightGlow(part: BasePart)
	part.Material = Enum.Material.SmoothPlastic
	CollectionService:AddTag(part, "NightGlow")
	return part
end

local DECOR = { CanCollide = false, CanQuery = false, CastShadow = false }

-- Vertical aluminium mullion fins on the faces of a w x d volume between
-- heights y0 and y1. `faces` = "all" | "frontback" | "sides".
local function facadeFins(m, x: number, z: number, w: number, d: number, y0: number, y1: number, color: Color3, spacing: number?, faces: string?)
	local h = y1 - y0
	local cy = (y0 + y1) / 2
	spacing = spacing or 7
	faces = faces or "all"
	local function along(len: number, place)
		local n = math.max(2, math.floor(len / spacing))
		for k = 1, n - 1 do
			place(-len / 2 + k * len / n)
		end
	end
	if faces ~= "sides" then
		for _, s in ipairs({ -1, 1 }) do
			along(w, function(off)
				Kit.box(m, Vector3.new(0.5, h, 1.1), CFrame.new(x + off, cy, z + s * (d / 2 + 0.45)), color, Enum.Material.Metal, DECOR)
			end)
		end
	end
	if faces ~= "frontback" then
		for _, s in ipairs({ -1, 1 }) do
			along(d, function(off)
				Kit.box(m, Vector3.new(1.1, h, 0.5), CFrame.new(x + s * (w / 2 + 0.45), cy, z + off), color, Enum.Material.Metal, DECOR)
			end)
		end
	end
end

-- Corner columns that frame a glass volume
local function cornerColumns(m, x: number, z: number, w: number, d: number, y0: number, y1: number, color: Color3)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Kit.box(m, Vector3.new(1.8, y1 - y0, 1.8), CFrame.new(x + sx * w / 2, (y0 + y1) / 2, z + sz * d / 2), color, Enum.Material.Metal, { CastShadow = false })
		end
	end
end

-- Floor bands (spandrels) that light up as windows at night
local function bands(m, x: number, z: number, w: number, d: number, y0: number, y1: number, step: number, cf: CFrame?)
	for y = y0 + step * 0.6, y1 - 2, step do
		local at = cf and (cf * CFrame.new(0, y - cf.Position.Y, 0)) or CFrame.new(x, y, z)
		windowBand(m, Vector3.new(w + 0.4, 1.4, d + 0.4), at)
	end
end

-- Two-storey podium: plinth, glass lobby, columns, lit canopy and planters.
-- Footprint and height (top at LAND + 11) are fixed: landmark signs and doors
-- are placed against them.
local function podium(m, x: number, z: number, w: number, d: number, frame: Color3)
	Kit.box(m, Vector3.new(w + 12, 4, d + 12), CFrame.new(x, LAND + 2, z), C.concrete, Enum.Material.Limestone)
	Kit.box(m, Vector3.new(w + 10, 6, d + 10), CFrame.new(x, LAND + 7, z), Color3.fromRGB(150, 190, 215), Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.25 })
	Kit.box(m, Vector3.new(w + 12, 1, d + 12), CFrame.new(x, LAND + 10.5, z), frame, Enum.Material.Metal)
	-- lobby columns along the entrance (north) face
	local fz = z - (d + 10) / 2 - 0.6
	local cols = math.max(3, math.floor((w + 10) / 10))
	for k = 0, cols do
		local cx = x - (w + 10) / 2 + k * (w + 10) / cols
		Kit.box(m, Vector3.new(1.2, 6, 1.2), CFrame.new(cx, LAND + 7, fz), frame, Enum.Material.Metal, { CastShadow = false })
	end
	-- entrance canopy with a warm downlight strip
	Kit.box(m, Vector3.new(16, 0.6, 7), CFrame.new(x, LAND + 8.6, z - d / 2 - 8.5), frame, Enum.Material.Metal, { CanCollide = false })
	nightGlow(Kit.box(m, Vector3.new(14, 0.2, 0.5), CFrame.new(x, LAND + 8.2, z - d / 2 - 11.6), C.warmLight, Enum.Material.Neon, DECOR))
	-- planters either side of the entrance
	for _, s in ipairs({ -1, 1 }) do
		Kit.hedge(m, CFrame.new(x + s * 12, LAND, z - d / 2 - 8.5), Vector3.new(5, 2, 3))
	end
end

-- Rooftop crowns: every tower gets one of these
local function crown(m, x: number, z: number, w: number, d: number, top: number, color: Color3, frame: Color3, reflect: number)
	local kind = rng:NextInteger(1, 7)
	if kind == 1 then
		-- plant room + antenna with an aircraft warning light
		Kit.box(m, Vector3.new(w * 0.5, 6, d * 0.5), CFrame.new(x, top + 3, z), C.darkConcrete, Enum.Material.Metal)
		Kit.vcyl(m, 34, 1, CFrame.new(x, top + 23, z), C.darkConcrete, Enum.Material.Metal, { CanCollide = false })
		Kit.ball(m, 2, CFrame.new(x, top + 40, z), Color3.fromRGB(255, 60, 60), Enum.Material.Neon, { CanCollide = false })
	elseif kind == 2 then
		-- glass lantern with an LED ring
		Kit.box(m, Vector3.new(w * 0.8, 10, d * 0.8), CFrame.new(x, top + 5, z), color, Enum.Material.Glass, { Reflectance = reflect })
		nightGlow(Kit.box(m, Vector3.new(w * 0.8 + 0.4, 1.2, d * 0.8 + 0.4), CFrame.new(x, top + 9, z), Color3.fromRGB(120, 200, 255), Enum.Material.Neon, { CanCollide = false }))
	elseif kind == 3 then
		-- helipad
		Kit.box(m, Vector3.new(w * 0.7, 3, d * 0.7), CFrame.new(x, top + 1.5, z), C.darkConcrete, Enum.Material.Concrete)
		local pad = Kit.vcyl(m, 0.5, math.min(w, d) * 0.65, CFrame.new(x, top + 3.25, z), Color3.fromRGB(60, 60, 66), Enum.Material.Concrete)
		Kit.sign(pad, Enum.NormalId.Right, "H", { pps = 4 })
	elseif kind == 4 then
		-- stepped ziggurat with a gold cap
		for k = 1, 3 do
			local f = 1 - k * 0.22
			Kit.box(m, Vector3.new(w * f, 4, d * f), CFrame.new(x, top + k * 4 - 2, z), k == 3 and C.gold or frame, Enum.Material.Metal)
		end
	elseif kind == 5 then
		-- four crown blades rising from the corners, lit at the tips
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				Kit.box(m, Vector3.new(1.6, 22, 1.6), CFrame.new(x + sx * (w / 2 - 0.8), top + 11, z + sz * (d / 2 - 0.8)), C.gold, Enum.Material.Metal, { CanCollide = false })
				nightGlow(Kit.box(m, Vector3.new(1.7, 2, 1.7), CFrame.new(x + sx * (w / 2 - 0.8), top + 22, z + sz * (d / 2 - 0.8)), C.warmLight, Enum.Material.Neon, DECOR))
			end
		end
		Kit.box(m, Vector3.new(w * 0.6, 8, d * 0.6), CFrame.new(x, top + 4, z), color, Enum.Material.Glass, { Reflectance = reflect })
	elseif kind == 6 then
		-- sky pool deck with glass balustrade
		Kit.box(m, Vector3.new(w, 1.2, d), CFrame.new(x, top + 0.6, z), Color3.fromRGB(225, 215, 195), Enum.Material.Marble)
		nightGlow(Kit.box(m, Vector3.new(w * 0.7, 0.4, d * 0.4), CFrame.new(x, top + 1.3, z + d * 0.15), Color3.fromRGB(70, 190, 230), Enum.Material.Glass, { Transparency = 0.15, Reflectance = 0.2, CanCollide = false }))
		for _, s in ipairs({ -1, 1 }) do
			Kit.box(m, Vector3.new(w, 3, 0.3), CFrame.new(x, top + 2.7, z + s * (d / 2 - 0.15)), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, { Transparency = 0.6 })
			Kit.box(m, Vector3.new(0.3, 3, d), CFrame.new(x + s * (w / 2 - 0.15), top + 2.7, z), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, { Transparency = 0.6 })
		end
		Kit.box(m, Vector3.new(w * 0.3, 6, d * 0.3), CFrame.new(x, top + 4.2, z - d * 0.28), C.darkConcrete, Enum.Material.Metal)
	else
		-- slender needle spire
		Kit.box(m, Vector3.new(w * 0.4, 8, d * 0.4), CFrame.new(x, top + 4, z), frame, Enum.Material.Metal)
		Kit.vcyl(m, 50, 2.4, CFrame.new(x, top + 33, z), C.glassSilver, Enum.Material.Metal, { CanCollide = false })
		Kit.vcyl(m, 20, 1, CFrame.new(x, top + 68, z), C.glassSilver, Enum.Material.Metal, { CanCollide = false })
		nightGlow(Kit.ball(m, 1.6, CFrame.new(x, top + 78.5, z), Color3.fromRGB(255, 60, 60), Enum.Material.Neon, { CanCollide = false }))
	end
end

local TOWER_STYLES = { "curtain", "stepped", "twist", "round", "octagon", "slant", "balcony", "twin", "curtain", "slant" }

-- A city tower. `style` picks the architecture (random when nil);
-- opts.fins = false keeps the facades flat (for towers with signs on them).
local function glassTower(parent, x: number, z: number, w: number, d: number, h: number, style: string?, opts)
	opts = opts or {}
	local m = Kit.model("Tower", parent)
	local color = GLASS[rng:NextInteger(1, #GLASS)]
	local reflect = rng:NextNumber(0.15, 0.35)
	local frame = ({ C.concrete, C.darkConcrete, Color3.fromRGB(230, 230, 232), C.gold })[rng:NextInteger(1, 4)]
	local fins = opts.fins ~= false
	podium(m, x, z, w, d, frame)
	style = style or TOWER_STYLES[rng:NextInteger(1, #TOWER_STYLES)]
	if style == "box" then
		style = "curtain"
	end
	if style == "twin" and w < 30 then
		style = "curtain"
	end
	m:SetAttribute("Style", style)
	local base = LAND + 11
	local top = base
	local bandStep = rng:NextNumber(14, 20)
	if style == "stepped" then
		local segments = 3
		for i = 1, segments do
			local sh = h / segments
			local scale = 1 - (i - 1) * 0.2
			local sw, sd = w * scale, d * scale
			Kit.box(m, Vector3.new(sw, sh, sd), CFrame.new(x, top + sh / 2, z), color, Enum.Material.Glass, { Reflectance = reflect })
			bands(m, x, z, sw, sd, top, top + sh, bandStep)
			if fins then
				facadeFins(m, x, z, sw, sd, top, top + sh - 1, frame, 9)
			end
			Kit.box(m, Vector3.new(sw + 2.4, 1.4, sd + 2.4), CFrame.new(x, top + sh, z), frame, Enum.Material.Metal)
			top += sh
		end
	elseif style == "twist" then
		local slabs = 16
		local sh = h / slabs
		for i = 1, slabs do
			local cf = CFrame.new(x, top + sh / 2, z) * CFrame.Angles(0, math.rad(i * 90 / slabs), 0)
			Kit.box(m, Vector3.new(w, sh - 1, d), cf, color, Enum.Material.Glass, { Reflectance = reflect })
			windowBand(m, Vector3.new(w + 0.4, 1, d + 0.4), cf * CFrame.new(0, sh / 2 - 0.5, 0))
			-- slab edge highlight
			Kit.box(m, Vector3.new(w + 1.2, 0.4, d + 1.2), cf * CFrame.new(0, sh / 2, 0), frame, Enum.Material.Metal, DECOR)
			top += sh
		end
	elseif style == "round" then
		local dia = math.min(w, d)
		Kit.vcyl(m, h, dia, CFrame.new(x, top + h / 2, z), color, Enum.Material.Glass, { Reflectance = reflect })
		for y = top + bandStep * 0.6, top + h - 2, bandStep do
			windowBand(m, Vector3.new(dia + 0.4, 1.4, dia + 0.4), CFrame.new(x, y, z), true)
		end
		if fins then
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				local p = Vector3.new(x + math.cos(a) * (dia / 2 + 0.3), top + h / 2, z + math.sin(a) * (dia / 2 + 0.3))
				Kit.box(m, Vector3.new(0.6, h, 1.2), CFrame.lookAt(p, Vector3.new(x, p.Y, z)), frame, Enum.Material.Metal, DECOR)
			end
		end
		Kit.vcyl(m, 2, dia + 2, CFrame.new(x, top + h + 1, z), frame, Enum.Material.Metal)
		top += h + 2
	elseif style == "octagon" then
		-- chamfered plan: two crossed slabs plus four diagonal corner fills
		local c = math.min(w, d) * 0.22
		Kit.box(m, Vector3.new(w, h, d - 2 * c), CFrame.new(x, top + h / 2, z), color, Enum.Material.Glass, { Reflectance = reflect })
		Kit.box(m, Vector3.new(w - 2 * c, h, d), CFrame.new(x, top + h / 2, z), color, Enum.Material.Glass, { Reflectance = reflect })
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local cx, cz = x + sx * (w / 2 - c), z + sz * (d / 2 - c)
				Kit.box(m, Vector3.new(c * math.sqrt(2), h, c * math.sqrt(2)), CFrame.new(cx, top + h / 2, cz) * CFrame.Angles(0, math.rad(45), 0), C.glassDark, Enum.Material.Glass, { Reflectance = reflect })
				-- lit chamfer edge
				local ex, ez = cx + sx * c / 2, cz + sz * c / 2
				nightGlow(Kit.box(m, Vector3.new(0.5, h * 0.96, 0.5), CFrame.new(ex + sx * 0.1, top + h * 0.49, ez + sz * 0.1), C.warmLight, Enum.Material.Neon, DECOR))
			end
		end
		for y = top + bandStep * 0.6, top + h - 2, bandStep do
			windowBand(m, Vector3.new(w + 0.4, 1.4, d - 2 * c), CFrame.new(x, y, z))
			windowBand(m, Vector3.new(w - 2 * c, 1.4, d + 0.4), CFrame.new(x, y, z))
		end
		top += h
	elseif style == "slant" then
		-- angular tower with a sloped glass roof (lit ridge at night)
		Kit.box(m, Vector3.new(w, h, d), CFrame.new(x, top + h / 2, z), color, Enum.Material.Glass, { Reflectance = reflect })
		bands(m, x, z, w, d, top, top + h, bandStep)
		if fins then
			facadeFins(m, x, z, w, d, top, top + h, frame)
		end
		cornerColumns(m, x, z, w, d, top, top + h, frame)
		top += h
		local rise = math.min(w, d) * rng:NextNumber(0.7, 1.1)
		local turn = rng:NextInteger(0, 3)
		local size = (turn % 2 == 0) and Vector3.new(w, rise, d) or Vector3.new(d, rise, w)
		local roofCF = CFrame.new(x, top + rise / 2, z) * CFrame.Angles(0, turn * math.pi / 2, 0)
		Kit.wedge(m, size, roofCF, color, Enum.Material.Glass, { Reflectance = reflect })
		local slope = math.sqrt(size.Z ^ 2 + rise ^ 2)
		nightGlow(Kit.box(m, Vector3.new(size.X + 0.4, 0.5, 0.5), roofCF * CFrame.new(0, rise / 2, size.Z / 2), C.warmLight, Enum.Material.Neon, DECOR))
		for _, s in ipairs({ -1, 1 }) do
			Kit.box(m, Vector3.new(0.8, 0.8, slope), roofCF * CFrame.new(s * size.X / 2, 0, 0) * CFrame.Angles(-math.atan2(rise, size.Z), 0, 0), frame, Enum.Material.Metal, DECOR)
		end
		top += rise
		m.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
		return m, top -- the slope is the crown
	elseif style == "balcony" then
		-- residential tower: recessed glass with white balcony slabs
		local glass = Color3.fromRGB(120, 160, 185)
		Kit.box(m, Vector3.new(w, h, d), CFrame.new(x, top + h / 2, z), glass, Enum.Material.Glass, { Reflectance = reflect })
		local step = 12
		for y = top + step, top + h - 4, step do
			windowBand(m, Vector3.new(w + 0.2, 1.2, d + 0.2), CFrame.new(x, y - 5, z))
			for _, s in ipairs({ -1, 1 }) do
				Kit.box(m, Vector3.new(w - 2, 0.8, 3.2), CFrame.new(x, y, z + s * (d / 2 + 1.5)), C.white, Enum.Material.Concrete, { CastShadow = true })
				Kit.box(m, Vector3.new(w - 2, 2.4, 0.2), CFrame.new(x, y + 1.6, z + s * (d / 2 + 3)), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, { Transparency = 0.6, CanCollide = false, CastShadow = false })
			end
		end
		cornerColumns(m, x, z, w, d, top, top + h, C.white)
		top += h
	elseif style == "twin" then
		-- twin towers joined by a sky bridge
		local tw = w * 0.4
		local heights = { h, h * 0.88 }
		for i, sx in ipairs({ -1, 1 }) do
			local cx = x + sx * w * 0.3
			local th = heights[i]
			Kit.box(m, Vector3.new(tw, th, d), CFrame.new(cx, top + th / 2, z), color, Enum.Material.Glass, { Reflectance = reflect })
			bands(m, cx, z, tw, d, top, top + th, bandStep)
			if fins then
				facadeFins(m, cx, z, tw, d, top, top + th, frame, 6, "frontback")
			end
			Kit.box(m, Vector3.new(tw * 0.6, 10, d * 0.6), CFrame.new(cx, top + th + 5, z), frame, Enum.Material.Metal)
			Kit.vcyl(m, 26, 1.2, CFrame.new(cx, top + th + 23, z), C.glassSilver, Enum.Material.Metal, { CanCollide = false })
		end
		local by = top + h * 0.62
		local span = w * 0.6 - tw + 1
		Kit.box(m, Vector3.new(span, 8, d * 0.5), CFrame.new(x, by, z), C.glassSilver, Enum.Material.Glass, { Reflectance = 0.3 })
		nightGlow(Kit.box(m, Vector3.new(span, 0.5, d * 0.5 + 0.2), CFrame.new(x, by - 4, z), C.warmLight, Enum.Material.Neon, DECOR))
		top += heights[2]
		m.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
		return m, top
	else -- "curtain"
		Kit.box(m, Vector3.new(w, h, d), CFrame.new(x, top + h / 2, z), color, Enum.Material.Glass, { Reflectance = reflect })
		bands(m, x, z, w, d, top, top + h, bandStep)
		if fins then
			facadeFins(m, x, z, w, d, top, top + h, frame)
			cornerColumns(m, x, z, w, d, top, top + h, frame)
		end
		top += h
	end
	-- corner light strips (glow at night)
	if style == "curtain" or style == "stepped" then
		local out = (fins and style == "curtain") and 1.1 or 0.25 -- against the corner column, or the glass
		for _, sx in ipairs({ -1, 1 }) do
			nightGlow(Kit.box(m, Vector3.new(0.6, (top - base) * 0.95, 0.6), CFrame.new(x + sx * (w / 2 + out), base + (top - base) * 0.48, z - d / 2 - out), C.warmLight, Enum.Material.Neon, DECOR))
		end
	end
	local cw, cd = w, d
	if style == "stepped" then
		cw, cd = w * 0.6, d * 0.6
	elseif style == "round" or style == "twist" then
		-- round tops and the 90-degree twisted top slab: keep the crown inside the footprint
		cw, cd = math.min(w, d) * 0.7, math.min(w, d) * 0.7
	end
	crown(m, x, z, cw, cd, top, color, frame, reflect)
	m.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
	return m, top
end

-- Sky Tower (tallest tower in the world, Y-shaped stepped plan)
local function buildSkyTower(parent)
	local m = Kit.model("SkyTower", parent)
	local base = Locations.BURJ
	local color = Color3.fromRGB(195, 205, 215)
	local tiers = 13
	local tierH = 48
	local angles = { math.rad(90), math.rad(210), math.rad(330) }
	-- podium
	Kit.vcyl(m, 1, 110, CFrame.new(base + Vector3.new(0, 0.5, 0)), C.concrete, Enum.Material.Marble)
	for t = 0, tiers - 1 do
		local y = LAND + 1 + t * tierH + tierH / 2
		for k, a in ipairs(angles) do
			local progress = (t + (k - 1) * 0.33) / (tiers + 1)
			local length = 72 * (1 - progress)
			if length > 4 then
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				local center = Vector3.new(base.X, y, base.Z) + dir * (length / 2)
				Kit.box(m, Vector3.new(24, tierH, length), CFrame.lookAt(center, center + dir), color, Enum.Material.Glass, {
					Reflectance = 0.3,
				})
				-- night accent fin
				nightGlow(Kit.box(
					m,
					Vector3.new(0.5, tierH * 0.9, 0.5),
					CFrame.new(Vector3.new(base.X, y, base.Z) + dir * (length + 0.3)),
					C.warmLight,
					Enum.Material.Neon,
					{ CanCollide = false, CanQuery = false }
				))
				for fy = -tierH / 2 + 8, tierH / 2 - 4, 12 do
					windowBand(m, Vector3.new(24.4, 1.2, length), CFrame.lookAt(center, center + dir) * CFrame.new(0, fy, 0))
				end
			end
		end
	end
	local coreTop = LAND + 1 + tiers * tierH
	Kit.vcyl(m, coreTop - LAND, 30, CFrame.new(base.X, (coreTop + LAND) / 2, base.Z), color, Enum.Material.Glass, { Reflectance = 0.3 })
	-- upper shaft & spire
	local deckY = Locations.BURJ_DECK_HEIGHT
	Kit.vcyl(m, deckY - coreTop + 20, 22, CFrame.new(base.X, (coreTop + deckY + 20) / 2, base.Z), color, Enum.Material.Glass, { Reflectance = 0.3 })
	Kit.vcyl(m, 120, 12, CFrame.new(base.X, deckY + 80, base.Z), color, Enum.Material.Metal, { Reflectance = 0.2 })
	Kit.vcyl(m, 90, 5, CFrame.new(base.X, deckY + 185, base.Z), C.glassSilver, Enum.Material.Metal)
	local tip = Kit.ball(m, 5, CFrame.new(base.X, deckY + 232, base.Z), Color3.fromRGB(255, 50, 50), Enum.Material.Neon)
	Kit.light(tip, Color3.fromRGB(255, 60, 60), 60, 2)

	-- observation deck
	local deck = Kit.vcyl(m, 2, 70, CFrame.new(base.X, deckY - 1, base.Z), C.darkConcrete, Enum.Material.Marble)
	deck.Name = "SkyDeck"
	for i = 0, 23 do
		local a = (i / 24) * math.pi * 2
		local p = Vector3.new(base.X + math.cos(a) * 34, deckY + 3, base.Z + math.sin(a) * 34)
		Kit.box(m, Vector3.new(9.2, 6, 0.5), CFrame.lookAt(p, Vector3.new(base.X, deckY + 3, base.Z)), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, {
			Transparency = 0.6,
		})
	end
	Kit.box(m, Vector3.new(14, 10, 14), CFrame.new(base.X, deckY + 5, base.Z), C.darkConcrete, Enum.Material.Metal)
	local down = Kit.box(m, Vector3.new(4, 7, 1), CFrame.new(base.X, deckY + 3.5, base.Z - 7.6), C.gold, Enum.Material.Foil)
	down.Name = "DeckElevator"
	Kit.prompt(down, "Ride down", "Elevator", { attributes = { Teleport = "skydeck_down" } })
	refs.skyDeckSpawn = CFrame.new(base.X, deckY + 4, base.Z - 20)

	-- ground elevator lobby (north side, facing the street)
	local lobby = Kit.box(m, Vector3.new(16, 12, 4), CFrame.new(base.X, LAND + 7, base.Z - 54), C.gold, Enum.Material.Foil)
	lobby.Name = "TowerElevator"
	Kit.sign(lobby, Enum.NormalId.Front, "SKY DECK ▲", { pps = 8, color = Color3.fromRGB(40, 30, 10) })
	Kit.prompt(lobby, "Ride to Sky Deck", "Sky Tower Elevator", { attributes = { Teleport = "skydeck_up" }, distance = 16 })
	refs.skyDeckGround = CFrame.new(base.X, LAND + 4, base.Z - 68)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return m
end

local function buildDowntownPlaza(parent)
	local m = Kit.model("DowntownPlaza", parent)
	-- lake rim
	local lakeC = Vector3.new(-480, LAND, 65)
	for _, s in ipairs({ { 0, -37, 134, 4 }, { 0, 37, 134, 4 }, { -67, 0, 4, 78 }, { 67, 0, 4, 78 } }) do
		Kit.box(m, Vector3.new(s[3], 2, s[4]), CFrame.new(lakeC.X + s[1], LAND - 0.5, lakeC.Z + s[2]), C.concrete, Enum.Material.Marble)
	end
	-- dancing fountain jets
	for i = -3, 3 do
		local jet = Kit.vcyl(m, 14, 1.2, CFrame.new(lakeC.X + i * 14, 7, lakeC.Z), Color3.fromRGB(220, 240, 255), Enum.Material.Neon, {
			CanCollide = false,
			CanQuery = false,
			Transparency = 0.4,
		})
		jet.Name = "FountainJet"
		CollectionService:AddTag(jet, "FountainJet")
	end
	-- plaza paving
	Kit.box(m, Vector3.new(130, 0.4, 150), CFrame.new(-480, LAND + 0.1, 180), Color3.fromRGB(225, 215, 195), Enum.Material.Marble)
	for _, x in ipairs({ -530, -430 }) do
		for z = 120, 250, 40 do
			Kit.palm(m, Vector3.new(x, LAND, z), 18, rng)
		end
	end
	-- gardens, hedges and benches around the plaza
	for _, x in ipairs({ -515, -445 }) do
		Kit.hedge(m, CFrame.new(x, LAND + 0.3, 175), Vector3.new(4, 2.5, 90))
		for z = 135, 215, 40 do
			Kit.flowerBed(m, CFrame.new(x + (x < -480 and 8 or -8), LAND + 0.3, z), 6, 10, rng)
			Kit.bench(m, CFrame.new(x + (x < -480 and 16 or -16), LAND + 0.3, z + 18) * CFrame.Angles(0, x < -480 and math.pi / 2 or -math.pi / 2, 0))
		end
	end
	-- fountain spray
	for i = -3, 3 do
		local nozzle = Kit.box(m, Vector3.new(1, 0.4, 1), CFrame.new(lakeC.X + i * 14, 0.2, lakeC.Z), C.concrete, Enum.Material.Metal, { CanCollide = false })
		local spray = Instance.new("ParticleEmitter")
		spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
		spray.Color = ColorSequence.new(Color3.fromRGB(230, 245, 255))
		spray.LightEmission = 0.4
		spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.5) })
		spray.Lifetime = NumberRange.new(1.2, 1.6)
		spray.Speed = NumberRange.new(28, 34)
		spray.SpreadAngle = Vector2.new(6, 6)
		spray.Acceleration = Vector3.new(0, -30, 0)
		spray.EmissionDirection = Enum.NormalId.Top
		spray.Rate = 26
		spray.Parent = nozzle
		CollectionService:AddTag(spray, "QualityParticle")
	end
	-- global leaderboard screen
	local frame = Kit.box(m, Vector3.new(60, 34, 2), CFrame.new(-480, LAND + 21, 236), Color3.fromRGB(15, 15, 20), Enum.Material.SmoothPlastic)
	Kit.box(m, Vector3.new(4, 6, 4), CFrame.new(-500, LAND + 2, 236), C.darkConcrete, Enum.Material.Metal)
	Kit.box(m, Vector3.new(4, 6, 4), CFrame.new(-460, LAND + 2, 236), C.darkConcrete, Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Leaderboard"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Brightness = 1.3
	gui.Parent = frame
	refs.leaderboardGui = gui
	-- face the screen toward the plaza (-Z)
	frame.CFrame = CFrame.lookAt(frame.Position, frame.Position + Vector3.new(0, 0, -1))

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CitySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(-480, LAND + 0.5, 150)
	spawn.Material = Enum.Material.Marble
	spawn.Color = C.gold
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = m
	-- helipad on the plaza
	local pad = Kit.vcyl(m, 0.6, 30, CFrame.new(Locations.HeliPads[2] + Vector3.new(0, 0.3, 0)), Color3.fromRGB(60, 60, 66), Enum.Material.Concrete)
	Kit.sign(pad, Enum.NormalId.Right, "H", { pps = 6, color = C.white })
end

-- Landmark helpers -------------------------------------------------------------------
local function landmarkSign(part: BasePart, face: Enum.NormalId, text: string, color: Color3?)
	Kit.sign(part, face, text, { pps = 6, color = color or C.white })
end

local function buildMall(parent)
	local m = Kit.model("GrandMall", parent)
	local c = Vector3.new(-280, LAND, -210)
	Kit.box(m, Vector3.new(190, 30, 100), CFrame.new(c + Vector3.new(0, 15, 0)), Color3.fromRGB(235, 225, 210), Enum.Material.Limestone)
	Kit.ball(m, 60, CFrame.new(c + Vector3.new(0, 30, 0)), Color3.fromRGB(170, 210, 240), Enum.Material.Glass, { Transparency = 0.3, Reflectance = 0.3 })
	local front = Kit.box(m, Vector3.new(60, 22, 2), CFrame.new(c + Vector3.new(0, 11, 51)), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.2 })
	local banner = Kit.box(m, Vector3.new(120, 10, 1), CFrame.new(c + Vector3.new(0, 26, 50.6)), Color3.fromRGB(30, 20, 10), Enum.Material.SmoothPlastic, { CanCollide = false })
	landmarkSign(banner, Enum.NormalId.Back, "GRAND MALL", C.gold)
	Kit.prompt(front, "Luxury Shop", "Grand Mall Boutiques", { attributes = { OpenPanel = "shop", OpenTab = "limited" }, distance = 18 })
	for x = -80, 80, 40 do
		Kit.palm(m, c + Vector3.new(x, 0, 62), 16, rng)
	end
end

local function buildDealer(parent)
	local m = Kit.model("EmiratesMotors", parent)
	local c = Vector3.new(-220, LAND, 70)
	Kit.box(m, Vector3.new(86, 1, 106), CFrame.new(c + Vector3.new(0, 0.5, 0)), Color3.fromRGB(230, 230, 235), Enum.Material.Marble)
	Kit.box(m, Vector3.new(86, 2, 106), CFrame.new(c + Vector3.new(0, 22, 0)), C.white, Enum.Material.SmoothPlastic)
	for _, x in ipairs({ -42, 42 }) do
		Kit.box(m, Vector3.new(2, 22, 106), CFrame.new(c + Vector3.new(x, 11, 0)), Color3.fromRGB(160, 200, 230), Enum.Material.Glass, { Transparency = 0.5 })
	end
	Kit.box(m, Vector3.new(86, 22, 2), CFrame.new(c + Vector3.new(0, 11, -52)), Color3.fromRGB(160, 200, 230), Enum.Material.Glass, { Transparency = 0.5 })
	local banner = Kit.box(m, Vector3.new(70, 8, 1), CFrame.new(c + Vector3.new(0, 27, 53)), Color3.fromRGB(150, 20, 30), Enum.Material.SmoothPlastic)
	landmarkSign(banner, Enum.NormalId.Back, "EMIRATES MOTORS")
	local desk = Kit.box(m, Vector3.new(16, 4, 4), CFrame.new(c + Vector3.new(0, 3, 44)), C.gold, Enum.Material.Marble)
	Kit.prompt(desk, "Browse Cars", "Emirates Motors", { attributes = { OpenPanel = "shop", OpenTab = "car" }, distance = 16 })
	refs.dealerDisplays = {
		CFrame.new(c + Vector3.new(-22, 4, -20)) * CFrame.Angles(0, math.rad(30), 0),
		CFrame.new(c + Vector3.new(22, 4, -20)) * CFrame.Angles(0, math.rad(-30), 0),
		CFrame.new(c + Vector3.new(0, 4, 10)),
	}
end

local function buildExchange(parent)
	local m = Kit.model("OilExchange", parent)
	local c = Vector3.new(-630, LAND, 210)
	glassTower(m, c.X, c.Z - 10, 60, 50, 160, "curtain", { fins = false })
	local ticker = Kit.box(m, Vector3.new(70, 10, 1), CFrame.new(c + Vector3.new(0, 30, 15.4)), Color3.fromRGB(10, 10, 14), Enum.Material.SmoothPlastic)
	local _, label = Kit.sign(ticker, Enum.NormalId.Back, "DUBAI OIL EXCHANGE", {
		pps = 8,
		color = Color3.fromRGB(80, 255, 120),
		font = Enum.Font.Code,
		bg = Color3.fromRGB(5, 5, 8),
	})
	refs.exchangeLabel = label
	local door = Kit.box(m, Vector3.new(20, 12, 2), CFrame.new(c + Vector3.new(0, 6, 21)), C.gold, Enum.Material.Glass, { Transparency = 0.3 })
	Kit.prompt(door, "Trade Oil", "Dubai Oil Exchange", { attributes = { OpenPanel = "market" }, distance = 18 })
	Kit.box(m, Vector3.new(30, 0.4, 20), CFrame.new(c + Vector3.new(0, 0.2, 32)), Color3.fromRGB(225, 215, 195), Enum.Material.Marble)
end

local function buildBusinessBay(parent)
	local m = Kit.model("BusinessBayCenter", parent)
	local c = Vector3.new(-630, LAND, -210)
	glassTower(m, c.X - 22, c.Z - 15, 34, 34, 200, "box")
	glassTower(m, c.X + 22, c.Z - 15, 34, 34, 200, "box")
	Kit.box(m, Vector3.new(14, 6, 34), CFrame.new(c + Vector3.new(0, 140, -15)), C.glassSilver, Enum.Material.Glass, { Reflectance = 0.3 })
	local door = Kit.box(m, Vector3.new(24, 12, 2), CFrame.new(c + Vector3.new(0, 6, 9)), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.3 })
	local banner = Kit.box(m, Vector3.new(50, 6, 1), CFrame.new(c + Vector3.new(0, 14, 8.5)), Color3.fromRGB(20, 40, 70), Enum.Material.SmoothPlastic)
	landmarkSign(banner, Enum.NormalId.Back, "BUSINESS BAY CENTER")
	Kit.prompt(door, "Invest", "Business Bay Center", { attributes = { OpenPanel = "business" }, distance = 18 })
end

local function buildCarMeet(parent)
	local m = Kit.model("CarMeetPlaza", parent)
	local c = Locations.CAR_MEET
	Kit.box(m, Vector3.new(200, 0.4, 104), CFrame.new(c + Vector3.new(0, 0.2, 0)), Color3.fromRGB(40, 40, 46), Enum.Material.Asphalt)
	for x = -90, 90, 18 do
		Kit.box(m, Vector3.new(0.5, 0.05, 24), CFrame.new(c + Vector3.new(x, 0.43, -38)), C.line, Enum.Material.SmoothPlastic, { CanCollide = false })
		Kit.box(m, Vector3.new(0.5, 0.05, 24), CFrame.new(c + Vector3.new(x, 0.43, 38)), C.line, Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	local arch = Kit.box(m, Vector3.new(60, 6, 2), CFrame.new(c + Vector3.new(0, 18, -54)), Color3.fromRGB(20, 20, 25), Enum.Material.SmoothPlastic)
	landmarkSign(arch, Enum.NormalId.Front, "CAR MEET PLAZA", Color3.fromRGB(255, 80, 200))
	landmarkSign(arch, Enum.NormalId.Back, "CAR MEET PLAZA", Color3.fromRGB(255, 80, 200))
	for _, x in ipairs({ -29, 29 }) do
		Kit.box(m, Vector3.new(2, 18, 2), CFrame.new(c + Vector3.new(x, 9, -54)), Color3.fromRGB(255, 80, 200), Enum.Material.Neon)
	end
	for x = -95, 95, 63 do
		Kit.lamp(m, c + Vector3.new(x, 0, 0), 14, Vector3.new(0, 0, 1))
	end
	local kiosk = Kit.box(m, Vector3.new(8, 8, 8), CFrame.new(c + Vector3.new(0, 4, 0)), Color3.fromRGB(255, 80, 200), Enum.Material.Neon, { Transparency = 0.3 })
	Kit.prompt(kiosk, "Host / Join Events", "Car Meet Plaza", { attributes = { OpenPanel = "social", OpenTab = "events" }, distance = 16 })
end

local function buildRealEstateOffice(parent)
	local m = Kit.model("PalmRealEstate", parent)
	local c = Vector3.new(-770, LAND, 70)
	Kit.box(m, Vector3.new(60, 24, 40), CFrame.new(c + Vector3.new(0, 12, 0)), Color3.fromRGB(240, 235, 225), Enum.Material.Limestone)
	Kit.box(m, Vector3.new(64, 2, 44), CFrame.new(c + Vector3.new(0, 25, 0)), C.gold, Enum.Material.Foil)
	local door = Kit.box(m, Vector3.new(14, 12, 1), CFrame.new(c + Vector3.new(0, 6, -20.5)), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.3 })
	local banner = Kit.box(m, Vector3.new(46, 5, 1), CFrame.new(c + Vector3.new(0, 18, -20.6)), Color3.fromRGB(20, 60, 50), Enum.Material.SmoothPlastic)
	landmarkSign(banner, Enum.NormalId.Front, "PALM REAL ESTATE")
	Kit.prompt(door, "Buy Property", "Palm Real Estate", { attributes = { OpenPanel = "shop", OpenTab = "properties" }, distance = 16 })
end

-- Streetscape ------------------------------------------------------------------------
local XB = { { -825, -715 }, { -685, -575 }, { -545, -415 }, { -385, -295 }, { -265, -175 } }
local ZB = { { -405, -295 }, { -265, -155 }, { -125, -15 }, { 15, 125 }, { 155, 265 }, { 295, 405 } }

local function crosswalk(parent, x: number, z: number, alongX: boolean)
	for k = -2, 2 do
		local offset = k * 3.4
		local cf = alongX and CFrame.new(x + offset, LAND + 0.33, z) or CFrame.new(x, LAND + 0.33, z + offset)
		Kit.box(parent, alongX and Vector3.new(1.8, 0.05, 14) or Vector3.new(14, 0.05, 1.8), cf, C.line, Enum.Material.SmoothPlastic, {
			CanCollide = false,
			CanQuery = false,
		})
	end
end

local function buildStreetscape(parent)
	local f = Kit.folder("Streetscape", parent)
	local curb = Color3.fromRGB(212, 206, 194)
	-- blocks with their own landscaping (downtown superblock, mall, car meet)
	local skip = { ["3,3"] = true, ["3,4"] = true, ["3,5"] = true, ["4,2"] = true, ["5,2"] = true, ["4,6"] = true, ["5,6"] = true }
	-- curbed sidewalks around every city block
	for xi, xr in ipairs(XB) do
		for zi, zr in ipairs(ZB) do
			if skip[xi .. "," .. zi] then
				continue
			end
			local w, d = xr[2] - xr[1], zr[2] - zr[1]
			local cx, cz = (xr[1] + xr[2]) / 2, (zr[1] + zr[2]) / 2
			for _, side in ipairs({ { 0, -d / 2 + 3, w, 6 }, { 0, d / 2 - 3, w, 6 }, { -w / 2 + 3, 0, 6, d - 12 }, { w / 2 - 3, 0, 6, d - 12 } }) do
				Kit.box(f, Vector3.new(side[3], 0.6, side[4]), CFrame.new(cx + side[1], LAND + 0.3, cz + side[2]), curb, Enum.Material.Pavement)
			end
		end
	end
	-- street lights along every city street (on the sidewalk, facing the road)
	for xi, xr in ipairs(XB) do
		for zi, zr in ipairs(ZB) do
			if skip[xi .. "," .. zi] then
				continue
			end
			local cx = (xr[1] + xr[2]) / 2
			Kit.lamp(f, Vector3.new(cx, LAND + 0.6, zr[1] + 2), 15, Vector3.new(0, 0, -1))
			Kit.lamp(f, Vector3.new(xr[1] + 2, LAND + 0.6, (zr[1] + zr[2]) / 2), 15, Vector3.new(-1, 0, 0))
		end
	end
	-- zebra crossings around Downtown
	for _, x in ipairs({ -560, -400 }) do
		for _, z in ipairs({ -140, 280 }) do
			crosswalk(f, x, z - 22, true)
			crosswalk(f, x, z + 22, true)
			crosswalk(f, x - 22, z, false)
			crosswalk(f, x + 22, z, false)
		end
	end
	-- highway lane dashes
	for x = -140, 1770, 34 do
		for _, z in ipairs({ -16, 16 }) do
			Kit.box(f, Vector3.new(14, 0.05, 0.6), CFrame.new(x, LAND + 0.33, z), C.line, Enum.Material.SmoothPlastic, { CanCollide = false, CanQuery = false })
		end
	end
	-- median planters on the highway approach to the city
	for x = -130, 160, 58 do
		Kit.palm(f, Vector3.new(x, LAND, 0), 15, rng)
	end
end

-- Golden Frame: a 150-stud gold picture frame with a glass-floored sky bridge
local function buildGoldenFrame(parent)
	local m = Kit.model("GoldenFrame", parent)
	local c = Vector3.new(-630, LAND, 350)
	local gold = Color3.fromRGB(214, 170, 70)
	local rib = Color3.fromRGB(170, 128, 44)
	local legH, legW, legD = 150, 16, 14
	local span = 76 -- distance between leg centres
	-- plaza and reflecting pool
	Kit.box(m, Vector3.new(108, 0.4, 104), CFrame.new(c + Vector3.new(0, 0.2, 0)), Color3.fromRGB(228, 218, 198), Enum.Material.Marble)
	Kit.box(m, Vector3.new(60, 0.5, 26), CFrame.new(c + Vector3.new(0, 0.45, 30)), Color3.fromRGB(60, 150, 190), Enum.Material.Glass, { Transparency = 0.1, Reflectance = 0.35, CanCollide = false })
	for _, s in ipairs({ { 0, 43.5, 62, 1 }, { 0, 16.5, 62, 1 }, { -30.5, 30, 1, 26 }, { 30.5, 30, 1, 26 } }) do
		Kit.box(m, Vector3.new(s[3], 1, s[4]), CFrame.new(c + Vector3.new(s[1], 0.5, s[2])), C.white, Enum.Material.Marble)
	end
	-- base pavilion between the legs
	Kit.box(m, Vector3.new(span + legW, 8, legD + 4), CFrame.new(c + Vector3.new(0, 4, 0)), Color3.fromRGB(235, 228, 214), Enum.Material.Limestone)
	nightGlow(Kit.box(m, Vector3.new(span - legW, 0.6, 0.4), CFrame.new(c + Vector3.new(0, 7.2, (legD + 4) / 2 + 0.2)), C.warmLight, Enum.Material.Neon, DECOR))
	for _, sx in ipairs({ -1, 1 }) do
		local lx = c.X + sx * span / 2
		Kit.box(m, Vector3.new(legW, legH, legD), CFrame.new(lx, LAND + legH / 2, c.Z), gold, Enum.Material.Metal, { Reflectance = 0.2 })
		-- glass lift shaft on the inner face
		Kit.box(m, Vector3.new(0.6, legH - 12, 6), CFrame.new(lx - sx * (legW / 2 + 0.2), LAND + legH / 2, c.Z), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.3 })
		-- decorative ribs on the front and back
		for y = 10, legH - 6, 10 do
			Kit.box(m, Vector3.new(legW + 0.4, 0.8, legD + 0.4), CFrame.new(lx, LAND + y, c.Z), rib, Enum.Material.Metal, DECOR)
		end
		-- lit outer edges
		for _, sz in ipairs({ -1, 1 }) do
			nightGlow(Kit.box(m, Vector3.new(0.5, legH, 0.5), CFrame.new(lx + sx * (legW / 2 + 0.2), LAND + legH / 2, c.Z + sz * (legD / 2 + 0.2)), C.warmLight, Enum.Material.Neon, DECOR))
		end
	end
	-- sky bridge with a glass floor
	local by = LAND + legH + 8
	Kit.box(m, Vector3.new(span + legW, 16, legD), CFrame.new(c.X, by, c.Z), gold, Enum.Material.Metal, { Reflectance = 0.2 })
	Kit.box(m, Vector3.new(span + legW + 0.4, 6, legD + 0.4), CFrame.new(c.X, by + 1, c.Z), Color3.fromRGB(120, 160, 190), Enum.Material.Glass, { Reflectance = 0.3, CastShadow = false })
	nightGlow(Kit.box(m, Vector3.new(span - legW, 0.4, legD - 4), CFrame.new(c.X, by - 8.2, c.Z), Color3.fromRGB(150, 210, 255), Enum.Material.Glass, DECOR))
	-- palms around the plaza
	for _, p in ipairs({ { -46, -40 }, { 46, -40 }, { -46, 46 }, { 46, 46 } }) do
		Kit.palm(m, c + Vector3.new(p[1], 0, p[2]), 15, rng)
	end
	m.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
	return m
end

-- Museum of tomorrow: a stainless-steel ring with glowing calligraphy windows
local function buildFutureMuseum(parent)
	local m = Kit.model("FutureMuseum", parent)
	local c = Vector3.new(-340, LAND, 210)
	-- landscaped mound
	Kit.vcyl(m, 6, 84, CFrame.new(c + Vector3.new(0, 3, 0)), Color3.fromRGB(70, 130, 60), Enum.Material.Grass)
	Kit.vcyl(m, 5, 60, CFrame.new(c + Vector3.new(0, 8.5, 0)), Color3.fromRGB(78, 140, 66), Enum.Material.Grass)
	local rx, ry, thick, depth = 34, 26, 14, 26
	local center = c + Vector3.new(0, 11 + ry + thick / 2 - 3, 0)
	local steel = Color3.fromRGB(202, 206, 214)
	local glow = Color3.fromRGB(255, 214, 150)
	local n = 40
	local function at(k, grow)
		local a = k / n * math.pi * 2
		return center + Vector3.new(math.cos(a) * (rx + (grow or 0)), math.sin(a) * (ry + (grow or 0)), 0)
	end
	for k = 0, n - 1 do
		local p1, p2 = at(k), at(k + 1)
		local mid = (p1 + p2) / 2
		-- sized to the outer edge so the rim closes; neighbours differ slightly
		-- in depth so their overlapping faces are never coplanar (no z-fighting)
		local len = (at(k + 1, thick / 2) - at(k, thick / 2)).Magnitude + 0.6
		local segDepth = depth - (k % 2) * 0.4
		-- local Z along the ring, Y across its depth, X radial
		local cf = CFrame.lookAt(mid, p2, Vector3.new(0, 0, 1))
		Kit.box(m, Vector3.new(thick, segDepth, len), cf, steel, Enum.Material.Metal, { Reflectance = 0.3 })
		-- calligraphy window slits on both faces
		for _, s in ipairs({ -1, 1 }) do
			if (k + (s > 0 and 0 or 1)) % 3 == 0 then
				local slit = rng:NextNumber(0.4, 0.8) * len
				local off = rng:NextNumber(-2.5, 2.5)
				nightGlow(Kit.box(m, Vector3.new(rng:NextNumber(1.2, 3), 0.3, slit), cf * CFrame.new(off, s * (segDepth / 2 + 0.1), 0), glow, Enum.Material.Neon, DECOR))
			end
		end
	end
	-- glass inner façade (the hole is open, so only a lit rim)
	for k = 0, n - 1, 2 do
		local p1, p2 = at(k), at(k + 1)
		local cf = CFrame.lookAt((p1 + p2) / 2, p2, Vector3.new(0, 0, 1))
		Kit.box(m, Vector3.new(0.4, depth - 6, (p2 - p1).Magnitude), cf * CFrame.new(-(thick / 2 + 0.15), 0, 0), Color3.fromRGB(120, 170, 200), Enum.Material.Glass, { Reflectance = 0.3, CastShadow = false, CanCollide = false })
	end
	-- entrance pavilion under the ring
	Kit.box(m, Vector3.new(24, 7, 10), CFrame.new(c + Vector3.new(0, 14.5, 26)), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.25 })
	Kit.box(m, Vector3.new(26, 1, 12), CFrame.new(c + Vector3.new(0, 18.5, 26)), steel, Enum.Material.Metal)
	for _, p in ipairs({ { -38, -38 }, { 38, -38 }, { -38, 38 }, { 38, 38 } }) do
		Kit.palm(m, c + Vector3.new(p[1], 0, p[2]), 14, rng)
	end
	m.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
	return m
end

local function buildCity(parent)
	local city = Kit.folder("City", parent)
	buildSkyTower(city)
	buildDowntownPlaza(city)
	buildMall(city)
	buildDealer(city)
	buildExchange(city)
	buildBusinessBay(city)
	buildCarMeet(city)
	buildRealEstateOffice(city)
	buildGoldenFrame(city)
	buildFutureMuseum(city)

	-- generic towers in the remaining blocks
	local reserved = {
		["3,3"] = true,
		["3,4"] = true,
		["3,5"] = true, -- downtown superblock
		["4,2"] = true,
		["5,2"] = true, -- mall
		["4,6"] = true,
		["5,6"] = true, -- car meet
		["5,4"] = true, -- dealer
		["2,5"] = true, -- exchange
		["2,2"] = true, -- business bay
		["1,4"] = true, -- real estate office
		["2,6"] = true, -- golden frame
		["4,5"] = true, -- future museum
	}
	for xi, xr in ipairs(XB) do
		for zi, zr in ipairs(ZB) do
			if not reserved[xi .. "," .. zi] then
				local w = xr[2] - xr[1]
				local d = zr[2] - zr[1]
				local count = rng:NextInteger(1, 2)
				for n = 1, count do
					local tw = rng:NextNumber(26, 40)
					local td = rng:NextNumber(26, 40)
					local x = count == 1 and (xr[1] + xr[2]) / 2 or (xr[1] + w * (n == 1 and 0.28 or 0.72))
					local z = (zr[1] + zr[2]) / 2 + rng:NextNumber(-d * 0.15, d * 0.15)
					local h = rng:NextNumber(70, 260)
					if xi >= 2 and xi <= 4 then
						h *= 1.3
					end
					glassTower(city, x, z, tw, td, h)
				end
				-- some greenery
				Kit.palm(city, Vector3.new(xr[1] + 6, LAND, zr[1] + 6), 14, rng)
				Kit.palm(city, Vector3.new(xr[2] - 6, LAND, zr[2] - 6), 14, rng)
			end
		end
	end
	buildStreetscape(city)
end

-- Marina ------------------------------------------------------------------------------
local function buildMarina(parent)
	local m = Kit.folder("Marina", parent)
	-- quay walls along the canal and basin
	local quay = C.concrete
	Kit.box(m, Vector3.new(204, 6, 4), CFrame.new(-802, LAND - 3, -742), quay, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(204, 6, 4), CFrame.new(-802, LAND - 3, -658), quay, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(4, 6, 58), CFrame.new(-702, LAND - 3, -771), quay, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(4, 6, 58), CFrame.new(-702, LAND - 3, -629), quay, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(4, 6, 200), CFrame.new(-578, LAND - 3, -700), quay, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(120, 6, 4), CFrame.new(-640, LAND - 3, -802), quay, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(120, 6, 4), CFrame.new(-640, LAND - 3, -598), quay, Enum.Material.Concrete)
	-- towers along both sides
	for i = 0, 2 do
		local x = -870 + i * 64
		glassTower(m, x, -800, 34, 34, rng:NextNumber(140, 300), ({ "twist", "balcony", "twist" })[i + 1])
	end
	for i = 0, 2 do
		local x = -870 + i * 64
		glassTower(m, x, -610, 32, 32, rng:NextNumber(120, 240), ({ "balcony", "octagon", "twist" })[i + 1])
	end
	-- Marina Sky Tower (penthouse tower)
	local p = Locations.PENTHOUSE_TOWER
	local tower = Kit.model("MarinaSkyTower", m)
	tower.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local height = Locations.PENTHOUSE_BASE_HEIGHT + Locations.PENTHOUSE_FLOOR_HEIGHT * Locations.MAX_PLOTS
	local size = Locations.PENTHOUSE_SIZE
	-- lower shaft (solid)
	Kit.box(tower, Vector3.new(size + 4, Locations.PENTHOUSE_BASE_HEIGHT - 2, size + 4), CFrame.new(p.X, LAND + (Locations.PENTHOUSE_BASE_HEIGHT - 2) / 2, p.Z), C.glassDark, Enum.Material.Glass, { Reflectance = 0.25 })
	-- penthouse floors: slab + glass walls (interiors built by PropertyService)
	for i = 1, Locations.MAX_PLOTS do
		local floorCF = Locations.penthouseFloorCFrame(i)
		local y = floorCF.Position.Y
		Kit.box(tower, Vector3.new(size + 4, 2, size + 4), CFrame.new(p.X, y - 1, p.Z), C.concrete, Enum.Material.Marble)
		local wallH = Locations.PENTHOUSE_FLOOR_HEIGHT - 2
		for _, s in ipairs({ { 0, size / 2 + 1.5, size + 4, 1 }, { 0, -size / 2 - 1.5, size + 4, 1 }, { size / 2 + 1.5, 0, 1, size + 4 }, { -size / 2 - 1.5, 0, 1, size + 4 } }) do
			Kit.box(tower, Vector3.new(s[3], wallH, s[4]), CFrame.new(p.X + s[1], y + wallH / 2, p.Z + s[2]), Color3.fromRGB(170, 210, 235), Enum.Material.Glass, {
				Transparency = 0.55,
				Reflectance = 0.2,
			})
		end
	end
	Kit.box(tower, Vector3.new(size + 6, 4, size + 6), CFrame.new(p.X, LAND + height + 2, p.Z), C.gold, Enum.Material.Foil)
	Kit.vcyl(tower, 40, 4, CFrame.new(p.X, LAND + height + 24, p.Z), C.glassSilver, Enum.Material.Metal)
	local lobby = Kit.box(tower, Vector3.new(16, 12, 2), CFrame.new(p.X + 10, LAND + 6, p.Z + size / 2 + 3), C.gold, Enum.Material.Foil)
	Kit.sign(lobby, Enum.NormalId.Back, "PENTHOUSES ▲", { pps = 8, color = Color3.fromRGB(40, 30, 10) })
	Kit.prompt(lobby, "Go to my penthouse", "Marina Sky Tower", { attributes = { Teleport = "penthouse" }, distance = 16 })
	refs.penthouseLobby = CFrame.new(p.X + 10, LAND + 4, p.Z + size / 2 + 12)

	-- Yacht club
	local club = Kit.model("YachtClub", m)
	Kit.box(club, Vector3.new(40, 16, 50), CFrame.new(-520, LAND + 8, -700), C.white, Enum.Material.SmoothPlastic)
	Kit.wedge(club, Vector3.new(50, 8, 40), CFrame.new(-520, LAND + 20, -700) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(30, 90, 150), Enum.Material.SmoothPlastic)
	local desk = Kit.box(club, Vector3.new(4, 10, 16), CFrame.new(-541, LAND + 5, -700), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.2 })
	Kit.prompt(desk, "Yacht Sales", "Marina Yacht Club", { attributes = { OpenPanel = "shop", OpenTab = "yacht" }, distance = 16 })
	local banner = Kit.box(club, Vector3.new(1, 5, 30), CFrame.new(-540.4, LAND + 13, -700), Color3.fromRGB(20, 40, 70), Enum.Material.SmoothPlastic)
	landmarkSign(banner, Enum.NormalId.Left, "MARINA YACHT CLUB")
	-- wooden docks in the basin
	for i = 0, 2 do
		Kit.box(m, Vector3.new(50, 1, 6), CFrame.new(-604, LAND - 3.5, -760 + i * 50), C.wood, Enum.Material.WoodPlanks)
	end
	refs.marinaDisplays = {
		CFrame.new(-665, 0, -740) * CFrame.Angles(0, math.rad(90), 0),
		CFrame.new(-665, 0, -655) * CFrame.Angles(0, math.rad(90), 0),
	}
	-- promenade palms
	for x = -880, -720, 40 do
		Kit.palm(m, Vector3.new(x, LAND, -648), 14, rng)
	end
end

-- Palm ----------------------------------------------------------------------------------
local function buildPalm(parent)
	local m = Kit.folder("PalmIslands", parent)
	-- trunk palms
	for x = -930, -1480, -45 do
		Kit.palm(m, Vector3.new(x, LAND, -24), 16, rng)
		Kit.palm(m, Vector3.new(x - 20, LAND, 24), 16, rng)
	end
	-- frond roads & lot signs
	for i = 1, Locations.MAX_PLOTS do
		local dir = Locations.frondDirection(i)
		local base = Locations.frondBase(i)
		local a = base + dir * 20
		local b = base + dir * 190
		road(a.X, a.Z, b.X, b.Z, 16, 0.04)
		-- palms along the frond
		for d = 40, 150, 55 do
			local p = base + dir * d
			local side = Vector3.new(-dir.Z, 0, dir.X)
			Kit.palm(m, p + side * 26, 13, rng)
		end
		-- lot base & sign
		local lot = Locations.mansionLotCFrame(i)
		Kit.box(m, Vector3.new(60, 0.4, 60), lot * CFrame.new(0, 0.2, 0), Color3.fromRGB(215, 205, 185), Enum.Material.Pavement)
	end
	-- Sail Hotel: V-shaped wings with a white fabric sail stretched across
	-- the front, a curved exoskeleton, the mast, a helipad and a sky bar.
	local sh = Locations.SAIL_HOTEL
	local hotel = Kit.model("SailHotel", m)
	local white = C.white
	local fabric = Color3.fromRGB(236, 240, 248)
	Kit.box(hotel, Vector3.new(92, 10, 76), CFrame.new(sh.X, LAND + 5, sh.Z), Color3.fromRGB(235, 230, 220), Enum.Material.Limestone)
	local spineX = sh.X + 26
	local floors, floorH = 18, 12
	local y0 = LAND + 10
	local theta = math.rad(26)
	local function depthAt(t: number): number
		return 6 + 62 * math.cos(t * math.pi / 2)
	end
	-- front edge points at each floor boundary, on both sides of the V
	local tips = { {}, {} }
	for b = 0, floors do
		local t = b / floors
		local wingLen = depthAt(t) / math.cos(theta)
		for side, s in ipairs({ -1, 1 }) do
			local dir = Vector3.new(-math.cos(theta), 0, s * math.sin(theta))
			tips[side][b] = Vector3.new(spineX, y0 + b * floorH, sh.Z) + dir * wingLen
		end
	end
	for i = 0, floors - 1 do
		local y = y0 + i * floorH + floorH / 2
		-- wings stop at the upper boundary so they never poke through the sail
		local wingLen = depthAt((i + 1) / floors) / math.cos(theta)
		for _, s in ipairs({ -1, 1 }) do
			local dir = Vector3.new(-math.cos(theta), 0, s * math.sin(theta))
			local mid = Vector3.new(spineX, y, sh.Z) + dir * (wingLen / 2)
			local cf = CFrame.lookAt(mid, mid + dir)
			Kit.box(hotel, Vector3.new(9, floorH - 0.4, wingLen), cf, white, Enum.Material.SmoothPlastic)
			windowBand(hotel, Vector3.new(9.4, 1.4, wingLen - 1), cf * CFrame.new(0, floorH / 2 - 2.5, 0))
		end
		-- fabric panel tilted to follow the curve between this floor's boundaries
		local lo = (tips[1][i] + tips[2][i]) / 2
		local hi = (tips[1][i + 1] + tips[2][i + 1]) / 2
		local width = ((tips[2][i] - tips[1][i]).Magnitude + (tips[2][i + 1] - tips[1][i + 1]).Magnitude) / 2
		local panelCF = CFrame.lookAt((lo + hi) / 2, hi, Vector3.new(-1, 0, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		nightGlow(Kit.box(hotel, Vector3.new(width, (hi - lo).Magnitude + 0.6, 0.6), panelCF, fabric, Enum.Material.Fabric, {
			Transparency = 0.08,
			CastShadow = true,
		}))
	end
	-- curved exoskeleton tubes along both front edges
	for side = 1, 2 do
		for i = 0, floors - 1 do
			local a, b = tips[side][i], tips[side][i + 1]
			Kit.cyl(hotel, (b - a).Magnitude + 1, 3, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0), white, Enum.Material.Metal)
		end
		-- foot of the tube down to the base
		local foot = tips[side][0]
		Kit.cyl(hotel, foot.Y - LAND - 9 + 1, 3, CFrame.new(foot.X, (foot.Y + LAND + 9) / 2, foot.Z) * CFrame.Angles(0, 0, math.pi / 2), white, Enum.Material.Metal)
	end
	local topY = y0 + floors * floorH
	-- mast
	Kit.box(hotel, Vector3.new(5, topY - LAND + 46, 5), CFrame.new(spineX + 2.5, (topY + LAND + 46) / 2, sh.Z), Color3.fromRGB(226, 228, 232), Enum.Material.Metal)
	local tip = Kit.ball(hotel, 2.4, CFrame.new(spineX + 2.5, topY + 47, sh.Z), Color3.fromRGB(255, 60, 60), Enum.Material.Neon, { CanCollide = false })
	_ = tip
	-- helipad cantilevered off the mast
	local padY = topY - 34
	local pad = Kit.vcyl(hotel, 1.2, 28, CFrame.new(spineX + 18, padY, sh.Z), Color3.fromRGB(60, 60, 66), Enum.Material.Concrete)
	Kit.sign(pad, Enum.NormalId.Right, "H", { pps = 4 })
	nightGlow(Kit.vcyl(hotel, 0.3, 28.6, CFrame.new(spineX + 18, padY - 0.7, sh.Z), Color3.fromRGB(120, 255, 140), Enum.Material.Neon, DECOR))
	local strutA, strutB = Vector3.new(spineX + 4.5, padY - 14, sh.Z), Vector3.new(spineX + 16, padY - 0.6, sh.Z)
	Kit.cyl(hotel, (strutB - strutA).Magnitude + 1, 1.4, CFrame.lookAt((strutA + strutB) / 2, strutB) * CFrame.Angles(0, math.pi / 2, 0), white, Enum.Material.Metal)
	-- sky bar across the top of the mast
	Kit.box(hotel, Vector3.new(10, 8, 44), CFrame.new(spineX + 2.5, topY + 12, sh.Z), white, Enum.Material.SmoothPlastic)
	Kit.box(hotel, Vector3.new(10.4, 3, 44.4), CFrame.new(spineX + 2.5, topY + 12.5, sh.Z), Color3.fromRGB(120, 170, 200), Enum.Material.Glass, { Reflectance = 0.3, CastShadow = false })
	nightGlow(Kit.box(hotel, Vector3.new(10, 0.4, 44), CFrame.new(spineX + 2.5, topY + 7.8, sh.Z), Color3.fromRGB(120, 180, 255), Enum.Material.Neon, DECOR))
	hotel.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
end

-- World islands -------------------------------------------------------------------------
local function buildIslands(parent)
	local m = Kit.folder("WorldIslands", parent)
	for i = 1, Locations.MAX_PLOTS do
		local cf = Locations.islandCFrame(i)
		local pos = cf.Position
		-- dock facing east (towards the mainland)
		Kit.box(m, Vector3.new(40, 1, 8), CFrame.new(pos + Vector3.new(Locations.ISLAND_RADIUS + 14, -3, 0)), C.wood, Enum.Material.WoodPlanks)
		for n = 1, 5 do
			local a = n * 1.25
			Kit.palm(m, pos + Vector3.new(math.cos(a) * 55, 0, math.sin(a) * 55), 15, rng)
		end
	end
end

-- Port ------------------------------------------------------------------------------------
local function buildPort(parent)
	local m = Kit.folder("JebelPort", parent)
	-- quay apron extending over the water
	Kit.box(m, Vector3.new(300, 6, 380), CFrame.new(-790, LAND - 2.9, 710), C.darkConcrete, Enum.Material.Concrete)
	-- container stacks
	local colors = {
		Color3.fromRGB(200, 60, 40),
		Color3.fromRGB(40, 100, 180),
		Color3.fromRGB(230, 170, 30),
		Color3.fromRGB(40, 140, 80),
		Color3.fromRGB(150, 150, 155),
	}
	for row = 0, 3 do
		for col = 0, 4 do
			local stack = rng:NextInteger(1, 4)
			local x = -760 + col * 24
			local z = 760 + row * 30
			for s = 0, stack - 1 do
				Kit.box(m, Vector3.new(20, 8.5, 8), CFrame.new(x, LAND + 4.25 + s * 8.6, z), colors[rng:NextInteger(1, #colors)], Enum.Material.CorrodedMetal)
			end
		end
	end
	-- gantry cranes along the quay edge
	for i = 0, 2 do
		local z = 640 + i * 90
		local crane = Kit.model("Crane", m)
		local col = Color3.fromRGB(230, 120, 30)
		for _, dz in ipairs({ -10, 10 }) do
			Kit.box(crane, Vector3.new(3, 60, 3), CFrame.new(-910, LAND + 30, z + dz), col, Enum.Material.Metal)
			Kit.box(crane, Vector3.new(3, 60, 3), CFrame.new(-880, LAND + 30, z + dz), col, Enum.Material.Metal)
		end
		Kit.box(crane, Vector3.new(110, 4, 24), CFrame.new(-910, LAND + 62, z), col, Enum.Material.Metal)
	end
	-- moored oil tanker (static)
	local ship = Kit.model("MooredTanker", m)
	local hullColor = Color3.fromRGB(150, 40, 40)
	Kit.box(ship, Vector3.new(40, 14, 200), CFrame.new(-1000, 3, 800), hullColor, Enum.Material.Metal)
	Kit.wedge(ship, Vector3.new(40, 14, 30), CFrame.new(-1000, 3, 685) * CFrame.Angles(0, math.pi, 0), hullColor, Enum.Material.Metal)
	Kit.box(ship, Vector3.new(38, 2, 228), CFrame.new(-1000, 11, 788), Color3.fromRGB(70, 110, 80), Enum.Material.Metal)
	Kit.box(ship, Vector3.new(30, 24, 22), CFrame.new(-1000, 24, 880), C.white, Enum.Material.SmoothPlastic)
	Kit.vcyl(ship, 14, 6, CFrame.new(-1000, 42, 885), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
	-- port authority
	local hq = Kit.model("PortAuthority", m)
	Kit.box(hq, Vector3.new(50, 30, 40), CFrame.new(-700, LAND + 15, 600), Color3.fromRGB(230, 225, 215), Enum.Material.Concrete)
	local door = Kit.box(hq, Vector3.new(16, 12, 1), CFrame.new(-700, LAND + 6, 579.5), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.3 })
	local banner = Kit.box(hq, Vector3.new(44, 6, 1), CFrame.new(-700, LAND + 24, 579.4), Color3.fromRGB(20, 40, 70), Enum.Material.SmoothPlastic)
	landmarkSign(banner, Enum.NormalId.Front, "JEBEL PORT AUTHORITY")
	Kit.prompt(door, "Oil Contracts", "Port Authority", { attributes = { OpenPanel = "market", OpenTab = "contracts" }, distance = 16 })
	-- terminal tanks
	for i = 0, 2 do
		Kit.vcyl(m, 22, 26, CFrame.new(-650, LAND + 11, 760 + i * 34), C.white, Enum.Material.Metal)
	end
end

-- Airport -----------------------------------------------------------------------------------
local function buildAirport(parent)
	local m = Kit.folder("Airport", parent)
	local r = Locations.RUNWAY
	local len = Locations.RUNWAY_LENGTH
	Kit.box(m, Vector3.new(len, 0.6, 90), CFrame.new(r.X, LAND - 0.05, r.Z), Color3.fromRGB(55, 55, 60), Enum.Material.Asphalt)
	for x = -len / 2 + 60, len / 2 - 60, 60 do
		Kit.box(m, Vector3.new(30, 0.05, 1.5), CFrame.new(r.X + x, LAND + 0.27, r.Z), C.line, Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	for _, side in ipairs({ -1, 1 }) do
		for k = -3, 3 do
			Kit.box(m, Vector3.new(24, 0.05, 4), CFrame.new(r.X + side * (len / 2 - 30), LAND + 0.27, r.Z + k * 10), C.line, Enum.Material.SmoothPlastic, { CanCollide = false })
		end
	end
	-- taxiway
	Kit.box(m, Vector3.new(700, 0.5, 30), CFrame.new(r.X, LAND - 0.05, r.Z - 70), Color3.fromRGB(65, 65, 70), Enum.Material.Asphalt)
	-- terminal with curved roof
	Kit.box(m, Vector3.new(300, 22, 46), CFrame.new(250, LAND + 11, 700), Color3.fromRGB(150, 200, 230), Enum.Material.Glass, { Transparency = 0.25, Reflectance = 0.2 })
	Kit.cyl(m, 310, 50, CFrame.new(250, LAND + 22, 700), C.white, Enum.Material.SmoothPlastic)
	local door = Kit.box(m, Vector3.new(30, 14, 1), CFrame.new(250, LAND + 7, 676.5), C.gold, Enum.Material.Glass, { Transparency = 0.2 })
	local banner = Kit.box(m, Vector3.new(90, 8, 1), CFrame.new(250, LAND + 18, 676.3), Color3.fromRGB(20, 40, 70), Enum.Material.SmoothPlastic)
	landmarkSign(banner, Enum.NormalId.Front, "DUBAI INTERNATIONAL")
	Kit.prompt(door, "Aircraft Sales", "Private Aviation Terminal", { attributes = { OpenPanel = "shop", OpenTab = "jet" }, distance = 18 })
	-- control tower
	Kit.vcyl(m, 90, 12, CFrame.new(40, LAND + 45, 690), C.white, Enum.Material.Concrete)
	Kit.vcyl(m, 12, 22, CFrame.new(40, LAND + 96, 690), Color3.fromRGB(60, 120, 150), Enum.Material.Glass, { Reflectance = 0.3 })
	-- hangar
	Kit.box(m, Vector3.new(90, 30, 70), CFrame.new(-180, LAND + 15, 700), Color3.fromRGB(200, 200, 205), Enum.Material.DiamondPlate)
	Kit.cyl(m, 90, 70, CFrame.new(-180, LAND + 30, 700), Color3.fromRGB(180, 180, 185), Enum.Material.DiamondPlate)
	-- helipad
	local pad = Kit.vcyl(m, 0.6, 34, CFrame.new(Locations.HeliPads[1] + Vector3.new(0, 0.3, 0)), Color3.fromRGB(60, 60, 66), Enum.Material.Concrete)
	Kit.sign(pad, Enum.NormalId.Right, "H", { pps = 6 })
	refs.airportDisplay = CFrame.new(-180, LAND + 6, 640)
end

-- Desert decoration ----------------------------------------------------------------------------
local function buildDesert(parent)
	local m = Kit.folder("Desert", parent)
	-- rock outcrops (clusters) and dry desert shrubs
	local rockColors = { Color3.fromRGB(176, 136, 98), Color3.fromRGB(160, 118, 84), Color3.fromRGB(190, 152, 110) }
	for _ = 1, 34 do
		local x = rng:NextNumber(150, 1750)
		local z = rng:NextNumber(-1150, 1150)
		local inPlotRow = math.abs(math.abs(z) - 300) < 175 and x > 230 and x < 1650
		local nearRoad = math.abs(z) < 80
		if not inPlotRow and not nearRoad and not (z > 560 and x < 950) then
			local cluster = Kit.model("Rocks", m)
			for k = 1, rng:NextInteger(2, 4) do
				local sz = rng:NextNumber(4, 14) / k
				Kit.box(cluster, Vector3.new(sz * 1.3, sz * 0.8, sz), CFrame.new(x + rng:NextNumber(-8, 8), LAND + sz * 0.25, z + rng:NextNumber(-8, 8))
					* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), rockColors[rng:NextInteger(1, 3)], Enum.Material.Sandstone)
			end
			for _ = 1, 3 do
				Kit.ball(cluster, rng:NextNumber(2, 3.5), CFrame.new(x + rng:NextNumber(-14, 14), LAND + 0.6, z + rng:NextNumber(-14, 14)), Color3.fromRGB(122, 118, 70), Enum.Material.Grass, {
					CanCollide = false,
					CanQuery = false,
				})
			end
		end
	end
	-- oil pipeline rack running along the highway to the city
	local steel = Color3.fromRGB(120, 120, 128)
	for x = 190, 1730, 44 do
		local nearPlotRoad = false
		for col = 0, 3 do
			if math.abs(x - (400 + col * 360)) < 22 then
				nearPlotRoad = true
			end
		end
		if not nearPlotRoad then
			Kit.box(m, Vector3.new(1.2, 14, 1.2), CFrame.new(x, LAND + 7, -58), C.darkConcrete, Enum.Material.Metal)
			Kit.box(m, Vector3.new(1.2, 1, 9), CFrame.new(x, LAND + 14, -58), C.darkConcrete, Enum.Material.Metal)
		end
	end
	for _, dz in ipairs({ -2.5, 2.5 }) do
		Kit.cyl(m, 1540, 3, CFrame.new(960, LAND + 15.6, -58 + dz), steel, Enum.Material.Metal, { Reflectance = 0.15 })
	end
	-- power pylons along the south side of the highway
	local pylons = {}
	for _, x in ipairs({ 200, 580, 940, 1300, 1660 }) do -- between plot access roads
		local p = Kit.model("Pylon", m)
		for _, dx in ipairs({ -3, 3 }) do
			for _, dz in ipairs({ -3, 3 }) do
				Kit.box(p, Vector3.new(0.6, 44, 0.6), CFrame.new(x + dx * 0.5, LAND + 22, 70 + dz * 0.5) * CFrame.Angles(dz * -0.04, 0, dx * 0.04), C.darkConcrete, Enum.Material.Metal)
			end
		end
		for _, y in ipairs({ 30, 40 }) do
			Kit.box(p, Vector3.new(0.6, 0.6, 16), CFrame.new(x, LAND + y, 70), C.darkConcrete, Enum.Material.Metal, { CanCollide = false })
		end
		table.insert(pylons, x)
	end
	for k = 1, #pylons - 1 do
		local a, b = pylons[k], pylons[k + 1]
		for _, off in ipairs({ { -7, 30 }, { 7, 30 }, { 0, 40 } }) do
			Kit.box(m, Vector3.new(b - a, 0.2, 0.2), CFrame.new((a + b) / 2, LAND + off[2] - 1.5, 70 + off[1]), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic, {
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			})
		end
	end
	-- oil field welcome arch on the highway
	local arch = Kit.model("OilFieldsArch", m)
	for _, z in ipairs({ -36, 36 }) do
		Kit.box(arch, Vector3.new(4, 26, 4), CFrame.new(300, LAND + 13, z), Color3.fromRGB(40, 36, 30), Enum.Material.Metal)
	end
	local board = Kit.box(arch, Vector3.new(3, 8, 78), CFrame.new(300, LAND + 28, 0), Color3.fromRGB(18, 16, 14), Enum.Material.SmoothPlastic)
	Kit.sign(board, Enum.NormalId.Left, "🛢️ DESERT OIL FIELDS", { pps = 8, color = C.gold })
	Kit.sign(board, Enum.NormalId.Right, "DOWNTOWN DUBAI ➜", { pps = 8, color = C.gold })
	nightGlow(Kit.box(arch, Vector3.new(3.2, 0.6, 78), CFrame.new(300, LAND + 23.8, 0), C.gold, Enum.Material.Neon, { CanCollide = false }))
	-- giant billboard by the highway
	local bb = Kit.model("Billboard", m)
	Kit.box(bb, Vector3.new(2, 30, 2), CFrame.new(1000, LAND + 15, -60), C.darkConcrete, Enum.Material.Metal)
	local face = Kit.box(bb, Vector3.new(60, 22, 1), CFrame.new(1000, LAND + 38, -60), Color3.fromRGB(10, 10, 14), Enum.Material.SmoothPlastic)
	Kit.sign(face, Enum.NormalId.Back, "STRIKE BLACK GOLD 🛢️\nBecome Dubai Royalty", { pps = 6, color = C.gold })
end

-- Lighting & atmosphere --------------------------------------------------------------------------
local function setupLighting()
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.15
	atmosphere.Color = Color3.fromRGB(235, 215, 185)
	atmosphere.Decay = Color3.fromRGB(190, 150, 110)
	atmosphere.Glare = 0.3
	atmosphere.Haze = 1.4
	atmosphere.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Spread = 0.6
	rays.Parent = Lighting

	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.34
	clouds.Density = 0.45
	clouds.Color = Color3.fromRGB(255, 246, 236)
	clouds.Parent = Workspace.Terrain

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Grade"
	cc.Saturation = 0.12
	cc.Contrast = 0.06
	cc.TintColor = Color3.fromRGB(255, 248, 235)
	cc.Parent = Lighting
end

function WorldBuilder.build()
	setupCollisionGroups()
	setupLighting()
	local world = Kit.folder("World", Workspace)
	buildTerrain()
	buildBoundaries(world)
	buildRoads(world)
	buildCity(world)
	buildMarina(world)
	buildPalm(world)
	buildIslands(world)
	buildPort(world)
	buildAirport(world)
	buildDesert(world)
	-- buildings imported in Studio (ServerStorage.ImportedModels) replace procedural ones
	require(script.Parent.ImportedModels).apply(world)
	refs.world = world
	return refs
end

return WorldBuilder
