-- Core oil economy tuning. Every number the oil business uses lives here.

local Economy = {}

Economy.START_CASH = 25_000
Economy.RIG_SLOTS = 6

-- Market -------------------------------------------------------------------
Economy.BASE_CRUDE_PRICE = 80 -- $/bbl
Economy.REFINED_RATIO = 1.65 -- refined products sell for this multiple of crude
Economy.PRICE_MIN = 35
Economy.PRICE_MAX = 190
Economy.PRICE_TICK = 5 -- seconds between price updates
Economy.PRICE_HISTORY = 120 -- points kept (10 minutes)
Economy.INSTANT_SELL_FEE = 0.20 -- broker fee for "Sell Now"
Economy.FUEL_COST_RATE = 0.03 -- fleet fuel & crew cost, fraction of cargo value
Economy.EXTRACTION_COST = 1.25 -- operating cost per barrel extracted
Economy.REFINING_COST = 2.0 -- operating cost per barrel refined

-- Rigs ---------------------------------------------------------------------
-- cost = price to build (tier 1) or upgrade into this tier
Economy.RigTiers = {
	{ name = "Starter Pumpjack", cost = 12_000, rate = 1.0, buffer = 400, rank = 1 },
	{ name = "Pumpjack Pro", cost = 60_000, rate = 2.2, buffer = 1_000, rank = 1 },
	{ name = "Derrick Rig", cost = 1_500_000, rate = 6, buffer = 2_500, rank = 2 },
	{ name = "Rotary Drilling Rig", cost = 30_000_000, rate = 20, buffer = 10_000, rank = 3 },
	{ name = "Deep Well Mega Rig", cost = 250_000_000, rate = 60, buffer = 30_000, rank = 4 },
	{ name = "Sovereign Super Rig", cost = 3_000_000_000, rate = 300, buffer = 150_000, rank = 5 },
}

-- Survey sites. Slot 1 starts with a Common reserve and a Starter Pumpjack.
Economy.Slots = {
	{ rank = 1, survey = 2_500, pipeline = 6_000 },
	{ rank = 1, survey = 5_000, pipeline = 12_000 },
	{ rank = 1, survey = 20_000, pipeline = 40_000 },
	{ rank = 2, survey = 150_000, pipeline = 250_000 },
	{ rank = 3, survey = 1_500_000, pipeline = 2_000_000 },
	{ rank = 4, survey = 15_000_000, pipeline = 20_000_000 },
}
Economy.SURVEY_REPEAT_GROWTH = 0.35 -- each extra survey on the same site costs +35%
Economy.SURVEY_TIME = 12 -- seconds of seismic scanning

-- Reserve rarities. size = barrels for a tier-1 well; deeper rigs scale it up.
Economy.Rarities = {
	{
		id = "common",
		name = "Common Reserve",
		weight = 58,
		mult = 1.0,
		size = 30_000,
		color = Color3.fromRGB(190, 190, 190),
	},
	{
		id = "rich",
		name = "Rich Reserve",
		weight = 27,
		mult = 1.6,
		size = 60_000,
		color = Color3.fromRGB(90, 220, 120),
	},
	{
		id = "rare",
		name = "Rare Oil Field",
		weight = 11,
		mult = 2.5,
		size = 150_000,
		color = Color3.fromRGB(70, 160, 255),
	},
	{
		id = "legendary",
		name = "Legendary Black Gold",
		weight = 3.5,
		mult = 4.0,
		size = 600_000,
		color = Color3.fromRGB(255, 170, 30),
	},
	{
		id = "mythic",
		name = "Sheikh's Fortune",
		weight = 0.5,
		mult = 8.0,
		size = 3_000_000,
		color = Color3.fromRGB(230, 80, 255),
	},
}
Economy.RarityIndex = {}
for i, r in ipairs(Economy.Rarities) do
	Economy.RarityIndex[r.id] = i
end

-- Storage ------------------------------------------------------------------
Economy.MAX_TANKS = 8
Economy.TANK_BASE_COST = 10_000 -- price of the 2nd tank
Economy.TANK_COST_GROWTH = 2.6
Economy.TANK_BASE_CAPACITY = 2_000
Economy.TANK_CAPACITY_GROWTH = 1.75 -- per storage tech level

-- Refineries ---------------------------------------------------------------
Economy.Refineries = {
	{ cost = 50_000, rank = 1 },
	{ cost = 500_000, rank = 2 },
	{ cost = 8_000_000, rank = 3 },
	{ cost = 150_000_000, rank = 4 },
}
Economy.REFINERY_BASE_RATE = 2.5 -- bbl/s per refinery at refining tech 1
Economy.REFINERY_RATE_GROWTH = 1.7

-- Port terminal unlocks sea tankers and international contracts
Economy.PORT_TERMINAL = { cost = 1_500_000, rank = 3 }

