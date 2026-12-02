-- Oil supply contracts. Offers are generated per player and scaled to their
-- production. Accepted contracts are delivered by the player's fleet.

local Contracts = {}

Contracts.OFFER_COUNT = 4
Contracts.REFRESH_INTERVAL = 480 -- seconds until offers rotate
Contracts.REFRESH_COST_SECONDS = 45 -- manual refresh costs this many seconds of income
Contracts.REFRESH_MIN_COST = 2_000
Contracts.DEPOSIT_RATE = 0.10 -- refundable deposit when accepting
Contracts.COMPLETION_BONUS = 0.10 -- extra % of contract value paid on completion
Contracts.MIN_AMOUNT = 150

function Contracts.maxActive(rank: number): number
	if rank >= 4 then
		return 3
	elseif rank >= 2 then
		return 2
	end
	return 1
end

Contracts.Types = {
	{
		id = "local",
		name = "Local Supply",
		rank = 1,
		minutes = 3,
		deadline = 600,
		premium = { 0.15, 0.30 },
		buyers = { "Dubai Municipality", "Emirates Transit", "Desert Power Co.", "Jebel Ali Industries", "Creek Taxi Fleet" },
	},
	{
		id = "regional",
		name = "Gulf Regional",
		rank = 2,
		minutes = 6,
		deadline = 900,
		premium = { 0.25, 0.45 },
		buyers = { "Riyadh Petrochem", "Doha Energy", "Muscat Refining", "Kuwait Fuel Board", "Manama Power" },
	},
	{
		id = "international",
		name = "International Export",
		rank = 3,
		minutes = 12,
		deadline = 1500,
		premium = { 0.45, 0.80 },
		shipsOnly = true,
		requiresPort = true,
		buyers = {
			"Tokyo Energy Corp",
			"Rotterdam Fuel Exchange",
			"Shanghai Industrial",
			"Mumbai Power Grid",
			"Singapore Bunkering",
			"Seoul Petro",
		},
	},
}
Contracts.TypeById = {}
for _, t in ipairs(Contracts.Types) do
	Contracts.TypeById[t.id] = t
end

return Contracts
