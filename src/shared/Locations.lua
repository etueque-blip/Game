-- World layout shared by the world builder (server), gameplay services and
-- the client travel menu. +X = east (desert), -X = west (sea).

local Locations = {}

Locations.LAND_Y = 4 -- top of the desert terrain
Locations.WATER_Y = 0 -- sea surface
Locations.MAX_PLOTS = 8

Locations.PLOT_SIZE = 280

-- Oil field plots line both sides of the desert highway (z = 0).
function Locations.plotCFrame(index: number): CFrame
	local col = (index - 1) % 4
	local north = index <= 4
	local x = 400 + col * 360
	local z = north and -300 or 300
	local pos = Vector3.new(x, Locations.LAND_Y, z)
	-- LookVector (local -Z) faces the highway
	local facing = north and Vector3.new(0, 0, 1) or Vector3.new(0, 0, -1)
	return CFrame.lookAt(pos, pos + facing)
end

-- Local layout inside a plot (front = -Z = gate side)
Locations.PlotLayout = {
	gate = Vector3.new(0, 0, -140),
	spawn = Vector3.new(0, 0, -112),
	sign = Vector3.new(46, 0, -146),
	hq = Vector3.new(0, 0, -62),
	depot = Vector3.new(-62, 0, -112),
	manifold = Vector3.new(-40, 0, -10),
	rigs = {
		Vector3.new(-82, 0, 40),
		Vector3.new(0, 0, 40),
		Vector3.new(82, 0, 40),
		Vector3.new(-82, 0, 108),
		Vector3.new(0, 0, 108),
		Vector3.new(82, 0, 108),
	},
	tanks = {
		Vector3.new(-122, 0, -70),
		Vector3.new(-98, 0, -70),
		Vector3.new(-122, 0, -44),
		Vector3.new(-98, 0, -44),
		Vector3.new(-122, 0, -18),
		Vector3.new(-98, 0, -18),
		Vector3.new(-122, 0, 8),
		Vector3.new(-98, 0, 8),
	},
	refineries = {
		Vector3.new(64, 0, -82),
		Vector3.new(112, 0, -82),
		Vector3.new(64, 0, -28),
		Vector3.new(112, 0, -28),
	},
}

function Locations.plotPoint(index: number, localPos: Vector3): CFrame
	return Locations.plotCFrame(index) * CFrame.new(localPos)
end

-- Palm island mansion lots ---------------------------------------------------
Locations.PALM_TRUNK_START = -900
Locations.PALM_TRUNK_END = -1500
Locations.PALM_FROND_X = { -1030, -1150, -1270, -1390 }
Locations.FROND_LENGTH = 300
Locations.FROND_WIDTH = 64

function Locations.frondDirection(index: number): Vector3
	local north = index <= 4
	return Vector3.new(-0.5, 0, north and -0.866 or 0.866).Unit
end

function Locations.frondBase(index: number): Vector3
	local x = Locations.PALM_FROND_X[((index - 1) % 4) + 1]
	return Vector3.new(x, Locations.LAND_Y, 0)
end

-- Lot CFrame: LookVector points back toward the trunk (lot entrance)
function Locations.mansionLotCFrame(index: number): CFrame
	local dir = Locations.frondDirection(index)
	local center = Locations.frondBase(index) + dir * 232
	return CFrame.lookAt(center, center - dir)
end

-- Private islands -------------------------------------------------------------
Locations.ISLAND_RADIUS = 72
function Locations.islandCFrame(index: number): CFrame
	local col = (index - 1) % 4
	local north = index <= 4
	local pos = Vector3.new(-2050 - col * 200, Locations.LAND_Y, north and -280 or 280)
	return CFrame.lookAt(pos, pos + Vector3.new(1, 0, 0))
end

-- Marina Sky Tower penthouse floors ----------------------------------------------
Locations.PENTHOUSE_TOWER = Vector3.new(-610, Locations.LAND_Y, -505)
Locations.PENTHOUSE_BASE_HEIGHT = 300
Locations.PENTHOUSE_FLOOR_HEIGHT = 28
Locations.PENTHOUSE_SIZE = 56

function Locations.penthouseFloorCFrame(index: number): CFrame
	local y = Locations.LAND_Y + Locations.PENTHOUSE_BASE_HEIGHT + (index - 1) * Locations.PENTHOUSE_FLOOR_HEIGHT
	local p = Locations.PENTHOUSE_TOWER
	return CFrame.lookAt(Vector3.new(p.X, y, p.Z), Vector3.new(p.X - 1, y, p.Z))
