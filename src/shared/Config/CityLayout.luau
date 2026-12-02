--!strict
-- Single source of truth for the city geometry.
-- The city is a 6x6 grid of blocks (160x160 studs) separated by 40 stud roads.
-- Roads run along x = -600 + 200k and z = -600 + 200k (k = 0..6).
-- Four districts, one per quadrant. Every interactive point used by the server
-- (validation), the client (GPS / map) and the CityBuilder is defined here.

local Layout = {}

Layout.ROAD_SPACING = 200
Layout.ROAD_WIDTH = 40
Layout.BLOCK_SIZE = 160
Layout.HALF = 600 -- outer ring roads sit at +-600
Layout.LOT_Y = 0.6 -- top of sidewalks / lots
Layout.ROAD_Y = 0.05 -- top of asphalt
Layout.LANE_OFFSET = 8 -- NPC traffic lane offset from road centre
Layout.PARK_OFFSET = 15 -- kerbside parking offset from road centre
Layout.KMH_PER_STUD = 1.5 -- speedometer conversion (studs/s -> km/h)
Layout.WORLD_LIMIT = 780

local function yawFor(facing: string): number
	if facing == "N" then
		return 0
	elseif facing == "S" then
		return math.pi
	elseif facing == "W" then
		return math.pi / 2
	else
		return -math.pi / 2
	end
end
Layout.yawFor = yawFor

function Layout.blockCenter(i: number, j: number): Vector3
	return Vector3.new(-500 + i * 200, 0, -500 + j * 200)
end
local B = Layout.blockCenter

function Layout.roadCoord(k: number): number
	return -600 + k * 200
end

-- Districts ---------------------------------------------------------------
export type District = {
	id: string,
	name: string,
	color: Color3,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	speedLimit: number, -- km/h
	description: string,
}

Layout.Districts = {
	Residential = {
		id = "Residential",
		name = "Residential District",
		color = Color3.fromRGB(120, 200, 140),
		minX = -620,
		maxX = 0,
		minZ = -620,
		maxZ = 0,
		speedLimit = 70,
		description = "Apartments, family houses and the corner shops where everyone starts.",
	},
	Downtown = {
		id = "Downtown",
		name = "Downtown",
		color = Color3.fromRGB(110, 170, 255),
		minX = 0,
		maxX = 620,
		minZ = -620,
		maxZ = 0,
		speedLimit = 80,
		description = "Glass towers, City Hall, the Police Station and the Velvet Nightclub.",
	},
	Industrial = {
		id = "Industrial",
		name = "Industrial District",
		color = Color3.fromRGB(230, 160, 80),
		minX = -620,
		maxX = 0,
		minZ = 0,
		maxZ = 620,
		speedLimit = 90,
		description = "Docks, warehouses, the delivery depot and some very quiet back rooms.",
	},
	Luxury = {
		id = "Luxury",
		name = "Luxury District",
		color = Color3.fromRGB(240, 205, 100),
		minX = 0,
		maxX = 620,
		minZ = 0,
		maxZ = 620,
		speedLimit = 80,
		description = "Villas, the Aurum Hotel, Prestige Motors and the Moretti estate.",
	},
} :: { [string]: District }

Layout.DistrictOrder = { "Residential", "Downtown", "Industrial", "Luxury" }

function Layout.districtAt(pos: Vector3): string
	if pos.X < 0 then
		return if pos.Z < 0 then "Residential" else "Industrial"
	else
		return if pos.Z < 0 then "Downtown" else "Luxury"
	end
end

function Layout.blockDistrict(i: number, j: number): string
	return Layout.districtAt(B(i, j))
end

-- Street names ------------------------------------------------------------
-- Roads with constant x (running north/south) are avenues, constant z are streets.
Layout.AvenueNames = { "Westside Ave", "Elm Ave", "Carver Ave", "Central Ave", "Grand Ave", "Marble Ave", "Eastshore Ave" }
Layout.StreetNames = { "Hill St", "Oak St", "Pine St", "Main St", "Mill St", "Harbor St", "Bay St" }

-- Buildings with interiors ------------------------------------------------
export type Building = {
	id: string,
	name: string,
	cf: CFrame,
	size: Vector3, -- width (local x), height, depth (local z)
	district: string,
	points: { [string]: Vector3 }, -- LOCAL offsets (y = 0 is the floor)
}

