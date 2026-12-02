-- Daily login rewards, daily business missions and weekly oil contracts.

local Missions = {}

-- 7-day login streak. Cash = max(minCash, minutes of current income).
Missions.DailyRewards = {
	{ day = 1, minutes = 5, minCash = 5_000, label = "Cash" },
	{ day = 2, minutes = 8, minCash = 8_000, label = "Cash" },
	{ day = 3, minutes = 10, minCash = 12_000, crudeMinutes = 10, boosts = { x2 = 1 }, label = "Cash + Crude + 2x" },
	{ day = 4, minutes = 15, minCash = 20_000, label = "Cash" },
	{ day = 5, minutes = 20, minCash = 30_000, crudeMinutes = 20, boosts = { x5 = 1 }, label = "Cash + Crude + 5x" },
	{ day = 6, minutes = 30, minCash = 45_000, label = "Big Cash" },
	{ day = 7, minutes = 45, minCash = 100_000, crate = true, boosts = { x10 = 1 }, label = "Royal Crate + 10x" },
}

-- Nice rounding for mission targets
local function nice(n: number): number
	if n <= 10 then
		return math.max(1, math.floor(n + 0.5))
	end
	local magnitude = 10 ^ math.floor(math.log10(n))
	local step = magnitude / 2
	return math.max(step, math.floor(n / step + 0.5) * step)
end
Missions.nice = nice

-- ctx = { income = $/s, production = bbl/s, rank = n, hasRefinery = bool }
Missions.Templates = {
	{
		id = "sell",
		stat = "oilsold",
		text = "Sell %s barrels of oil",
		reward = 6,
		target = function(ctx)
			return nice(math.max(150, ctx.production * 420))
		end,
	},
	{
		id = "refine",
		stat = "refined",
		text = "Refine %s barrels of crude",
		reward = 6,
		requires = function(ctx)
			return ctx.hasRefinery
		end,
		target = function(ctx)
			return nice(math.max(100, ctx.refining * 300))
		end,
	},
	{
		id = "earn",
		stat = "earned",
		text = "Earn %s",
		money = true,
		reward = 5,
		target = function(ctx)
			return nice(math.max(20_000, ctx.income * 600))
		end,
	},
	{
		id = "bizincome",
		stat = "bizincome",
		text = "Earn %s from your businesses",
		money = true,
		reward = 6,
		requires = function(ctx)
			return ctx.businessIncome > 0
		end,
		target = function(ctx)
			return nice(math.max(10_000, ctx.businessIncome * 480))
		end,
	},
	{
		id = "contracts",
		stat = "contracts",
		text = "Complete %s oil contracts",
		reward = 8,
		target = function(ctx)
			return ctx.rank >= 3 and 3 or 2
		end,
	},
	{
		id = "clicks",
		stat = "clicks",
		text = "Click EXTRACT OIL %s times",
		reward = 4,
		target = function(ctx)
			return ctx.rank >= 4 and 500 or 300
		end,
	},
	{
		id = "surveys",
		stat = "surveys",
		text = "Survey %s oil sites",
		reward = 4,
		target = function(_ctx)
			return 2
		end,
	},
	{
		id = "upgrades",
		stat = "upgrades",
		text = "Make %s purchases or upgrades",
		reward = 5,
		target = function(ctx)
			return ctx.rank >= 4 and 15 or 8
		end,
	},
	{
		id = "distance",
		stat = "distance",
		text = "Travel %s studs in your vehicles",
		reward = 4,
		target = function(_ctx)
			return 15_000
		end,
	},
	{
		id = "collect",
		stat = "collect",
		text = "Collect oil from rigs or repair incidents %s times",
		reward = 3,
		target = function(_ctx)
			return 5
		end,
	},
	{
		id = "social",
		stat = "social",
		text = "Attend %s car meet or yacht party",
		reward = 8,
		requires = function(ctx)
			return ctx.playersOnline > 1
		end,
		target = function(_ctx)
			return 1
		end,
	},
}
Missions.ById = {}
for _, m in ipairs(Missions.Templates) do
	Missions.ById[m.id] = m
end
Missions.DAILY_COUNT = 3
Missions.ALL_COMPLETE_BONUS_MINUTES = 10

-- Weekly oil contracts. amount = production * 3600 * hours
Missions.Weekly = {
	{ name = "Gulf Power Grid", product = "crude", hours = 0.5, premium = 0.6, bonus = 0.25 },
	{ name = "Tokyo Energy Alliance", product = "refined", hours = 1.2, premium = 0.8, bonus = 0.4 },
	{ name = "European Strategic Reserve", product = "crude", hours = 2.5, premium = 1.0, bonus = 0.6 },
}
Missions.WEEKLY_MIN_AMOUNT = { 2_000, 4_000, 10_000 }

return Missions
