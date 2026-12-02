--!strict
-- Businesses generate money (or product units) over time into a physical safe.
-- Nothing is ever paid straight into the wallet: the owner must walk to the safe.
export type Business = {
	id: string,
	name: string,
	building: string, -- CityLayout building id
	district: string,
	rank: number,
	price: number,
	income: number, -- $ per minute at level 1 (product businesses: units per minute)
	capMinutes: number, -- storage = income * capMinutes at level 1
	maxLevel: number,
	illegal: boolean,
	product: boolean, -- produces Glimmer units instead of cash
	description: string,
	order: number,
}

local Businesses: { [string]: Business } = {
	shop = {
		id = "shop",
		name = "Corner Shop",
		building = "shop",
		district = "Residential",
		rank = 2,
		price = 5000,
		income = 150,
		capMinutes = 15,
		maxLevel = 5,
		illegal = false,
		product = false,
		description = "Snacks, lottery tickets and cigarettes. Honest money... mostly.",
		order = 1,
	},
	lab = {
		id = "lab",
		name = "Glimmer Lab",
		building = "lab",
		district = "Industrial",
		rank = 4,
		price = 25000,
		income = 3, -- units per minute
		capMinutes = 15,
		maxLevel = 5,
		illegal = true,
		product = true,
		description = "Brews Glimmer, a sparkling imaginary powder. Collect the crates and trade them at the Exchange or the Gilded Lounge.",
		order = 2,
	},
	nightclub = {
		id = "nightclub",
		name = "Velvet Nightclub",
		building = "nightclub",
		district = "Downtown",
		rank = 5,
		price = 75000,
		income = 900,
		capMinutes = 15,
		maxLevel = 5,
		illegal = false,
		product = false,
		description = "Neon, bass and a very profitable bar. The VIP room is where deals happen.",
		order = 3,
	},
	warehouse = {
		id = "warehouse",
		name = "Harbor Warehouse",
		building = "warehouse",
		district = "Industrial",
		rank = 6,
		price = 200000,
		income = 2000,
		capMinutes = 20,
		maxLevel = 5,
		illegal = false,
		product = false,
		description = "Import / export. Nobody asks what is inside the containers.",
		order = 4,
	},
	casino = {
		id = "casino",
		name = "Underground Casino",
		building = "casino",
		district = "Industrial",
		rank = 7,
		price = 600000,
		income = 5000,
		capMinutes = 15,
		maxLevel = 5,
		illegal = true,
		product = false,
		description = "Behind the Lucky Suds laundromat. High stakes, high profits, high risk of raids.",
		order = 5,
	},
	hotel = {
		id = "hotel",
		name = "Aurum Hotel",
		building = "hotel",
		district = "Luxury",
		rank = 9,
		price = 2500000,
		income = 16000,
		capMinutes = 20,
		maxLevel = 5,
		illegal = false,
		product = false,
		description = "Gold-trimmed luxury tower. The city's elite sleep, dine and launder here.",
		order = 6,
	},
}

-- Glimmer trading -------------------------------------------------------------
local Glimmer = {
	unitName = "Glimmer crate",
	baseCarry = 20, -- carry capacity with no lab
	carryPerLabLevel = 10,
	markets = {
		exchange = { id = "exchange", name = "Glimmer Exchange", building = "exchange", min = 110, max = 300, start = 180 },
		lounge = { id = "lounge", name = "The Gilded Lounge", building = "lounge", min = 160, max = 420, start = 260 },
	},
	buySpread = 1.18, -- buying from a market costs price * spread
	tickSeconds = 45,
	heatPerCrateCarried = 0.6,
}

return {
	List = Businesses,
	Glimmer = Glimmer,
	FAMILY_PRICE_MULT = 1.5,
}