local function building(id: string, name: string, pos: Vector3, facing: string, size: Vector3, points: { [string]: Vector3 }): Building
	local cf = CFrame.new(pos.X, Layout.LOT_Y, pos.Z) * CFrame.Angles(0, yawFor(facing), 0)
	return {
		id = id,
		name = name,
		cf = cf,
		size = size,
		district = Layout.districtAt(pos),
		points = points,
	}
end

Layout.Buildings = {} :: { [string]: Building }
local Bld = Layout.Buildings

Bld.hideout = building("hideout", "Sunset Apartments", B(1, 1) + Vector3.new(0, 0, 10), "N", Vector3.new(64, 56, 44), {
	door = Vector3.new(0, 0, -22),
	stash = Vector3.new(22, 0, 14),
	atm = Vector3.new(-20, 0, -24.5),
	spawn = Vector3.new(0, 0, -40),
})

Bld.shop = building("shop", "Corner Shop", B(2, 1) + Vector3.new(-45, 0, -45), "N", Vector3.new(34, 16, 28), {
	door = Vector3.new(0, 0, -14),
	safe = Vector3.new(11, 0, 9),
	familySafe = Vector3.new(-11, 0, 9),
	sign = Vector3.new(10, 0, -17),
})

Bld.police = building("police", "Police Station", B(3, 1) + Vector3.new(0, 0, 5), "N", Vector3.new(100, 26, 70), {
	door = Vector3.new(0, 0, -35),
	frontDesk = Vector3.new(0, 0, -22),
	police_traffic = Vector3.new(-36, 0, -18),
	police_officer = Vector3.new(-36, 0, -2),
	police_detective = Vector3.new(-36, 0, 14),
	police_sergeant = Vector3.new(36, 0, -18),
	police_lieutenant = Vector3.new(36, 0, -2),
	police_captain = Vector3.new(36, 0, 14),
	police_chief = Vector3.new(-26, 0, 28),
	cell1 = Vector3.new(14, 0, 29),
	cell2 = Vector3.new(24, 0, 29),
	cell3 = Vector3.new(34, 0, 29),
	cell4 = Vector3.new(44, 0, 29),
	jailExit = Vector3.new(0, 0, -44),
})

Bld.cityhall = building("cityhall", "City Hall", B(4, 1) + Vector3.new(0, 0, 12), "N", Vector3.new(110, 34, 66), {
	door = Vector3.new(0, 0, -33),
	gov_council = Vector3.new(-40, 0, -14),
	gov_commissioner = Vector3.new(-40, 0, 6),
	gov_deputymayor = Vector3.new(40, 0, -14),
	gov_mayor = Vector3.new(40, 0, 6),
	gov_governor = Vector3.new(-18, 0, 24),
	gov_minister = Vector3.new(18, 0, 24),
})

Bld.nightclub = building("nightclub", "Velvet Nightclub", B(3, 2) + Vector3.new(-25, 0, -35), "N", Vector3.new(60, 20, 50), {
	door = Vector3.new(0, 0, -25),
	safe = Vector3.new(24, 0, 19),
	familySafe = Vector3.new(-24, 0, 19),
	sign = Vector3.new(12, 0, -28),
	dance = Vector3.new(0, 0, 4),
})

Bld.bank = building("bank", "Empire Bank", B(4, 2) + Vector3.new(25, 0, -20), "N", Vector3.new(60, 110, 60), {
	door = Vector3.new(0, 0, -30),
	atm1 = Vector3.new(-18, 0, -12),
	atm2 = Vector3.new(18, 0, -12),
})

Bld.security = building("security", "Shield Security", B(4, 2) + Vector3.new(-45, 0, -40), "N", Vector3.new(36, 14, 26), {
	door = Vector3.new(0, 0, -13),
	desk = Vector3.new(-6, 0, 4),
	payroll = Vector3.new(10, 0, 6),
})

Bld.construction = building("construction", "Ironworks Construction Site", B(1, 3) + Vector3.new(-45, 0, -55), "N", Vector3.new(22, 9, 10), {
	door = Vector3.new(0, 0, -5),
	payroll = Vector3.new(4, 0, -7),
	foreman = Vector3.new(-5, 0, -8),
})

