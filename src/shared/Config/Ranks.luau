--!strict
-- Rank ladder. A rank is earned by reaching its level AND paying its promotion fee.
-- Unlocks for jobs / businesses / vehicles / contacts are defined in their own configs
-- via a `rank` field; the `perks` list here is the human readable summary shown in the UI
-- and the `privileges` table holds numeric bonuses that game systems actually read.

export type Rank = {
	id: number,
	name: string,
	level: number,
	fee: number,
	color: Color3,
	outfit: number, -- outfit tier used by AppearanceService (1..6)
	influence: number, -- base influence granted by the rank
	perks: { string },
	privileges: {
		incomeBonus: number?, -- +% business income
		fineDiscount: number?, -- -% police fines
		bribeBonus: number?, -- +chance to land bribes
		jobPayBonus: number?, -- +% job pay
	},
}

local Ranks: { Rank } = {
	{
		id = 1,
		name = "Nobody",
		level = 1,
		fee = 0,
		color = Color3.fromRGB(150, 150, 150),
		outfit = 1,
		influence = 0,
		perks = { "Hustle clicker", "Worker job" },
		privileges = {},
	},
	{
		id = 2,
		name = "Street Worker",
		level = 3,
		fee = 500,
		color = Color3.fromRGB(170, 170, 160),
		outfit = 1,
		influence = 5,
		perks = { "Delivery Driver job", "Corner Shop business", "Basic Sedan", "Traffic Officer contact" },
		privileges = { jobPayBonus = 0.05 },
	},
	{
		id = 3,
		name = "Small Criminal",
		level = 6,
		fee = 2500,
		color = Color3.fromRGB(150, 180, 150),
		outfit = 2,
		influence = 10,
		perks = { "Security Guard job", "Steal parked cars", "SUV", "Police Officer contact" },
		privileges = { jobPayBonus = 0.1 },
	},
	{
		id = 4,
		name = "Gang Member",
		level = 10,
		fee = 10000,
		color = Color3.fromRGB(120, 190, 120),
		outfit = 2,
		influence = 18,
		perks = { "Mafia Assistant job", "Glimmer Lab business", "Detective contact" },
		privileges = { jobPayBonus = 0.15 },
	},
	{
		id = 5,
		name = "Soldier",
		level = 15,
		fee = 35000,
		color = Color3.fromRGB(110, 170, 220),
		outfit = 3,
		influence = 28,
		perks = { "Velvet Nightclub business", "Create or join a Family", "Sports Sedan", "Hot Wheels missions" },
		privileges = { jobPayBonus = 0.2, incomeBonus = 0.02 },
	},
	{
		id = 6,
		name = "Enforcer",
		level = 20,
		fee = 100000,
		color = Color3.fromRGB(90, 140, 230),
		outfit = 3,
		influence = 40,
		perks = { "Harbor Warehouse business", "Lieutenant contact", "10% off police fines", "Intimidation missions" },
		privileges = { jobPayBonus = 0.25, incomeBonus = 0.04, fineDiscount = 0.1 },
	},
	{
		id = 7,
		name = "Associate",
		level = 26,
		fee = 250000,
		color = Color3.fromRGB(160, 110, 230),
		outfit = 4,
		influence = 55,
		perks = { "Underground Casino business", "Luxury SUV", "City Council Member contact" },
		privileges = { jobPayBonus = 0.3, incomeBonus = 0.06, fineDiscount = 0.15 },
	},
	{
		id = 8,
		name = "Made Man",
		level = 33,
		fee = 600000,
		color = Color3.fromRGB(190, 90, 220),
		outfit = 4,
		influence = 75,
		perks = { "Captain contact", "Police Commissioner contact", "+10% bribe success", "Big Score missions" },
		privileges = { jobPayBonus = 0.35, incomeBonus = 0.08, fineDiscount = 0.2, bribeBonus = 0.1 },
	},
	{
		id = 9,
		name = "Capo",
		level = 40,
		fee = 1500000,
		color = Color3.fromRGB(230, 120, 80),
		outfit = 5,
		influence = 100,
		perks = { "Aurum Hotel business", "Limousine", "Deputy Mayor contact" },
		privileges = { jobPayBonus = 0.4, incomeBonus = 0.1, fineDiscount = 0.25, bribeBonus = 0.12 },
	},
	{
		id = 10,
		name = "Underboss",
		level = 48,
		fee = 4000000,
		color = Color3.fromRGB(235, 90, 70),
		outfit = 5,
		influence = 130,
		perks = { "Police Chief contact", "Mayor contact", "+15% bribe success" },
		privileges = { jobPayBonus = 0.45, incomeBonus = 0.13, fineDiscount = 0.3, bribeBonus = 0.15 },
	},
	{
		id = 11,
		name = "Don",
		level = 56,
		fee = 10000000,
		color = Color3.fromRGB(240, 190, 70),
		outfit = 6,
		influence = 170,
		perks = { "Supercar", "Governor contact", "+16% business income" },
		privileges = { jobPayBonus = 0.5, incomeBonus = 0.16, fineDiscount = 0.35, bribeBonus = 0.18 },
	},
	{
		id = 12,
		name = "Godfather",
		level = 65,
		fee = 25000000,
		color = Color3.fromRGB(255, 215, 90),
		outfit = 6,
		influence = 220,
		perks = { "Minister contact", "+25% business income", "Godfather aura" },
		privileges = { jobPayBonus = 0.6, incomeBonus = 0.25, fineDiscount = 0.4, bribeBonus = 0.22 },
	},
}

return Ranks
