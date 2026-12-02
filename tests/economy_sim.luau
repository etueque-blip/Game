--!nocheck
-- Economy pacing simulation using the game's real config & formulas.
-- A greedy player always buys the upgrade with the fastest payback and we
-- record how long each rank takes. Run:  lune run tests/economy_sim

local Runtime = require("./runtime")

local tree = Runtime.mountProject(".")
local R = Runtime.requireModule
local Economy = R(tree.shared.Config.Economy)
local Businesses = R(tree.shared.Config.Businesses)
local Ranks = R(tree.shared.Config.Ranks)
local Formulas = R(tree.shared.Formulas)
local Clicker = R(tree.shared.Config.Clicker)
local CPS = 3 -- average clicks per second while actively playing
local Format = R(tree.shared.Format)

local PRICE = Economy.BASE_CRUDE_PRICE
local AVG_RARITY = "rich" -- expected value is ~1.47x, between common and rich

-- default data (mirrors DataService)
local data = {
	cash = Economy.START_CASH,
	crude = 0,
	refined = 0,
	assetValue = 0,
	rank = 1,
	rigs = {},
	tanks = 1,
	refineries = 0,
	portTerminal = false,
	tech = { drill = 1, refining = 1, storage = 1, logistics = 1, geology = 1 },
	fleet = { hauler = 1, xl = 0, roadtrain = 0, coastal = 0, aframax = 0, vlcc = 0 },
	staff = { workers = 0, engineers = 0, security = 0, managers = 0 },
	businesses = {},
	properties = {},
	vehicles = {},
	clickLevel = 1,
	extractors = { basic = 0, advanced = 0, industrial = 0, mega = 0, super = 0 },
}
for i = 1, Economy.RIG_SLOTS do
	data.rigs[i] = { tier = 0, rarity = "", reserve = 0, reserveMax = 0, buffer = 0, pipeline = false, surveys = 0 }
end
data.rigs[1] = { tier = 1, rarity = "common", reserve = 30000, reserveMax = 30000, buffer = 0, pipeline = true, surveys = 1 }

local mods = Formulas.defaultMods()

-- The fleet is assumed to keep up with production; its capital cost is
-- charged on production upgrades instead (FLEET_COST_PER_BBL per bbl/s).
local FLEET_COST_PER_BBL = 9_000

local function incomePerSecond(d)
	local production = Formulas.totalProduction(d, mods)
	local moved = production
	local refined = math.min(moved, Formulas.refineryRate(d, mods))
	local crude = moved - refined
	local revenue = (crude * PRICE + refined * PRICE * Economy.REFINED_RATIO) * (1 - Economy.FUEL_COST_RATE)
	local costs = production * Economy.EXTRACTION_COST + refined * Economy.REFINING_COST + Formulas.salaryPerMinute(d) / 60
	local clicker = Clicker.Levels[d.clickLevel].value * CPS
	for _, e in ipairs(Clicker.Extractors) do
		clicker += d.extractors[e.id] * e.income / Clicker.PAYOUT_INTERVAL
	end
	return revenue - costs + Formulas.totalBusinessIncome(d, mods) + clicker, production
end

local function deepCopy(t)
	local out = {}
	for k, v in pairs(t) do
		out[k] = type(v) == "table" and deepCopy(v) or v
	end
	return out
end