Bld.depot = building("depot", "Swift Delivery Depot", B(2, 3) + Vector3.new(0, 0, 15), "N", Vector3.new(80, 22, 50), {
	door = Vector3.new(0, 0, -25),
	dispatcher = Vector3.new(-28, 0, -14),
	payroll = Vector3.new(-36, 0, -6),
	pickup = Vector3.new(0, 0, 14),
	atm = Vector3.new(30, 0, -26.5),
})

Bld.warehouse = building("warehouse", "Harbor Warehouse", B(0, 4), "N", Vector3.new(90, 30, 70), {
	door = Vector3.new(0, 0, -35),
	safe = Vector3.new(35, 0, 25),
	familySafe = Vector3.new(-35, 0, 25),
	sign = Vector3.new(14, 0, -38),
})

Bld.casino = building("casino", "Lucky Suds Laundromat", B(1, 4) + Vector3.new(-30, 0, -25), "N", Vector3.new(50, 14, 46), {
	door = Vector3.new(0, 0, -23),
	safe = Vector3.new(18, 0, 18),
	familySafe = Vector3.new(-18, 0, 18),
	sign = Vector3.new(12, 0, -26),
})

Bld.chopshop = building("chopshop", "Rusty's Chop Shop", B(1, 4) + Vector3.new(40, 0, 25), "N", Vector3.new(40, 16, 40), {
	door = Vector3.new(0, 0, -20),
	drop = Vector3.new(0, 0, -34),
})

Bld.lab = building("lab", "Glimmer Lab", B(2, 4), "N", Vector3.new(50, 16, 40), {
	door = Vector3.new(0, 0, -20),
	safe = Vector3.new(15, 0, 12),
	familySafe = Vector3.new(-15, 0, 12),
	sign = Vector3.new(10, 0, -23),
})

Bld.exchange = building("exchange", "Glimmer Exchange", B(0, 5) + Vector3.new(-20, 0, -30), "N", Vector3.new(32, 12, 24), {
	door = Vector3.new(0, 0, -12),
	trade = Vector3.new(0, 0, 4),
})

Bld.dealership = building("dealership", "Prestige Motors", B(3, 3) + Vector3.new(0, 0, 10), "N", Vector3.new(100, 18, 60), {
	door = Vector3.new(0, 0, -30),
	desk = Vector3.new(0, 0, 22),
	car1 = Vector3.new(-36, 0, -10),
	car2 = Vector3.new(-12, 0, -10),
	car3 = Vector3.new(12, 0, -10),
	car4 = Vector3.new(36, 0, -10),
	car5 = Vector3.new(-26, 0, 12),
	car6 = Vector3.new(26, 0, 12),
	atm = Vector3.new(-44, 0, -31.5),
})

Bld.lounge = building("lounge", "The Gilded Lounge", B(4, 3) + Vector3.new(-30, 0, -35), "N", Vector3.new(40, 14, 30), {
	door = Vector3.new(0, 0, -15),
	trade = Vector3.new(0, 0, 6),
})

Bld.hotel = building("hotel", "Aurum Hotel", B(5, 3), "N", Vector3.new(70, 140, 60), {
	door = Vector3.new(0, 0, -30),
	safe = Vector3.new(25, 0, 20),
	familySafe = Vector3.new(-25, 0, 20),
	sign = Vector3.new(14, 0, -33),
})

Bld.hq = building("hq", "Villa Moretti", B(4, 4) + Vector3.new(0, 0, 15), "N", Vector3.new(70, 26, 50), {
	door = Vector3.new(0, 0, -25),
	don = Vector3.new(0, 0, 14),
	missionSafe = Vector3.new(25, 0, 18),
	registry = Vector3.new(-25, 0, -6),
	familyVault = Vector3.new(-25, 0, 18),
})

-- Convert a building-local point to world space.
function Layout.point(buildingId: string, pointName: string): Vector3
	local b = Bld[buildingId]
	assert(b, "Unknown building " .. buildingId)
	local p = b.points[pointName]
	assert(p, "Unknown point " .. pointName .. " in " .. buildingId)
	return (b.cf * CFrame.new(p)).Position