-- Fleet --------------------------------------------------------------------
Economy.Fleet = {
	{
		id = "hauler",
		name = "Desert Hauler",
		kind = "land",
		capacity = 60,
		trip = 30,
		cost = 8_000,
		rank = 1,
		color = Color3.fromRGB(230, 200, 140),
	},
	{
		id = "xl",
		name = "Tanker Truck XL",
		kind = "land",
		capacity = 300,
		trip = 36,
		cost = 75_000,
		rank = 2,
		color = Color3.fromRGB(220, 220, 225),
	},
	{
		id = "roadtrain",
		name = "Road Train",
		kind = "land",
		capacity = 1_500,
		trip = 45,
		cost = 750_000,
		rank = 3,
		color = Color3.fromRGB(200, 60, 50),
	},
	{
		id = "coastal",
		name = "Coastal Tanker",
		kind = "sea",
		capacity = 20_000,
		trip = 90,
		cost = 6_000_000,
		rank = 3,
		color = Color3.fromRGB(60, 90, 140),
	},
	{
		id = "aframax",
		name = "Aframax Tanker",
		kind = "sea",
		capacity = 150_000,
		trip = 120,
		cost = 90_000_000,
		rank = 4,
		color = Color3.fromRGB(150, 40, 40),
	},
	{
		id = "vlcc",
		name = "VLCC Supertanker",
		kind = "sea",
		capacity = 1_200_000,
		trip = 150,
		cost = 1_500_000_000,
		rank = 5,
		color = Color3.fromRGB(30, 30, 35),
	},
}
Economy.FleetIndex = {}
for i, f in ipairs(Economy.Fleet) do
	Economy.FleetIndex[f.id] = i
end
Economy.MAX_LAND_VEHICLES = 15
Economy.MAX_SHIPS = 10

-- Technology ---------------------------------------------------------------
Economy.Tech = {
	{
		id = "drill",
		name = "Drilling Technology",
		desc = "Extract oil faster from every rig.",
		max = 20,
		baseCost = 40_000,
		growth = 2.0,
		rank = 1,
	},
	{
		id = "refining",
		name = "Refining Technology",
		desc = "Each refinery processes more crude per second.",
		max = 18,
		baseCost = 40_000,
		growth = 2.3,
		rank = 1,
	},
	{
		id = "storage",
		name = "Storage Technology",
		desc = "Every storage tank holds more barrels.",
		max = 16,
		baseCost = 12_000,
		growth = 2.1,
		rank = 1,
	},
	{
		id = "logistics",
		name = "Logistics Technology",
		desc = "Trucks and tankers complete trips faster.",
		max = 12,
		baseCost = 15_000,
		growth = 2.3,
		rank = 1,
	},
	{
		id = "geology",
		name = "Geology & Seismic Tech",
		desc = "Better odds of discovering rare oil fields.",
		max = 10,
		baseCost = 50_000,
		growth = 2.5,
		rank = 2,
	},
}
Economy.TechIndex = {}
for i, t in ipairs(Economy.Tech) do
	Economy.TechIndex[t.id] = i
end
Economy.DRILL_BONUS_PER_LEVEL = 0.15
Economy.LOGISTICS_BONUS_PER_LEVEL = 0.10
Economy.GEOLOGY_LUCK_PER_LEVEL = 0.12

-- Staff --------------------------------------------------------------------
Economy.Staff = {
	{
		id = "workers",
		name = "Oil Workers",
		icon = "👷",
		max = 30,
		hireCost = 5_000,
		hireGrowth = 1.22,
		salary = 60, -- $ per minute each (before rank scaling)
		rank = 1,
		effect = "+3% oil extraction each",
	},
	{
		id = "engineers",
		name = "Engineers",
		icon = "🧑‍🔧",
		max = 15,
		hireCost = 20_000,
		hireGrowth = 1.20,
		salary = 400,
		rank = 1,
		effect = "+8% refining, +2% extraction, fewer breakdowns & leaks, faster repairs",
	},
	{
		id = "security",
		name = "Security Officers",
		icon = "💂",
		max = 15,
		hireCost = 40_000,
		hireGrowth = 1.22,
		salary = 600,
		rank = 2,
		effect = "-6% oil theft chance & losses each",
	},
	{
		id = "managers",
		name = "Managers",
		icon = "🧑‍💼",
		max = 8,
		hireCost = 250_000,
		hireGrowth = 1.55,
		salary = 3_000,
		rank = 2,
		effect = "+1h offline cap, +7% offline efficiency, +4% business income each",
	},
}
Economy.StaffIndex = {}
for i, s in ipairs(Economy.Staff) do
	Economy.StaffIndex[s.id] = i
end
Economy.SALARY_RANK_SCALE = { 1, 2, 5, 15, 60, 250, 1000 }
Economy.PAYROLL_INTERVAL = 60
Economy.UNPAID_STAFF_EFFICIENCY = 0.5

-- Offline earnings ---------------------------------------------------------
Economy.OFFLINE_BASE_HOURS = 2
Economy.OFFLINE_HOURS_PER_MANAGER = 1
Economy.OFFLINE_BASE_EFFICIENCY = 0.35
Economy.OFFLINE_EFFICIENCY_PER_MANAGER = 0.07
Economy.OFFLINE_MIN_SECONDS = 120

-- Field incidents ---------------------------------------------------------
Economy.Incidents = {
	interval = { 200, 420 }, -- seconds between incident rolls per player
	breakdownRepair = 90, -- auto-repair time without engineers
	leakRepair = 60,
	theftLoss = { 0.06, 0.14 }, -- fraction of stored crude stolen
	gusherDuration = 60,
	gusherMult = 3,
}

return Economy
