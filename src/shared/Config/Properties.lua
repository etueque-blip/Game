-- Luxury properties & lifestyle services.

local Properties = {}

Properties.List = {
	-- Mansions: built on your private lot on the Palm island
	{
		id = "villa",
		kind = "mansion",
		tier = 1,
		name = "Desert Rose Villa",
		price = 450_000,
		rank = 2,
		desc = "Modern two-storey villa with a pool on the Palm.",
	},
	{
		id = "hills",
		kind = "mansion",
		tier = 2,
		name = "Emirates Hills Mansion",
		price = 7_500_000,
		rank = 3,
		desc = "Glass mansion with infinity pool and helipad.",
	},
	{
		id = "palmsig",
		kind = "mansion",
		tier = 3,
		name = "Palm Signature Mansion",
		price = 150_000_000,
		rank = 4,
		desc = "Beachfront mega mansion with private marina.",
	},
	{
		id = "palace",
		kind = "mansion",
		tier = 4,
		name = "Royal Palace of Dubai",
		price = 15_000_000_000,
		rank = 6,
		desc = "Golden domes, royal gardens and a throne hall.",
	},

	-- Penthouses: a private floor in the Marina Sky Tower
	{
		id = "marinaph",
		kind = "penthouse",
		tier = 1,
		name = "Marina Penthouse",
		price = 3_500_000,
		rank = 3,
		desc = "Full-floor penthouse overlooking the Marina.",
	},
	{
		id = "skycrown",
		kind = "penthouse",
		tier = 2,
		name = "Sky Crown Penthouse",
		price = 300_000_000,
		rank = 5,
		desc = "Gold-trimmed sky palace with a glass-floor pool.",
	},

	-- Private islands in the World Islands archipelago
	{
		id = "pearlisle",
		kind = "island",
		tier = 1,
		name = "Pearl Isle",
		price = 800_000_000,
		rank = 5,
		desc = "Your own island with a beach villa and dock.",
	},
	{
		id = "archipelago",
		kind = "island",
		tier = 2,
		name = "Royal Archipelago Estate",
		price = 60_000_000_000,
		rank = 6,
		desc = "Island palace, lagoon and private airstrip.",
	},

	-- Private garages: increase how many cars you can own
	{
		id = "privgarage",
		kind = "garage",
		tier = 1,
		name = "Private Garage",
		price = 400_000,
		rank = 2,
		capacity = 8,
		desc = "Store up to 8 cars. Displays your cars at your mansion.",
	},
	{
		id = "collector",
		kind = "garage",
		tier = 2,
		name = "Collector's Garage",
		price = 25_000_000,
		rank = 4,
		capacity = 16,
		desc = "Climate-controlled showroom for 16 cars.",
	},
	{
		id = "vault",
		kind = "garage",
		tier = 3,
		name = "Royal Motor Vault",
		price = 6_000_000_000,
		rank = 6,
		capacity = 40,
		desc = "Underground vault for 40 cars.",
	},

	-- Personal security: bodyguards follow you and protect your oil field
	{
		id = "bodyguard",
		kind = "security",
		tier = 1,
		name = "Personal Bodyguard",
		price = 900_000,
		rank = 2,
		guards = 1,
		protection = 0.15,
		desc = "1 bodyguard escorts you. -15% oil theft.",
	},
	{
		id = "detail",
		kind = "security",
		tier = 2,
		name = "Security Detail",
		price = 20_000_000,
		rank = 4,
		guards = 2,
		protection = 0.30,
		desc = "2 bodyguards escort you. -30% oil theft.",
	},
	{
		id = "royalguard",
		kind = "security",
		tier = 3,
		name = "Elite Royal Guard",
		price = 3_000_000_000,
		rank = 6,
		guards = 4,
		protection = 0.50,
		desc = "4 royal guards escort you. -50% oil theft.",
	},
}

Properties.ById = {}
for i, p in ipairs(Properties.List) do
	p.order = i
	Properties.ById[p.id] = p
end

Properties.KindInfo = {
	mansion = { label = "Mansions", icon = "🏰" },
	penthouse = { label = "Penthouses", icon = "🌆" },
	island = { label = "Private Islands", icon = "🏝️" },
	garage = { label = "Private Garages", icon = "🅿️" },
	security = { label = "Personal Security", icon = "🕶️" },
}

-- Highest-tier owned item of a kind (owned = set of ids)
function Properties.best(owned: { [string]: boolean }, kind: string)
	local best = nil
	for _, p in ipairs(Properties.List) do
		if p.kind == kind and owned[p.id] then
			if not best or p.tier > best.tier then
				best = p
			end
		end
	end
	return best
end

return Properties