end

function Layout.pointCFrame(buildingId: string, pointName: string): CFrame
	local b = Bld[buildingId]
	local p = b.points[pointName]
	return b.cf * CFrame.new(p)
end

-- Open-air job sites (world positions) -----------------------------------
local function at(i: number, j: number, dx: number, dz: number): Vector3
	local c = B(i, j)
	return Vector3.new(c.X + dx, Layout.LOT_Y, c.Z + dz)
end
Layout.at = at

Layout.Construction = {
	pickups = { at(1, 3, -50, 40), at(1, 3, 45, 50), at(1, 3, 55, -40) },
	drops = { at(1, 3, 0, 0), at(1, 3, 20, -50) },
	generators = { at(1, 3, -60, -5), at(1, 3, 60, 10), at(1, 3, -10, 60) },
}

Layout.Security = {
	checkpoints = {
		{ name = "Empire Bank entrance", pos = at(4, 2, 25, -60) },
		{ name = "Empire Bank loading bay", pos = at(4, 2, 25, 40) },
		{ name = "Velvet Nightclub entrance", pos = at(3, 2, -40, -68) },
		{ name = "Velvet back alley", pos = at(3, 2, -25, 15) },
	},
	intruderSpots = { at(3, 2, -10, 15), at(4, 2, 45, 35), at(4, 2, -10, 20) },
}

Layout.Turf = {
	Residential = at(2, 0, 0, 0),
	Downtown = at(5, 2, 0, 0),
	Industrial = at(1, 5, 0, 0),
	Luxury = at(3, 5, 0, -20),
}
Layout.TURF_RADIUS = 20

Layout.RivalHangout = at(2, 5, -30, -40)

-- Protection-money storefronts (door positions on the sidewalk)
Layout.Storefronts = {
	{ name = "Lucky Wash", pos = at(2, 1, -5, -63) },
	{ name = "Tony's Pizzeria", pos = at(2, 1, 35, -63) },
	{ name = "Maison Or", pos = at(4, 3, 25, -54) },
	{ name = "Boulevard Watches", pos = at(3, 2, 45, -68) },
}

-- Houses & villas (used for delivery addresses) --------------------------
-- House blocks get 6 houses (3 north-facing, 3 south-facing); villa blocks get 2 villas.
Layout.HouseBlocks = { { 0, 0 }, { 0, 1 }, { 1, 2 }, { 0, 2 } }
Layout.VillaBlocks = { { 3, 4 }, { 5, 4 }, { 4, 5 }, { 5, 5 } }

export type House = { cf: CFrame, size: Vector3, door: Vector3, address: string, villa: boolean }
Layout.Houses = {} :: { House }

do
	local function streetName(zRoad: number): string
		local k = math.floor((zRoad + 600) / 200 + 0.5)
		return Layout.StreetNames[k + 1]
	end
	local number = 2
	for _, blk in ipairs(Layout.HouseBlocks) do
		local c = B(blk[1], blk[2])
		for _, dx in ipairs({ -45, 0, 45 }) do
			for _, side in ipairs({ -1, 1 }) do
				local facing = if side < 0 then "N" else "S"
				local pos = Vector3.new(c.X + dx, Layout.LOT_Y, c.Z + side * 42)
				local cf = CFrame.new(pos) * CFrame.Angles(0, yawFor(facing), 0)
				local door = (cf * CFrame.new(0, 0, -16)).Position
				local road = c.Z + side * 100
				table.insert(Layout.Houses, {
					cf = cf,
					size = Vector3.new(28, 14, 26),
					door = door,
					address = string.format("%d %s", number, streetName(road)),
					villa = false,
				})
				number += 2
			end
		end
	end
	for _, blk in ipairs(Layout.VillaBlocks) do
		local c = B(blk[1], blk[2])
		for _, side in ipairs({ -1, 1 }) do
			local facing = if side < 0 then "N" else "S"
			local pos = Vector3.new(c.X, Layout.LOT_Y, c.Z + side * 36)
			local cf = CFrame.new(pos) * CFrame.Angles(0, yawFor(facing), 0)
			local door = (cf * CFrame.new(0, 0, -24)).Position
			local road = c.Z + side * 100
			table.insert(Layout.Houses, {
				cf = cf,
				size = Vector3.new(60, 22, 40),
				door = door,
				address = string.format("%d %s", number + 100, streetName(road)),
				villa = true,
			})
			number += 2
		end
	end
