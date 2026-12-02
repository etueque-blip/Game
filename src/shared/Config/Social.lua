-- Partnerships, trading and player-founded companies.

local Social = {}

Social.PARTNER_RANK = 2
Social.MAX_PARTNERS = 3
Social.PARTNER_BONUS = 0.05 -- +5% income for each partner online in the same server

Social.TRADE_RANK = 2
Social.TRADE_TIMEOUT = 60

Social.COMPANY_RANK = 2
Social.COMPANY_FOUND_COST = 500_000
Social.COMPANY_MAX_MEMBERS = 10
Social.COMPANY_CONTRIBUTION = 0.03 -- extra 3% of members' oil sales goes to the treasury
Social.COMPANY_NAME_MIN = 3
Social.COMPANY_NAME_MAX = 24
Social.COMPANY_TAG_MIN = 2
Social.COMPANY_TAG_MAX = 4

Social.CompanyPerks = {
	{
		id = "income",
		name = "Corporate Synergy",
		desc = "+3% income for every member per level",
		per = 0.03,
		max = 10,
		baseCost = 1_000_000,
		growth = 2.6,
	},
	{
		id = "price",
		name = "Trading Desk",
		desc = "+2% oil sale price for every member per level",
		per = 0.02,
		max = 10,
		baseCost = 1_500_000,
		growth = 2.6,
	},
	{
		id = "storage",
		name = "Shared Terminals",
		desc = "+8% storage capacity for every member per level",
		per = 0.08,
		max = 10,
		baseCost = 750_000,
		growth = 2.4,
	},
}
Social.PerkById = {}
for _, p in ipairs(Social.CompanyPerks) do
	Social.PerkById[p.id] = p
end

function Social.perkCost(perkId: string, level: number): number
	local p = Social.PerkById[perkId]
	return math.floor(p.baseCost * p.growth ^ level)
end

return Social
