-- Achievements. `check(data, calc)` decides completion on the server;
-- rewards are cash (minutes of income) and/or money boosts.

local Achievements = {}

local function activeRigs(data): number
	local n = 0
	for _, rig in ipairs(data.rigs) do
		if rig.tier > 0 and rig.reserve > 0 then
			n += 1
		end
	end
	return n
end

local function owns(data, ids)
	for _, id in ipairs(ids) do
		if data.properties[id] then
			return true
		end
	end
	return false
end

local function businessCount(data): number
	local n = 0
	for _, level in pairs(data.businesses) do
		if level > 0 then
			n += 1
		end
	end
	return n
end

Achievements.List = {
	{
		id = "first_click",
		name = "First Drop",
		icon = "💧",
		desc = "Extract oil with your first click.",
		reward = { cash = 500 },
		check = function(data)
			return (data.clicker.clicks or 0) >= 1
		end,
	},
	{
		id = "earn_1k",
		name = "First $1,000",
		icon = "💵",
		desc = "Earn your first $1,000.",
		reward = { cash = 1_000 },
		check = function(data)
			return data.stats.earned >= 1_000
		end,
	},
	{
		id = "clicks_1000",
		name = "Oil Tapper",
		icon = "👆",
		desc = "Click EXTRACT OIL 1,000 times.",
		reward = { boosts = { x2 = 1 } },
		check = function(data)
			return (data.clicker.clicks or 0) >= 1_000
		end,
	},
	{
		id = "earn_100k",
		name = "First $100,000",
		icon = "💰",
		desc = "Earn $100,000 in total.",
		reward = { boosts = { x2 = 2 } },
		check = function(data)
			return data.stats.earned >= 100_000
		end,
	},
	{
		id = "refiner",
		name = "Black Gold Refiner",
		icon = "🏭",
		desc = "Build your first refinery.",
		reward = { minutes = 5, minCash = 20_000 },
		check = function(data)
			return data.refineries > 0
		end,
	},
	{
		id = "earn_1m",
		name = "First $1 Million",
		icon = "🤑",
		desc = "Earn $1,000,000 in total.",
		reward = { boosts = { x5 = 1 } },
		check = function(data)
			return data.stats.earned >= 1_000_000
		end,
	},
	{
		id = "oil_empire",
		name = "First Oil Empire",
		icon = "🛢️",
		desc = "Run all 6 oil sites with working rigs at the same time.",
		reward = { boosts = { x10 = 1 }, minutes = 15, minCash = 250_000 },
		check = function(data)
			return activeRigs(data) >= 6
		end,
	},
	{
		id = "black_gold",
		name = "Black Gold Strike",
		icon = "🌟",
		desc = "Discover a Legendary or Mythic oil reserve.",
		reward = { boosts = { x5 = 1 } },
		check = function(data)
			for _, rig in ipairs(data.rigs) do
				if rig.rarity == "legendary" or rig.rarity == "mythic" then
					return true
				end
			end
			return false
		end,
	},
	{
		id = "palm_resident",
		name = "Palm Resident",
		icon = "🏰",
		desc = "Own a mansion on the Palm.",
		reward = { minutes = 10, minCash = 50_000 },
		check = function(data)
			return owns(data, { "villa", "hills", "palmsig", "palace" })
		end,
	},
	{
		id = "diversified",
		name = "Diversified Tycoon",
		icon = "🏢",
		desc = "Own 4 different businesses.",
		reward = { boosts = { x5 = 1 }, minutes = 10, minCash = 1_000_000 },
		check = function(data)
			return businessCount(data) >= 4
		end,
	},
	{
		id = "earn_1b",
		name = "First $1 Billion",
		icon = "💎",
		desc = "Earn $1,000,000,000 in total.",
		reward = { boosts = { x10 = 2 } },
		check = function(data)
			return data.stats.earned >= 1_000_000_000
		end,
	},
	{
		id = "supertanker",
		name = "Fleet Admiral",
		icon = "🚢",
		desc = "Own a VLCC Supertanker.",
		reward = { minutes = 20, minCash = 10_000_000 },
		check = function(data)
			return (data.fleet.vlcc or 0) > 0
		end,
	},
	{
		id = "royalty",
		name = "Crowned",
		icon = "👑",
		desc = "Become Dubai Royalty.",
		reward = { boosts = { x10 = 3 }, minutes = 60, minCash = 1_000_000_000 },
		check = function(data)
			return data.rank >= 7
		end,
	},
}

Achievements.ById = {}
for i, a in ipairs(Achievements.List) do
	a.order = i
	Achievements.ById[a.id] = a
end

return Achievements