end

-- Kerbside spots ----------------------------------------------------------
-- A kerbside spot on a road. axis "x" = road with constant z running east/west.
-- `line` is the road index 0..6, `along` the coordinate along the road,
-- `side` +1 = south/east half, -1 = north/west half. Cars face the legal direction.
function Layout.kerbSpot(axis: string, line: number, along: number, side: number): CFrame
	local r = Layout.roadCoord(line)
	if axis == "x" then
		-- east-bound traffic uses the south half (+z), west-bound the north half
		local z = r + side * Layout.PARK_OFFSET
		local dir = if side > 0 then Vector3.new(1, 0, 0) else Vector3.new(-1, 0, 0)
		local p = Vector3.new(along, Layout.ROAD_Y + 2.2, z)
		return CFrame.lookAt(p, p + dir)
	else
		-- north-bound uses the east half (+x), south-bound the west half
		local x = r + side * Layout.PARK_OFFSET
		local dir = if side > 0 then Vector3.new(0, 0, -1) else Vector3.new(0, 0, 1)
		local p = Vector3.new(x, Layout.ROAD_Y + 2.2, along)
		return CFrame.lookAt(p, p + dir)
	end
end
local K = Layout.kerbSpot

-- Where owned vehicles can be delivered (garage spawns), per district.
Layout.VehicleSpawns = {
	K("x", 2, -330, -1), -- Residential, in front of Sunset Apartments
	K("x", 2, -260, -1),
	K("z", 3, -470, 1), -- Residential / Downtown border
	K("x", 2, 140, -1), -- Downtown, police station
	K("z", 5, -200, 1), -- Downtown
	K("x", 3, -130, 1), -- Industrial, depot
	K("x", 3, -70, 1),
	K("x", 3, 60, 1), -- Luxury, dealership
	K("x", 3, 140, 1),
	K("z", 4, 260, -1), -- Luxury, Villa Moretti
}

Layout.DepotVanSpawns = { K("x", 3, -150, 1), K("x", 3, -110, 1), K("x", 3, -50, 1) }

-- Parked civilian cars that can be stolen.
Layout.ParkedCars = {
	K("x", 1, -480, 1),
	K("z", 1, -150, -1),
	K("x", 4, -420, -1),
	K("z", 2, 380, 1),
	K("x", 2, 420, 1),
	K("z", 5, 150, -1),
	K("x", 5, 230, -1),
	K("z", 6, -330, -1),
}

Layout.PoliceSpawn = K("x", 2, 60, -1)

-- Road graph (intersections) -------------------------------------------------
-- node index = k + 7 * l (k along x, l along z), 0-based
Layout.GRID_N = 7

function Layout.nodePos(k: number, l: number): Vector3
	return Vector3.new(Layout.roadCoord(k), Layout.ROAD_Y, Layout.roadCoord(l))
end

-- Intersections with traffic lights: along Central Ave (k = 3) and Main St (l = 3).
Layout.TrafficLightNodes = {} :: { { number } }
for k = 1, 5 do
	for l = 1, 5 do
		if k == 3 or l == 3 then
			table.insert(Layout.TrafficLightNodes, { k, l })
		end
	end
end
Layout.TRAFFIC_CYCLE = 14 -- seconds per green phase (x then z)
Layout.TRAFFIC_YELLOW = 3

-- Traffic light state for an axis at a given server time: "green" | "yellow" | "red"
function Layout.trafficState(axis: string, t: number): string
	local cycle = Layout.TRAFFIC_CYCLE
	local phase = math.floor(t / cycle) % 2 -- 0 = x has green, 1 = z has green
	local within = t % cycle
	local greenAxis = if phase == 0 then "x" else "z"
	if axis ~= greenAxis then
		return "red"
	end
	return if within > cycle - Layout.TRAFFIC_YELLOW then "yellow" else "green"
end

function Layout.hasTrafficLight(k: number, l: number): boolean
	return k >= 1 and k <= 5 and l >= 1 and l <= 5 and (k == 3 or l == 3)
