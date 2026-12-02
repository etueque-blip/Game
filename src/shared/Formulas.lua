-- Pure economy formulas shared by the server (authoritative) and the client
-- (for displaying costs / previews). No side effects in this module.

local Config = script.Parent.Config
local Economy = require(Config.Economy)
local Businesses = require(Config.Businesses)
local Properties = require(Config.Properties)
local Vehicles = require(Config.Vehicles)
local Ranks = require(Config.Ranks)

local Formulas = {}

-- Default modifier set. The server fills these from events, partners and
-- company perks; the client receives them inside the state snapshot.
function Formulas.defaultMods()
	return {
		production = 0, -- additive extraction bonus (events)
		productionMult = 1, -- multiplicative (sandstorm)
		oilPrice = 0, -- additive sale price bonus
		business = 0, -- additive business income bonus
		contract = 0, -- additive contract premium bonus
		income = 0, -- additive bonus on all revenue (partners, company)
		storage = 0, -- additive storage bonus (company)
		discount = {}, -- category -> fraction
		missionMult = 1,
		discovery = false, -- next surveys guaranteed Rich+
		unpaid = false, -- staff unpaid -> reduced efficiency
	}
end

local function staffEff(mods)
	return (mods and mods.unpaid) and Economy.UNPAID_STAFF_EFFICIENCY or 1
end

