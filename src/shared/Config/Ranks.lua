-- Rank ladder. A player's rank is the highest rank whose net worth threshold
-- they have ever reached (ranks never go down).

local Ranks = {}

Ranks.List = {
	{
		index = 1,
		name = "Oil Worker",
		netWorth = 0,
		color = Color3.fromRGB(200, 190, 170),
		icon = "⛏️",
		reward = { cash = 0 },
		perks = { "Starter Pumpjack on a Common reserve", "Survey sites 1-3", "Storage tanks, refinery & trucks" },
	},
	{
		index = 2,
		name = "Oil Company Owner",
		netWorth = 150_000,
		color = Color3.fromRGB(120, 210, 140),
		icon = "🛢️",
		reward = { cash = 30_000, paints = { "pearl" } },
		perks = {
			"Survey site 4 & Derrick Rig",
			"Security & managers",
			"Real Estate business",
			"Partnerships, trading & companies",
			"Pearl White paint",
		},
	},
	{
		index = 3,
		name = "Millionaire",
		netWorth = 1_000_000,
		color = Color3.fromRGB(90, 180, 255),
		icon = "💵",
		reward = { cash = 200_000, paints = { "gold" } },
		perks = {
			"Survey site 5 & Rotary Rig",
			"Port terminal & tankers",
			"International contracts",
			"Hotels & malls",
			"Yachts, helicopters & penthouses",
			"Host car meets",
			"Gold paint",
		},
	},
	{
		index = 4,
		name = "Business Tycoon",
		netWorth = 20_000_000,
		color = Color3.fromRGB(190, 120, 255),
		icon = "🏙️",
		reward = { cash = 3_000_000, paints = { "chrome" } },
		perks = {
			"Survey site 6 & Mega Rig",
			"Construction & shipping",
			"Private jets & mega mansions",
			"Host yacht parties",
			"3 active contracts",
			"Chrome paint",
		},
	},
	{
		index = 5,
		name = "Billionaire",
		netWorth = 1_000_000_000,
		color = Color3.fromRGB(255, 200, 60),
		icon = "💎",
		reward = { cash = 60_000_000, paints = { "diamond" } },
		perks = {
			"Sovereign Super Rig & VLCC supertankers",
			"Aviation & banking",
			"Private islands & hypercars",
			"Diamond paint",
		},
	},
	{
		index = 6,
		name = "Sheikh",
		netWorth = 25_000_000_000,
		color = Color3.fromRGB(255, 170, 40),
		icon = "🦅",
		reward = { cash = 1_500_000_000, paints = { "royalgold" }, vehicles = { "goldfalcon" } },
		perks = {
			"Luxury brand empire",
			"Royal Palace & Royal Archipelago",
			"Golden Falcon Sheikh Edition (free)",
			"Elite Royal Guard",
			"Royal Gold paint",
		},
	},
	{
		index = 7,
		name = "Dubai Royalty",
		netWorth = 250_000_000_000,
		color = Color3.fromRGB(255, 90, 120),
		icon = "👑",
		reward = {
			cash = 15_000_000_000,
			paints = { "royalcrown" },
			vehicles = { "royallimo", "royaljet", "royalpearl" },
		},
		perks = {
			"Royal Majesty Limousine (free)",
			"Royal Sky Palace jet (free)",
			"Royal Pearl Gigayacht (free)",
			"Crown title & Royal Crown paint",
		},
	},
}

Ranks.MAX = #Ranks.List

function Ranks.get(index: number)
	return Ranks.List[math.clamp(index, 1, Ranks.MAX)]
end

-- Highest rank index reachable with a given net worth
function Ranks.forNetWorth(netWorth: number): number
	local result = 1
	for i, rank in ipairs(Ranks.List) do
		if netWorth >= rank.netWorth then
			result = i
		end
	end
	return result
end

return Ranks