end

-- Spawn plaza (in front of Sunset Apartments) ------------------------------------
Layout.Plaza = {
	center = at(1, 1, 0, -38),
	arch = at(1, 1, 0, -72),
	fountain = at(1, 1, -46, -40),
	statue = at(1, 1, 36, -52),
	carShow = at(1, 1, 56, -30),
	daily = at(1, 1, -20, -24),
	board = at(1, 1, -64, -30),
	vendor = at(1, 1, -50, -66),
}

-- Taxi stands (fast travel). Each sits on a sidewalk next to a kerb.
Layout.TaxiStands = {
	{ id = "plaza", name = "Sunset Plaza", pos = at(1, 1, 40, -74), kerb = Layout.kerbSpot("x", 1, -245, 1) },
	{ id = "downtown", name = "Empire Bank", pos = at(4, 2, -10, -74), kerb = Layout.kerbSpot("x", 2, 300, 1) },
	{ id = "industrial", name = "Delivery Depot", pos = at(2, 3, -40, -74), kerb = Layout.kerbSpot("x", 3, -130, 1) },
	{ id = "luxury", name = "Prestige Motors", pos = at(3, 3, 40, -74), kerb = Layout.kerbSpot("x", 3, 150, 1) },
}

-- Named locations for the map and GPS ------------------------------------
export type MapLocation = { id: string, name: string, pos: Vector3, category: string }

Layout.MapLocations = {
	{ id = "hideout", name = "Sunset Apartments (Hideout)", pos = Layout.point("hideout", "door"), category = "home" },
	{ id = "shop", name = "Corner Shop", pos = Layout.point("shop", "door"), category = "business" },
	{ id = "police", name = "Police Station", pos = Layout.point("police", "door"), category = "police" },
	{ id = "cityhall", name = "City Hall", pos = Layout.point("cityhall", "door"), category = "government" },
	{ id = "nightclub", name = "Velvet Nightclub", pos = Layout.point("nightclub", "door"), category = "business" },
	{ id = "bank", name = "Empire Bank", pos = Layout.point("bank", "door"), category = "bank" },
	{ id = "security", name = "Shield Security", pos = Layout.point("security", "door"), category = "job" },
	{ id = "construction", name = "Construction Site", pos = Layout.point("construction", "door"), category = "job" },
	{ id = "depot", name = "Delivery Depot", pos = Layout.point("depot", "door"), category = "job" },
	{ id = "warehouse", name = "Harbor Warehouse", pos = Layout.point("warehouse", "door"), category = "business" },
	{ id = "casino", name = "Lucky Suds (Casino)", pos = Layout.point("casino", "door"), category = "business" },
	{ id = "chopshop", name = "Rusty's Chop Shop", pos = Layout.point("chopshop", "drop"), category = "crime" },
	{ id = "lab", name = "Glimmer Lab", pos = Layout.point("lab", "door"), category = "business" },
	{ id = "exchange", name = "Glimmer Exchange", pos = Layout.point("exchange", "door"), category = "trade" },
	{ id = "dealership", name = "Prestige Motors", pos = Layout.point("dealership", "door"), category = "vehicles" },
	{ id = "lounge", name = "The Gilded Lounge", pos = Layout.point("lounge", "door"), category = "trade" },
	{ id = "hotel", name = "Aurum Hotel", pos = Layout.point("hotel", "door"), category = "business" },
	{ id = "hq", name = "Villa Moretti (Mafia HQ)", pos = Layout.point("hq", "door"), category = "mafia" },
} :: { MapLocation }

-- Where a taxi drops you for a map location (just outside the front door).
function Layout.dropoff(id: string): CFrame?
	local b = Layout.Buildings[id]
	if b and b.points.door then
		return b.cf * CFrame.new(b.points.door) * CFrame.new(0, 3.2, -8)
	end
	local loc = Layout.findLocation(id)
	if loc then
		return CFrame.new(loc.pos + Vector3.new(0, 3.2, 0))
	end
	return nil
end

function Layout.findLocation(id: string): MapLocation?
	for _, loc in ipairs(Layout.MapLocations) do
		if loc.id == id then
			return loc
		end
	end
	return nil
end

return Layout