end

-- City & points of interest -------------------------------------------------------
Locations.BURJ = Vector3.new(-480, Locations.LAND_Y, -40)
Locations.BURJ_DECK_HEIGHT = 640 -- absolute Y of the observation deck floor
Locations.CAR_MEET = Vector3.new(-280, Locations.LAND_Y, 350)
Locations.MARINA_BASIN = Vector3.new(-630, Locations.WATER_Y, -700)
Locations.CANAL_Z = -700
Locations.PORT_QUAY = Vector3.new(-760, Locations.LAND_Y, 720)
Locations.RUNWAY = Vector3.new(250, Locations.LAND_Y, 820)
Locations.RUNWAY_LENGTH = 1300
Locations.SAIL_HOTEL = Vector3.new(-1010, Locations.LAND_Y, 330)

-- Travel destinations (fast travel menu). y is ground level; players are
-- placed a few studs above.
Locations.POIs = {
	{ id = "plot", name = "My Oil Field", icon = "🛢️", dynamic = true },
	{ id = "downtown", name = "Downtown Dubai", icon = "🏙️", pos = Vector3.new(-480, Locations.LAND_Y, 140) },
	{ id = "skydeck", name = "Sky Tower Observation Deck", icon = "🗼", rank = 2 },
	{ id = "mall", name = "Grand Mall", icon = "🛍️", pos = Vector3.new(-280, Locations.LAND_Y, -132) },
	{ id = "dealer", name = "Emirates Motors", icon = "🏎️", pos = Vector3.new(-220, Locations.LAND_Y, 142) },
	{ id = "exchange", name = "Dubai Oil Exchange", icon = "📈", pos = Vector3.new(-630, Locations.LAND_Y, 282) },
	{ id = "business", name = "Business Bay Center", icon = "🏢", pos = Vector3.new(-630, Locations.LAND_Y, -138) },
	{ id = "carmeet", name = "Car Meet Plaza", icon = "🚘", pos = Locations.CAR_MEET },
	{ id = "marina", name = "Dubai Marina", icon = "⛵", pos = Vector3.new(-540, Locations.LAND_Y, -640) },
	{ id = "palm", name = "Palm Islands", icon = "🌴", pos = Vector3.new(-940, Locations.LAND_Y, 0) },
	{ id = "sailhotel", name = "Sail Hotel", icon = "🏨", pos = Vector3.new(-880, Locations.LAND_Y, 330) },
	{ id = "port", name = "Jebel Port", icon = "⚓", pos = Vector3.new(-700, Locations.LAND_Y, 640) },
	{ id = "airport", name = "Dubai International Airport", icon = "🛫", pos = Vector3.new(250, Locations.LAND_Y, 645) },
	{ id = "oilfields", name = "Desert Oil Fields", icon = "🏜️", pos = Vector3.new(220, Locations.LAND_Y, 0) },
	{ id = "mansion", name = "My Mansion", icon = "🏰", dynamic = true },
	{ id = "penthouse", name = "My Penthouse", icon = "🌆", dynamic = true },
	{ id = "island", name = "My Private Island", icon = "🏝️", dynamic = true },
}
Locations.POIById = {}
for _, p in ipairs(Locations.POIs) do
	Locations.POIById[p.id] = p
end

-- Vehicle spawn points ----------------------------------------------------------
Locations.BoatSpawns = {
	CFrame.lookAt(Vector3.new(-860, 0, -700), Vector3.new(-960, 0, -700)), -- marina canal
	CFrame.lookAt(Vector3.new(-1060, 0, 600), Vector3.new(-1160, 0, 600)), -- port
	CFrame.lookAt(Vector3.new(-1000, 0, 120), Vector3.new(-1100, 0, 120)), -- palm entrance
}
Locations.JetSpawn = CFrame.lookAt(
	Vector3.new(-330, Locations.LAND_Y + 6, 820),
	Vector3.new(0, Locations.LAND_Y + 6, 820)
)
Locations.HeliPads = {
	Vector3.new(470, Locations.LAND_Y, 690),
	Vector3.new(-430, Locations.LAND_Y, 150),
}
Locations.CarSpawnDefault = CFrame.lookAt(
	Vector3.new(-120, Locations.LAND_Y + 3, 0),
	Vector3.new(0, Locations.LAND_Y + 3, 0)
)

return Locations
