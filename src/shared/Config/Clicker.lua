-- "EXTRACT OIL" click-to-earn system: click levels, automatic extractors,
-- money boosts and the rules for stacking multipliers.

local Clicker = {}

-- Money per click at each level. cost = price to upgrade INTO that level.
Clicker.Levels = {
	{ value = 10, cost = 0 },
	{ value = 25, cost = 2_500 },
	{ value = 50, cost = 12_000 },
	{ value = 100, cost = 60_000 },
	{ value = 250, cost = 300_000 },
	{ value = 500, cost = 1_500_000 },
	{ value = 1_000, cost = 6_000_000 },
}

-- Anti-exploit: the server credits at most this many clicks per second.
Clicker.MAX_CPS = 12
Clicker.BURST = 15

-- Automatic extractors pay `income` every PAYOUT_INTERVAL seconds each.
Clicker.PAYOUT_INTERVAL = 5
Clicker.Extractors = {
	{
		id = "basic",
		name = "Basic Oil Pump",
		icon = "⛽",
		income = 100,
		cost = 15_000,
		growth = 1.15,
		max = 25,
		rank = 1,
	},
	{
		id = "advanced",
		name = "Advanced Oil Pump",
		icon = "🛢️",
		income = 500,
		cost = 90_000,
		growth = 1.15,
		max = 25,
		rank = 1,
	},
	{
		id = "industrial",
		name = "Industrial Oil Rig",
		icon = "🏗️",
		income = 5_000,
		cost = 1_500_000,
		growth = 1.16,
		max = 25,
		rank = 2,
	},
	{
		id = "mega",
		name = "Mega Oil Rig",
		icon = "🗼",
		income = 25_000,
		cost = 10_000_000,
		growth = 1.17,
		max = 25,
		rank = 3,
	},
	{
		id = "super",
		name = "Dubai Super Refinery",
		icon = "🏭",
		income = 100_000,
		cost = 60_000_000,
		growth = 1.18,
		max = 25,
		rank = 4,
	},
}
Clicker.ExtractorById = {}
for i, e in ipairs(Clicker.Extractors) do
	e.order = i
	Clicker.ExtractorById[e.id] = e
end

-- Timed money boosts (click + extractor income). Bought with cash or won
-- from achievements, daily rewards and challenges.
-- priceMinutes = price in minutes of your current click+extractor income.
Clicker.Boosts = {
	{ id = "x2", name = "2x Money", mult = 2, duration = 600, priceMinutes = 6, minPrice = 5_000, color = Color3.fromRGB(90, 220, 120) },
	{ id = "x5", name = "5x Money", mult = 5, duration = 300, priceMinutes = 14, minPrice = 25_000, color = Color3.fromRGB(80, 170, 255) },
	{ id = "x10", name = "10x Money", mult = 10, duration = 120, priceMinutes = 14, minPrice = 75_000, color = Color3.fromRGB(255, 170, 40) },
}
Clicker.BoostById = {}
for i, b in ipairs(Clicker.Boosts) do
	b.order = i
	Clicker.BoostById[b.id] = b
end
Clicker.MAX_BOOST_TIME = 3600 -- a boost can be extended up to 1 hour

-- Multiplier rules (shown to players):
--   * only ONE money boost is active at a time (the strongest wins; the
--     same boost extends its timer)
--   * VIP adds x1.5 to click & extractor income (and +10% to all income)
--   * the Double Money Rush event adds x2
--   * the total click/extractor multiplier is capped at x20
Clicker.VIP_MULT = 1.5
Clicker.VIP_INCOME_BONUS = 0.10
Clicker.EVENT_MULT = 2
Clicker.MAX_MULT = 20

-- Average clicks per second used to price boosts
Clicker.PRICE_CPS = 6

-- Optional Robux VIP pass. Leave 0 to unlock VIP through the in-game
-- Personal Security purchase only (no Robux button is shown).
Clicker.VIP_GAMEPASS_ID = 0

function Clicker.extractorCost(id: string, owned: number): number
	local e = Clicker.ExtractorById[id]
	return math.floor(e.cost * e.growth ^ owned)
end

return Clicker
