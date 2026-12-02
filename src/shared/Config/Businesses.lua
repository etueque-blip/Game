-- Business empire. Every business is bought once, then upgraded level by
-- level. Income = baseIncome * level * 2^(milestones reached).

local Businesses = {}

Businesses.MAX_LEVEL = 50
Businesses.UPGRADE_COST_RATIO = 1.0 -- first upgrade costs the same as the purchase price
Businesses.UPGRADE_GROWTH = 1.09
Businesses.MILESTONES = { 10, 25, 40, 50 } -- each doubles income

Businesses.List = {
	{
		id = "realestate",
		name = "Dubai Real Estate Group",
		icon = "🏘️",
		rank = 2,
		cost = 250_000,
		income = 139,
		desc = "Buy, rent and flip apartments across Dubai Marina and Downtown.",
		milestoneNames = { "Marina Apartments", "Downtown Towers", "Palm Villas Portfolio", "Citywide Landlord" },
		color = Color3.fromRGB(110, 200, 150),
	},
	{
		id = "hotels",
		name = "Luxury Hotels & Resorts",
		icon = "🏨",
		rank = 3,
		cost = 2_500_000,
		income = 694,
		desc = "Five-star hotels with sky pools, spas and royal suites.",
		milestoneNames = { "Rooftop Infinity Pool", "Royal Suites", "Seven-Star Service", "Global Resort Chain" },
		color = Color3.fromRGB(240, 200, 110),
	},
	{
		id = "malls",
		name = "Grand Shopping Malls",
		icon = "🛍️",
		rank = 3,
		cost = 15_000_000,
		income = 2_500,
		desc = "Mega malls with aquariums, ski slopes and designer boutiques.",
		milestoneNames = { "Indoor Aquarium", "Indoor Ski Slope", "Designer Avenue", "World's Largest Mall" },
		color = Color3.fromRGB(255, 140, 180),
	},
	{
		id = "construction",
		name = "Skyline Construction Co.",
		icon = "🏗️",
		rank = 4,
		cost = 80_000_000,
		income = 8_000,
		desc = "Build skyscrapers, artificial islands and desert highways.",
		milestoneNames = { "Tower Cranes Fleet", "Island Reclamation", "Supertall Division", "Megaproject Builder" },
		color = Color3.fromRGB(255, 170, 60),
	},
	{
		id = "shipping",
		name = "Gulf Shipping Lines",
		icon = "🚢",
		rank = 4,
		cost = 400_000_000,
		income = 26_667,
		desc = "Container ships and ports linking Dubai with the world.",
		milestoneNames = { "Feeder Network", "Panamax Fleet", "Mega Container Ships", "Global Port Operator" },
		color = Color3.fromRGB(90, 160, 230),
	},
	{
		id = "aviation",
		name = "Emirates Sky Aviation",
		icon = "✈️",
		rank = 5,
		cost = 3_000_000_000,
		income = 125_000,
		desc = "An airline flying luxury routes to every continent.",
		milestoneNames = { "Long-Haul Routes", "First Class Residences", "Global Hub Airport", "World's Best Airline" },
		color = Color3.fromRGB(200, 90, 90),
	},
	{
		id = "banks",
		name = "Royal Bank of Dubai",
		icon = "🏦",
		rank = 5,
		cost = 18_000_000_000,
		income = 500_000,
		desc = "Private banking, gold vaults and sovereign investment funds.",
		milestoneNames = { "Private Wealth Desk", "Gold Vaults", "Sovereign Fund", "Global Financial Center" },
		color = Color3.fromRGB(80, 200, 200),
	},
	{
		id = "luxury",
		name = "Maison Dubai Luxury Brands",
		icon = "👜",
		rank = 6,
		cost = 120_000_000_000,
		income = 2_222_222,
		desc = "Haute couture, jewellery and perfume houses worn by royalty.",
		milestoneNames = { "Haute Couture House", "Royal Jewellers", "Signature Fragrance", "Icon of Luxury" },
		color = Color3.fromRGB(210, 150, 255),
	},
}

Businesses.ById = {}
for i, b in ipairs(Businesses.List) do
	b.order = i
	Businesses.ById[b.id] = b
end

return Businesses