function Formulas.salaryScale(rank: number): number
	return Economy.SALARY_RANK_SCALE[math.clamp(rank, 1, #Economy.SALARY_RANK_SCALE)]
end

-- Tech ----------------------------------------------------------------------
function Formulas.techLevel(data, id: string): number
	return (data.tech and data.tech[id]) or 1
end

-- cost to go from `level` to `level + 1`
function Formulas.techCost(id: string, level: number): number
	local t = Economy.Tech[Economy.TechIndex[id]]
	return math.floor(t.baseCost * t.growth ^ (level - 1))
end

function Formulas.drillMult(level: number): number
	return 1 + Economy.DRILL_BONUS_PER_LEVEL * (level - 1)
end

function Formulas.logisticsMult(level: number): number
	return 1 / (1 + Economy.LOGISTICS_BONUS_PER_LEVEL * (level - 1))
end

-- Rigs ----------------------------------------------------------------------
function Formulas.extractionMult(data, mods): number
	mods = mods or Formulas.defaultMods()
	local eff = staffEff(mods)
	local staff = data.staff or {}
	local m = Formulas.drillMult(Formulas.techLevel(data, "drill"))
	m *= 1 + 0.03 * (staff.workers or 0) * eff + 0.02 * (staff.engineers or 0) * eff
	m *= 1 + (mods.production or 0)
	m *= mods.productionMult or 1
	return m
end

-- Base (unmodified) rate of a rig tier
function Formulas.tierRate(tier: number): number
	local t = Economy.RigTiers[tier]
	return t and t.rate or 0
end

-- Current bbl/s of a slot (0 if nothing is extracting)
function Formulas.rigRate(data, slot: number, mods, now: number?): number
	local rig = data.rigs and data.rigs[slot]
	if not rig or (rig.tier or 0) < 1 or not rig.rarity or rig.rarity == "" or (rig.reserve or 0) <= 0 then
		return 0
	end
	if now and (rig.brokenUntil or 0) > now then
		return 0
	end
	local rarity = Economy.Rarities[Economy.RarityIndex[rig.rarity] or 1]
	local rate = Formulas.tierRate(rig.tier) * rarity.mult * Formulas.extractionMult(data, mods)
	if now and (rig.gusherUntil or 0) > now then
		rate *= Economy.Incidents.gusherMult
	end
	return rate
end

function Formulas.rigBuffer(rig): number
	local t = Economy.RigTiers[rig.tier or 0]
	return t and t.buffer or 0
end

function Formulas.totalProduction(data, mods, now: number?): number
	local total = 0
	for slot = 1, Economy.RIG_SLOTS do
		total += Formulas.rigRate(data, slot, mods, now)
	end
	return total
end

function Formulas.surveyCost(slot: number, surveysOnSlot: number): number
	local s = Economy.Slots[slot]
	return math.floor(s.survey * (1 + Economy.SURVEY_REPEAT_GROWTH * (surveysOnSlot or 0)))
end

function Formulas.pipelineCost(slot: number): number
	return Economy.Slots[slot].pipeline
end

-- Reserve size for a newly discovered deposit
function Formulas.reserveSize(rarityId: string, rigTier: number): number
	local rarity = Economy.Rarities[Economy.RarityIndex[rarityId] or 1]
	return math.floor(rarity.size * math.max(1, Formulas.tierRate(math.max(rigTier, 1))))
end

-- Weighted rarity table for a geology level
function Formulas.rarityWeights(geologyLevel: number, discoveryEvent: boolean?)
	local luck = 1 + Economy.GEOLOGY_LUCK_PER_LEVEL * (geologyLevel - 1)
	local weights = {}
	for i, r in ipairs(Economy.Rarities) do
		local w = r.weight * luck ^ (i - 1)
		if discoveryEvent and i == 1 then
			w = 0
		end
		weights[i] = w
	end
	return weights
end

-- Storage / refining / fleet ---------------------------------------------
function Formulas.tankCapacity(data): number
	return Economy.TANK_BASE_CAPACITY * Economy.TANK_CAPACITY_GROWTH ^ (Formulas.techLevel(data, "storage") - 1)
end

function Formulas.storageCapacity(data, mods): number
	mods = mods or Formulas.defaultMods()
	return math.floor((data.tanks or 1) * Formulas.tankCapacity(data) * (1 + (mods.storage or 0)))
end

-- price of the next tank
function Formulas.tankCost(currentTanks: number): number
	return math.floor(Economy.TANK_BASE_COST * Economy.TANK_COST_GROWTH ^ (currentTanks - 1))
end

function Formulas.refineryRatePer(data, mods): number
	local eff = staffEff(mods)
	local eng = (data.staff and data.staff.engineers) or 0
	return Economy.REFINERY_BASE_RATE
		* Economy.REFINERY_RATE_GROWTH ^ (Formulas.techLevel(data, "refining") - 1)
		* (1 + 0.08 * eng * eff)
end

function Formulas.refineryRate(data, mods): number
	return (data.refineries or 0) * Formulas.refineryRatePer(data, mods)
end

function Formulas.tripTime(fleetId: string, data): number
	local f = Economy.Fleet[Economy.FleetIndex[fleetId]]
	return f.trip * Formulas.logisticsMult(Formulas.techLevel(data, "logistics"))
end

function Formulas.fleetCounts(data)
	local land, sea = 0, 0
	for _, f in ipairs(Economy.Fleet) do
		local n = (data.fleet and data.fleet[f.id]) or 0
		if f.kind == "land" then
			land += n
		else
			sea += n
		end
	end
	return land, sea
end

-- Max bbl/s the fleet can move (ships only count with a port terminal)
function Formulas.fleetThroughput(data): number
	local total = 0
	for _, f in ipairs(Economy.Fleet) do
		local n = (data.fleet and data.fleet[f.id]) or 0
		if n > 0 and (f.kind == "land" or data.portTerminal) then
			total += n * f.capacity / Formulas.tripTime(f.id, data)
		end
	end
	return total
end

-- Staff ---------------------------------------------------------------------
function Formulas.hireCost(role: string, count: number): number
	local s = Economy.Staff[Economy.StaffIndex[role]]
	return math.floor(s.hireCost * s.hireGrowth ^ count)
end

function Formulas.salaryPerMinute(data): number
	local total = 0
	local scale = Formulas.salaryScale(data.rank or 1)
	for _, s in ipairs(Economy.Staff) do
		total += ((data.staff and data.staff[s.id]) or 0) * s.salary * scale
	end
	return total
end

-- Businesses ----------------------------------------------------------------
function Formulas.businessMilestones(level: number): number
	local n = 0
	for _, m in ipairs(Businesses.MILESTONES) do
		if level >= m then
			n += 1
		end
	end
	return n
end

function Formulas.businessBaseIncome(id: string, level: number): number
	if level <= 0 then
		return 0
	end
	local b = Businesses.ById[id]
	return b.income * level * 2 ^ Formulas.businessMilestones(level)
end

function Formulas.businessMult(data, mods): number
	mods = mods or Formulas.defaultMods()
	local managers = (data.staff and data.staff.managers) or 0
	return (1 + (mods.business or 0) + 0.04 * managers * staffEff(mods)) * (1 + (mods.income or 0))
end

function Formulas.businessIncome(data, id: string, mods): number
	local level = (data.businesses and data.businesses[id]) or 0
	return Formulas.businessBaseIncome(id, level) * Formulas.businessMult(data, mods)
end

function Formulas.totalBusinessIncome(data, mods): number
	local total = 0
	for _, b in ipairs(Businesses.List) do
		total += Formulas.businessIncome(data, b.id, mods)
	end
	return total
end

-- cost to upgrade from level to level+1
function Formulas.businessUpgradeCost(id: string, level: number): number
	local b = Businesses.ById[id]
	return math.floor(b.cost * Businesses.UPGRADE_COST_RATIO * Businesses.UPGRADE_GROWTH ^ (level - 1))
end

-- Market --------------------------------------------------------------------
function Formulas.saleMult(mods): number
	mods = mods or Formulas.defaultMods()
	return (1 + (mods.oilPrice or 0)) * (1 + (mods.income or 0))
end

-- Net worth & rank ---------------------------------------------------------
function Formulas.netWorth(data): number
	local inventory = (data.crude or 0) * Economy.BASE_CRUDE_PRICE
		+ (data.refined or 0) * Economy.BASE_CRUDE_PRICE * Economy.REFINED_RATIO
	return math.floor((data.cash or 0) + (data.assetValue or 0) + inventory)
end

function Formulas.rankFor(netWorth: number): number
	return Ranks.forNetWorth(netWorth)
end

-- Income estimate ($/s) used for scaling rewards and offline earnings.
function Formulas.incomeEstimate(data, mods, crudePrice: number?): number
	mods = mods or Formulas.defaultMods()
	local price = crudePrice or Economy.BASE_CRUDE_PRICE
	local production = Formulas.totalProduction(data, mods)
	local moved = math.min(production, Formulas.fleetThroughput(data))
	local refined = math.min(moved, Formulas.refineryRate(data, mods))
	local crude = moved - refined
	local oil = (crude * price + refined * price * Economy.REFINED_RATIO) * Formulas.saleMult(mods)
	return oil + Formulas.totalBusinessIncome(data, mods)
end

-- Offline ---------------------------------------------------------------------
function Formulas.offlineCapSeconds(data): number
	local managers = (data.staff and data.staff.managers) or 0
	return (Economy.OFFLINE_BASE_HOURS + Economy.OFFLINE_HOURS_PER_MANAGER * managers) * 3600
end

function Formulas.offlineEfficiency(data): number
	local managers = (data.staff and data.staff.managers) or 0
	return math.min(0.95, Economy.OFFLINE_BASE_EFFICIENCY + Economy.OFFLINE_EFFICIENCY_PER_MANAGER * managers)
end

-- Lifestyle -------------------------------------------------------------------
function Formulas.garageCapacity(data): number
	local best = Properties.best(data.properties or {}, "garage")
	return best and best.capacity or Vehicles.BASE_GARAGE_CAPACITY
end

function Formulas.ownedCarCount(data): number
	local n = 0
	for id, owned in pairs(data.vehicles or {}) do
		local v = Vehicles.ById[id]
		if owned and v and v.class == "car" then
			n += 1
		end
	end
	return n
end

function Formulas.theftReduction(data): number
	local security = (data.staff and data.staff.security) or 0
	local best = Properties.best(data.properties or {}, "security")
	local protection = best and best.protection or 0
	return math.min(0.9, 0.06 * security + protection)
end

-- Price after seasonal discounts. category: car/heli/jet/yacht/property
function Formulas.discountedPrice(price: number, category: string, mods): number
	local d = (mods and mods.discount and mods.discount[category]) or 0
	return math.floor(price * (1 - d))
end

function Formulas.itemCategory(kind: string): string
	if kind == "car" or kind == "heli" or kind == "jet" or kind == "yacht" then
		return kind
	end
	return "property"
end

return Formulas
