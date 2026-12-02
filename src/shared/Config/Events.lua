-- Time-based events: seasonal Dubai festivals, weekend events, global
-- market events, limited-time shop rotation, rare vehicle drops and
-- business challenges.

local Events = {}

-- Seasonal events (UTC dates, inclusive). A season with endMonth < startMonth
-- wraps around the new year.
Events.Seasons = {
	{
		id = "nationalday",
		name = "UAE National Day Celebration",
		icon = "🇦🇪",
		startMonth = 11,
		startDay = 28,
		endMonth = 12,
		endDay = 5,
		desc = "+25% oil sale prices and fireworks over Downtown every night.",
		bonus = { oilPrice = 0.25 },
		fireworks = true,
		exclusives = { "unitygt" },
	},
	{
		id = "shoppingfest",
		name = "Dubai Shopping Festival",
		icon = "🛍️",
		startMonth = 12,
		startDay = 13,
		endMonth = 1,
		endDay = 31,
		desc = "20% off every vehicle and property in the Luxury Shop.",
		bonus = { discount = { car = 0.2, heli = 0.2, jet = 0.2, yacht = 0.2, property = 0.2 } },
		fireworks = true,
		exclusives = { "pearlcoupe" },
	},
	{
		id = "rally",
		name = "Desert Rally Season",
		icon = "🏁",
		startMonth = 2,
		startDay = 1,
		endMonth = 3,
		endDay = 31,
		desc = "Cars 15% off and +15% oil extraction on the desert fields.",
		bonus = { discount = { car = 0.15 }, production = 0.15 },
		exclusives = { "rallyraptor" },
	},
	{
		id = "goldsouk",
		name = "Spring Gold Souk Festival",
		icon = "🪙",
		startMonth = 4,
		startDay = 1,
		endMonth = 5,
		endDay = 31,
		desc = "+20% income from every business.",
		bonus = { business = 0.2 },
		exclusives = { "soukroadster" },
	},
	{
		id = "summer",
		name = "Dubai Summer Surprises",
		icon = "☀️",
		startMonth = 6,
		startDay = 1,
		endMonth = 8,
		endDay = 31,
		desc = "Yachts 20% off and +15% business income.",
		bonus = { discount = { yacht = 0.2 }, business = 0.15 },
		exclusives = { "summercruiser" },
	},
	{
		id = "energysummit",
		name = "Global Energy Summit",
		icon = "⚡",
		startMonth = 9,
		startDay = 1,
		endMonth = 10,
		endDay = 31,
		desc = "+20% premiums on every oil contract.",
		bonus = { contract = 0.2 },
		exclusives = { "summitheli" },
	},
	{
		id = "airshow",
		name = "Dubai Airshow",
		icon = "🛩️",
		startMonth = 11,
		startDay = 1,
		endMonth = 11,
		endDay = 27,
		desc = "Helicopters and jets 20% off.",
		bonus = { discount = { heli = 0.2, jet = 0.2 } },
		exclusives = { "airshowjet" },
	},
}

-- Saturday & Sunday (UTC)
Events.Weekend = {
	id = "weekend",
	name = "Weekend Oil Boom",
	icon = "🎉",
	desc = "+50% oil extraction and double daily mission rewards.",
	bonus = { production = 0.5, missionMult = 2 },
}

-- Global oil market events
Events.MarketEvents = {
	{
		id = "opec",
		name = "OPEC+ Production Cut",
		desc = "Supply tightens - crude prices climb!",
		priceMult = 1.3,
		weight = 3,
	},
	{
		id = "glut",
		name = "Global Supply Glut",
		desc = "Too much oil on the market - prices fall.",
		priceMult = 0.75,
		weight = 3,
	},
	{
		id = "strait",
		name = "Shipping Lane Disruption",
		desc = "Tankers delayed worldwide - prices spike!",
		priceMult = 1.45,
		weight = 1.5,
	},
	{
		id = "demand",
		name = "Asian Demand Surge",
		desc = "Factories are hungry for fuel - prices rise.",
		priceMult = 1.2,
		weight = 3,
	},
	{
		id = "green",
		name = "Green Energy Push",
		desc = "Electric cars boom - oil prices dip.",
		priceMult = 0.85,
		weight = 2,
	},
	{
		id = "sandstorm",
		name = "Great Sandstorm",
		desc = "A sandstorm sweeps the desert - extraction -35%, prices +10%.",
		priceMult = 1.1,
		productionMult = 0.65,
		weight = 1.5,
	},
	{
		id = "discovery",
		name = "Geological Breakthrough",
		desc = "New seismic data - every survey finds at least a Rich reserve!",
		priceMult = 1.0,
		discovery = true,
		weight = 1.5,
	},
}
Events.MARKET_EVENT_GAP = { 200, 380 }
Events.MARKET_EVENT_DURATION = { 120, 210 }

