--!strict
-- Clicker upgrades. Cost of level N (0-based current level) = floor(baseCost * growth ^ N).
export type Upgrade = {
	id: string,
	name: string,
	description: string,
	icon: string,
	baseCost: number,
	growth: number,
	maxLevel: number,
	order: number,
}

local Upgrades: { [string]: Upgrade } = {
	clickValue = {
		id = "clickValue",
		name = "Money per Click",
		description = "More cash every time you hustle.",
		icon = "$",
		baseCost = 20,
		growth = 1.16,
		maxLevel = 200,
		order = 1,
	},
	clickPower = {
		id = "clickPower",
		name = "Clicking Power",
		description = "+12% click multiplier and a higher chance of a Big Score (x10).",
		icon = "⚡",
		baseCost = 250,
		growth = 1.35,
		maxLevel = 40,
		order = 2,
	},
	passive = {
		id = "passive",
		name = "Street Network",
		description = "Passive income that piles up in your Hideout Stash. Go collect it!",
		icon = "⌂",
		baseCost = 400,
		growth = 1.22,
		maxLevel = 100,
		order = 3,
	},
	xpMult = {
		id = "xpMult",
		name = "Reputation",
		description = "+10% XP from every source.",
		icon = "★",
		baseCost = 1500,
		growth = 1.5,
		maxLevel = 25,
		order = 4,
	},
}

return Upgrades