-- Candidate purchases: { name, cost, apply(d), asset }
local function candidates(d)
	local list = {}
	local function add(name, cost, apply, asset)
		table.insert(list, { name = name, cost = cost, apply = apply, asset = asset ~= false })
	end
	for slot = 1, Economy.RIG_SLOTS do
		local rig = d.rigs[slot]
		local def = Economy.Slots[slot]
		if d.rank >= def.rank then
			if rig.tier == 0 then
				local cost = Formulas.surveyCost(slot, rig.surveys) + Economy.RigTiers[1].cost + Formulas.pipelineCost(slot)
					+ Formulas.extractionMult(d, mods) * 1.5 * FLEET_COST_PER_BBL
				add("rig@" .. slot, cost, function(x)
					local r = x.rigs[slot]
					r.tier, r.rarity, r.pipeline, r.surveys = 1, AVG_RARITY, true, r.surveys + 1
					r.reserve = Formulas.reserveSize(AVG_RARITY, 1)
				end)
			elseif rig.reserve <= 0 then
				add("resurvey@" .. slot, Formulas.surveyCost(slot, rig.surveys), function(x)
					local r = x.rigs[slot]
					r.rarity, r.surveys = AVG_RARITY, r.surveys + 1
					r.reserve = Formulas.reserveSize(AVG_RARITY, r.tier)
				end, false)
			else
				local nextTier = Economy.RigTiers[rig.tier + 1]
				if nextTier and d.rank >= nextTier.rank then
					local extra = (nextTier.rate - Economy.RigTiers[rig.tier].rate) * Formulas.extractionMult(d, mods) * 1.5 * FLEET_COST_PER_BBL
					add("tier" .. (rig.tier + 1) .. "@" .. slot, nextTier.cost + extra, function(x)
						local r = x.rigs[slot]
						r.reserve *= nextTier.rate / Economy.RigTiers[r.tier].rate
						r.tier += 1
					end)
				end
			end
		end
	end
	for _, t in ipairs(Economy.Tech) do
		local level = d.tech[t.id]
		if level < t.max and d.rank >= t.rank and t.id ~= "geology" and t.id ~= "storage" then
			add("tech:" .. t.id, Formulas.techCost(t.id, level), function(x)
				x.tech[t.id] += 1
			end)
		end
	end
	local ref = Economy.Refineries[d.refineries + 1]
	if ref and d.rank >= ref.rank then
		add("refinery", ref.cost, function(x)
			x.refineries += 1
		end)
	end
	for _, s in ipairs(Economy.Staff) do
		if s.id == "workers" or s.id == "engineers" or s.id == "managers" then
			local count = d.staff[s.id]
			if count < s.max and d.rank >= s.rank then
				add("hire:" .. s.id, Formulas.hireCost(s.id, count), function(x)
					x.staff[s.id] += 1
				end, false)
			end
		end
	end
	local nextClick = Clicker.Levels[d.clickLevel + 1]
	if nextClick then
		add("click:L" .. (d.clickLevel + 1), nextClick.cost, function(x)
			x.clickLevel += 1
		end)
	end
	for _, e in ipairs(Clicker.Extractors) do
		local owned = d.extractors[e.id]
		if owned < e.max and d.rank >= e.rank then
			add("pump:" .. e.id, Clicker.extractorCost(e.id, owned), function(x)
				x.extractors[e.id] += 1
			end)
		end
	end
	for _, b in ipairs(Businesses.List) do
		local level = d.businesses[b.id] or 0
		if d.rank >= b.rank then
			if level == 0 then
				add("buy:" .. b.id, b.cost, function(x)
					x.businesses[b.id] = 1
				end)
			elseif level < Businesses.MAX_LEVEL then
				add("up:" .. b.id, Formulas.businessUpgradeCost(b.id, level), function(x)
					x.businesses[b.id] = level + 1
				end)
			end
		end
	end
	return list
end

local t = 0
local DT = 1
local MAX_HOURS = 60
local rankTimes = { [1] = 0 }
local purchases = 0
local nextReport = 0
local best = nil
local income = 0
local lastEval = -math.huge

print(string.format("%-8s %-20s %-14s %-14s %-12s", "time", "rank", "net worth", "income/s", "production"))
while t < MAX_HOURS * 3600 do
	-- re-evaluate the best purchase every 5 simulated seconds
	if t - lastEval >= 5 then
		lastEval = t
		income = incomePerSecond(data)
		best = nil
		local bestScore = math.huge
		for _, c in ipairs(candidates(data)) do
			local trial = deepCopy(data)
			c.apply(trial)
			local gain = incomePerSecond(trial) - income
			if gain > 0 then
				-- payback time, counting time to save up
				local wait = math.max(0, c.cost - data.cash) / math.max(income, 1)
				local score = c.cost / gain + wait
				if score < bestScore then
					bestScore = score
					best = c
				end
			end
		end
	end
	if best and data.cash >= best.cost then
		data.cash -= best.cost
		if best.asset then
			data.assetValue += best.cost
		end
		best.apply(data)
		purchases += 1
		best = nil
		lastEval = -math.huge
	end
	-- earn
	local _, production = incomePerSecond(data)
	data.cash += income * DT
	for slot = 1, Economy.RIG_SLOTS do
		local rate = Formulas.rigRate(data, slot, mods)
		local rig = data.rigs[slot]
		rig.reserve = math.max(0, rig.reserve - rate * DT)
	end
	local nw = Formulas.netWorth(data)
	local rank = Ranks.forNetWorth(nw)
	if rank > data.rank then
		for r = data.rank + 1, rank do
			rankTimes[r] = t
			data.cash += (Ranks.get(r).reward and Ranks.get(r).reward.cash) or 0
			print(string.format("%-8s %-20s %-14s %-14s %-12s  <- reached after %d purchases", Format.time(t), Ranks.get(r).name, Format.money(nw), Format.money(income), Format.short(production) .. " bbl/s", purchases))
		end
		data.rank = rank
		lastEval = -math.huge
	end
	if t >= nextReport then
		nextReport += 3600 * 2
	end
	if data.rank >= Ranks.MAX then
		break
	end
	t += DT
end

print("")
print("Rank timeline (active play, greedy optimal buyer):")
for r = 2, Ranks.MAX do
	print(string.format("  %-20s %s", Ranks.get(r).name, rankTimes[r] and Format.time(rankTimes[r]) or "not reached in " .. MAX_HOURS .. "h"))
end
local bizShare = Formulas.totalBusinessIncome(data, mods) / math.max(1, income)
print("Rigs: " .. (function()
	local parts = {}
	for i, r in ipairs(data.rigs) do
		table.insert(parts, i .. ":T" .. r.tier)
	end
	return table.concat(parts, " ")
end)() .. string.format(" · drill Lv%d · refining Lv%d · refineries %d · workers %d", data.tech.drill, data.tech.refining, data.refineries, data.staff.workers))
print(string.format("Final income %s/s (%.0f%% from businesses)", Format.money(income), bizShare * 100))
