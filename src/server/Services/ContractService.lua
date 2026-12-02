-- Oil supply contracts (local, regional, international) delivered by the
-- player's fleet, plus weekly contracts delivered straight from storage.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Contracts = require(Shared.Config.Contracts)
local Missions = require(Shared.Config.Missions)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Util = require(Shared.Util)

local Registry = require(script.Parent.Parent.Registry)

local ContractService = {}

local rng = Random.new()

local function ps()
	return Registry.PlayerState
end

local function findActive(data, id: string)
	for i, c in ipairs(data.contracts.active) do
		if c.id == id then
			return c, i
		end
	end
	return nil, nil
end

local function hasShips(data): boolean
	if not data.portTerminal then
		return false
	end
	local _, sea = Formulas.fleetCounts(data)
	return sea > 0
end

-- Offers ----------------------------------------------------------------------
local function generateOffers(profile)
	local data = profile.data
	local mods = ps().mods(profile)
	local contracts = data.contracts
	local production = math.max(Formulas.totalProduction(data, mods), 0.5)
	local refining = Formulas.refineryRate(data, mods)
	local eligible = {}
	for _, t in ipairs(Contracts.Types) do
		if data.rank >= t.rank and (not t.requiresPort or data.portTerminal) then
			table.insert(eligible, t)
		end
	end
	local offers = {}
	for _ = 1, Contracts.OFFER_COUNT do
		local t = eligible[rng:NextInteger(1, #eligible)]
		local product = "crude"
		local rate = production
		if data.refineries > 0 and rng:NextNumber() < 0.5 then
			product = "refined"
			rate = math.max(0.5, math.min(production, refining))
		end
		local amount = Missions.nice(math.max(Contracts.MIN_AMOUNT, rate * 60 * t.minutes * rng:NextNumber(0.8, 1.25)))
		local premium = rng:NextNumber(t.premium[1], t.premium[2]) + (mods.contract or 0)
		local price = Registry.MarketService.price(product) * (1 + premium)
		contracts.seq += 1
		table.insert(offers, {
			id = tostring(contracts.seq),
			type = t.id,
			buyer = t.buyers[rng:NextInteger(1, #t.buyers)],
			product = product,
			amount = amount,
			price = math.floor(price * 100) / 100,
			premium = premium,
			deadline = t.deadline,
			value = math.floor(amount * price),
			shipsOnly = t.shipsOnly == true,
		})
	end
	contracts.offers = offers
	contracts.nextRefresh = os.time() + Contracts.REFRESH_INTERVAL
	ps().markDirty(profile)
end

local function refreshCost(profile): number
	return math.floor(math.max(Contracts.REFRESH_MIN_COST, ps().income(profile) * Contracts.REFRESH_COST_SECONDS))
end

-- Fleet integration -------------------------------------------------------------
-- Next contract job for an idle vehicle, or nil.
function ContractService.nextJob(profile, kind: string, capacity: number)
	local data = profile.data
	local best = nil
	for _, c in ipairs(data.contracts.active) do
		if not c.shipsOnly or kind == "sea" then
			local need = c.amount - c.delivered - c.inTransit
			local available = data[c.product] or 0
			if need > 0.5 and available >= 1 then
				if not best or c.expiresAt < best.expiresAt then
					best = c
				end
			end
		end
	end
	if not best then
		return nil
	end
	local need = best.amount - best.delivered - best.inTransit
	return {
		contractId = best.id,
		product = best.product,
		amount = math.min(capacity, need, data[best.product]),
		remaining = need,
	}
end

function ContractService.addInTransit(profile, id: string, amount: number)
	local c = findActive(profile.data, id)
	if c then
		c.inTransit += amount
	end
end

-- Returns paid value, or nil if the contract no longer exists.
function ContractService.deliver(profile, id: string, amount: number): number?
	local data = profile.data
	local c, index = findActive(data, id)
	if not c then
		return nil
	end
	c.inTransit = math.max(0, c.inTransit - amount)
	c.delivered += amount
	local mods = ps().mods(profile)
	local value = amount * c.price * (1 + (mods.income or 0))
	ps().addCash(profile, value, "contracts")
	if Registry.CompanyService then
		Registry.CompanyService.contribute(profile, value)
	end
	if c.delivered >= c.amount - 0.5 then
		table.remove(data.contracts.active, index)
		local bonus = c.amount * c.price * Contracts.COMPLETION_BONUS
		ps().addCash(profile, c.deposit, "deposit refunds", false)
		ps().addCash(profile, bonus, "contracts")
		ps().progress(profile, "contracts", 1)
		ps().notify(
			profile.player,
			"✅ Contract with " .. c.buyer .. " completed! Deposit returned + " .. Format.money(bonus) .. " bonus.",
			"success"
		)
	end
	return value
end

-- Tick ------------------------------------------------------------------------
local function tickProfile(profile)
	local data = profile.data
	local now = os.time()
	local active = data.contracts.active
	for i = #active, 1, -1 do
		local c = active[i]
		if now >= c.expiresAt then
			table.remove(active, i)
			ps().notify(
				profile.player,
				"❌ Contract with " .. c.buyer .. " expired. Deposit of " .. Format.money(c.deposit) .. " forfeited.",
				"warning"
			)
			ps().markDirty(profile)
		end
	end
	if now >= data.contracts.nextRefresh or #data.contracts.offers == 0 then
		generateOffers(profile)
	end
end

-- Weekly contracts ----------------------------------------------------------------
local function ensureWeekly(profile)
	local data = profile.data
	local week = Util.weekNumber(os.time())
	if data.weekly.week == week then
		return
	end
	local mods = ps().mods(profile)
	local production = math.max(Formulas.totalProduction(data, mods), 1)
	local list = {}
	for i, def in ipairs(Missions.Weekly) do
		local product = def.product
		if product == "refined" and data.refineries == 0 then
			product = "crude"
		end
		local base = Economy.BASE_CRUDE_PRICE * (product == "refined" and Economy.REFINED_RATIO or 1)
		local amount = Missions.nice(math.max(Missions.WEEKLY_MIN_AMOUNT[i], production * 3600 * def.hours))
		local price = base * (1 + def.premium)
		table.insert(list, {
			name = def.name,
			product = product,
			amount = amount,
			delivered = 0,
			price = math.floor(price * 100) / 100,
			bonus = math.floor(amount * price * def.bonus),
			done = false,
		})
	end
	data.weekly = { week = week, list = list }
	ps().markDirty(profile)
end

-- Actions -------------------------------------------------------------------------
local function registerActions()
	local Actions = Registry.Actions

	Actions.register("AcceptContract", function(_player, profile, payload)
		local id = Actions.str(payload.id, 20)
		local data = profile.data
		local contracts = data.contracts
		local offer, index = nil, nil
		for i, o in ipairs(contracts.offers) do
			if o.id == id then
				offer, index = o, i
				break
			end
		end
		if not offer then
			return false, "That offer is no longer available"
		end
		if #contracts.active >= Contracts.maxActive(data.rank) then
			return false, "You can only run " .. Contracts.maxActive(data.rank) .. " contract(s) at once"
		end
		if offer.shipsOnly and not hasShips(data) then
			return false, "International exports need a port terminal and at least one tanker ship"
		end
		local deposit = math.floor(offer.value * Contracts.DEPOSIT_RATE)
		if not ps().spend(profile, deposit, "contract deposits", false) then
			return false, "You need " .. Format.money(deposit) .. " for the refundable deposit"
		end
		table.remove(contracts.offers, index)
		table.insert(contracts.active, {
			id = offer.id,
			type = offer.type,
			buyer = offer.buyer,
			product = offer.product,
			amount = offer.amount,
			price = offer.price,
			delivered = 0,
			inTransit = 0,
			deposit = deposit,
			expiresAt = os.time() + offer.deadline,
			shipsOnly = offer.shipsOnly,
		})
		return true, "Contract signed with " .. offer.buyer .. "! Your fleet will deliver automatically."
	end)

	Actions.register("AbandonContract", function(_player, profile, payload)
		local id = Actions.str(payload.id, 20)
		local _, index = findActive(profile.data, id or "")
		if not index then
			return false, "Contract not found"
		end
		table.remove(profile.data.contracts.active, index)
		return true, "Contract cancelled. Deposit forfeited."
	end)

	Actions.register("RefreshContracts", function(_player, profile)
		local cost = refreshCost(profile)
		if not ps().spend(profile, cost, "contract brokers", false) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		generateOffers(profile)
		return true, "New contract offers received!"
	end)

	Actions.register("DeliverWeekly", function(_player, profile, payload)
		local index = Actions.int(payload.index, 1, 3)
		local data = profile.data
		ensureWeekly(profile)
		local w = index and data.weekly.list[index]
		if not w then
			return false, "Invalid weekly contract"
		end
		if w.done then
			return false, "Already completed"
		end
		local remaining = w.amount - w.delivered
		local amount = math.min(remaining, data[w.product])
		if amount < 1 then
			return false, "You have no " .. (w.product == "refined" and "refined fuel" or "crude") .. " in storage"
		end
		data[w.product] -= amount
		w.delivered += amount
		local mods = ps().mods(profile)
		local value = amount * w.price * (1 + (mods.income or 0))
		ps().addCash(profile, value, "weekly contracts")
		ps().progress(profile, "oilsold", amount)
		if w.delivered >= w.amount - 0.5 then
			w.done = true
			ps().addCash(profile, w.bonus, "weekly contracts")
			ps().progress(profile, "contracts", 1)
			ps().notifyAll("📦 " .. profile.player.DisplayName .. " completed the weekly " .. w.name .. " contract!", "event")
			return true, "Weekly contract complete! Bonus " .. Format.money(w.bonus)
		end
		return true, "Delivered " .. Format.barrels(amount) .. " for " .. Format.money(value)
	end)
end

local function snapshotHook(profile, snap)
	snap.calc.contractRefreshCost = refreshCost(profile)
	snap.calc.maxContracts = Contracts.maxActive(profile.data.rank)
	snap.calc.weekEndsAt = Util.weekEnds(profile.data.weekly.week)
	snap.calc.hasShips = hasShips(profile.data)
end

function ContractService.Start()
	registerActions()
	Registry.PlayerState.addSnapshotHook(snapshotHook)
	Registry.PlayerState.ProfileLoaded:Connect(function(_player, profile)
		for _, c in ipairs(profile.data.contracts.active) do
			c.inTransit = 0
		end
		ensureWeekly(profile)
		generateOffers(profile)
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, profile in ipairs(Registry.PlayerState.all()) do
				local ok, err = pcall(function()
					tickProfile(profile)
					ensureWeekly(profile)
				end)
				if not ok then
					warn("[ContractService] tick error:", err)
				end
			end
		end
	end)
end

return ContractService