-- Limited-time shop rotation
Events.LIMITED_WINDOW = 4 * 3600 -- seconds per rotation
Events.LIMITED_COUNT = 2
Events.LimitedPool = {
	"neonbuggy",
	"carboncommander",
	"emeraldveloce",
	"chrometempesta",
	"midnightphantom",
	"rosehyperion",
	"goldhornet",
}

-- Rare vehicle drops in the city
Events.RARE_VEHICLE_GAP = { 900, 1500 }
Events.RARE_VEHICLE_LIFETIME = 300

-- Business challenges
Events.CHALLENGE_GAP = 420 -- seconds between challenges
Events.CHALLENGE_DURATION = 300
Events.CHALLENGE_PRIZE_MINUTES = { 12, 7, 4 } -- minutes of the winner's income
Events.CHALLENGE_PARTICIPATION_MINUTES = 1.5
Events.Challenges = {
	{ id = "oilsold", name = "Oil Rush", desc = "Sell the most barrels of oil.", unit = "bbl" },
	{ id = "refined", name = "Refinery Race", desc = "Refine the most barrels.", unit = "bbl" },
	{ id = "earned", name = "Money Maker", desc = "Earn the most money (any source).", unit = "$" },
	{ id = "upgrades", name = "Expansion Blitz", desc = "Make the most purchases & upgrades.", unit = "upgrades" },
	{ id = "distance", name = "Desert Cruise", desc = "Drive, sail or fly the furthest.", unit = "studs" },
	{ id = "clicks", name = "Click Frenzy", desc = "Click EXTRACT OIL the most times.", unit = "clicks" },
}

-- Double Money Rush: server-wide x2 click & extractor income
Events.MONEY_RUSH_GAP = { 1500, 2400 }
Events.MONEY_RUSH_DURATION = 180

-- Car meets & yacht parties
Events.SOCIAL_EVENT_DURATION = 240
Events.SOCIAL_EVENT_COOLDOWN = 600
Events.SOCIAL_EVENT_RADIUS = 90
Events.SOCIAL_REWARD_MINUTES = 3

local function inRange(month, day, s)
	local v = month * 100 + day
	local a = s.startMonth * 100 + s.startDay
	local b = s.endMonth * 100 + s.endDay
	if a <= b then
		return v >= a and v <= b
	end
	return v >= a or v <= b
end

-- Returns the active season config (or nil) for a unix time
function Events.seasonAt(unixTime: number)
	local t = os.date("!*t", unixTime)
	for _, s in ipairs(Events.Seasons) do
		if inRange(t.month, t.day, s) then
			return s
		end
	end
	return nil
end

function Events.isWeekend(unixTime: number): boolean
	local t = os.date("!*t", unixTime)
	return t.wday == 1 or t.wday == 7 -- Sunday = 1, Saturday = 7
end

-- Deterministic limited rotation for a given time
function Events.limitedAt(unixTime: number)
	local window = math.floor(unixTime / Events.LIMITED_WINDOW)
	local rng = Random.new(window * 7919 + 17)
	local pool = table.clone(Events.LimitedPool)
	local picks = {}
	for _ = 1, math.min(Events.LIMITED_COUNT, #pool) do
		local i = rng:NextInteger(1, #pool)
		table.insert(picks, pool[i])
		table.remove(pool, i)
	end
	local endsAt = (window + 1) * Events.LIMITED_WINDOW
	return picks, endsAt
end

return Events
