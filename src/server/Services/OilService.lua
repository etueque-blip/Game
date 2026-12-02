-- The oil business: surveying, extraction, pipelines, storage, refining,
-- fleet transport & sales, staff payroll and field incidents.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)

local Registry = require(script.Parent.Parent.Registry)

local OilService = {}

local EffectEvent = Remotes.event("Effect")
local rng = Random.new()

local TICK = 1
local COLLECT_RANGE = 45

-- Helpers -----------------------------------------------------------------------
local function ps()
	return Registry.PlayerState
end

local function freeStorage(profile): number
	local data = profile.data
	local cap = Formulas.storageCapacity(data, ps().mods(profile))
	return math.max(0, cap - data.crude - data.refined)
end

local function nearRig(player: Player, profile, slot: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local pos = Registry.PlotService.rigPosition(profile, slot)
	if not pos then
		return false
	end
	return (root.Position - pos).Magnitude <= COLLECT_RANGE
end

local function upgraded(profile)
	ps().progress(profile, "upgrades", 1)
end

-- Fleet runtime -----------------------------------------------------------------
local function ensureFleet(profile)
	local data = profile.data
	local rt = profile.rt
	local parts = {}
	for _, f in ipairs(Economy.Fleet) do
		table.insert(parts, tostring(data.fleet[f.id] or 0))
	end
	local sig = table.concat(parts, ",") .. (data.portTerminal and "P" or "")
	if rt.fleet and rt.fleet.sig == sig then
		return rt.fleet
	end
	local old = rt.fleet and rt.fleet.list or {}
	local list = {}
	-- biggest vehicles first so they get first pick of large loads
	for i = #Economy.Fleet, 1, -1 do
		local f = Economy.Fleet[i]
		for n = 1, data.fleet[f.id] or 0 do
			local existing = nil
			for _, v in ipairs(old) do
				if v.id == f.id and v.n == n then
					existing = v
					break
				end
			end
			table.insert(list, existing or {
				id = f.id,
				n = n,
				kind = f.kind,
				capacity = f.capacity,
				busyUntil = 0,
				deliverAt = 0,
				cargo = nil,
			})
		end
	end
	rt.fleet = { sig = sig, list = list }
	return rt.fleet
end

local function sellCargo(profile, product: string, amount: number, viaFleet: boolean)
	local mods = ps().mods(profile)
	local price = Registry.MarketService.price(product) * Formulas.saleMult(mods)
	local gross = amount * price
	ps().addCash(profile, gross, product == "refined" and "refined sales" or "crude sales")
	if viaFleet then
		ps().charge(profile, gross * Economy.FUEL_COST_RATE, "fleet fuel & crew")
	end
	ps().progress(profile, "oilsold", amount)
	if Registry.CompanyService then
		Registry.CompanyService.contribute(profile, gross)
	end
	return gross
end

local function deliverCargo(profile, v)
	local cargo = v.cargo
	v.cargo = nil
	if not cargo then
		return
	end
	if cargo.contractId then
		local value = Registry.ContractService.deliver(profile, cargo.contractId, cargo.amount)
		if value then
			ps().charge(profile, value * Economy.FUEL_COST_RATE, "fleet fuel & crew")
			ps().progress(profile, "oilsold", cargo.amount)
			EffectEvent:FireClient(profile.player, "cash", { amount = value, label = "Contract delivery" })
			return
		end
	end
	local gross = sellCargo(profile, cargo.product, cargo.amount, true)
	EffectEvent:FireClient(profile.player, "cash", {
		amount = gross,
		label = (cargo.product == "refined" and "Refined fuel" or "Crude") .. " sold",
	})
end

local function chooseJob(profile, v)
	local data = profile.data
	local minLoad = math.min(v.capacity, 25)
	local job = Registry.ContractService.nextJob(profile, v.kind, v.capacity)
	if job and job.amount >= math.min(minLoad, job.remaining) then
		return job
	end
	if data.autoSell.refined and data.refined >= 1 then
		return { product = "refined", amount = math.min(v.capacity, data.refined) }
	end
	if data.autoSell.crude and data.crude >= 1 then
		return { product = "crude", amount = math.min(v.capacity, data.crude) }
	end
	return nil
end

local function dispatchFleet(profile, now: number)
	local data = profile.data
	local fleet = ensureFleet(profile)
	local launchedLand = 0
	for _, v in ipairs(fleet.list) do
		if v.cargo and now >= v.deliverAt then
			deliverCargo(profile, v)
		end
		local usable = v.kind == "land" or data.portTerminal
		if usable and not v.cargo and now >= v.busyUntil then
			local job = chooseJob(profile, v)
			if job and job.amount > 0 then
				local amount = math.floor(math.min(job.amount, data[job.product]) * 100) / 100
				if amount > 0 then
					data[job.product] -= amount
					local trip = Formulas.tripTime(v.id, data)
					v.cargo = { product = job.product, amount = amount, contractId = job.contractId }
					v.deliverAt = now + trip / 2
					v.busyUntil = now + trip
					if job.contractId then
						Registry.ContractService.addInTransit(profile, job.contractId, amount)
					end
					if v.kind == "land" and launchedLand < 2 then
						launchedLand += 1
						Registry.PlotService.sendTruck(profile, v.id, trip)
					end
				end
			end
		end
	end
end

-- Incidents ---------------------------------------------------------------------
local function scheduleIncident(profile)
	local r = Economy.Incidents.interval
	profile.rt.nextIncident = os.time() + rng:NextInteger(r[1], r[2])
end

local function rollIncident(profile, now: number)
	local data = profile.data
	local mods = ps().mods(profile)
	local active, piped = {}, {}
	for slot = 1, Economy.RIG_SLOTS do
		if Formulas.rigRate(data, slot, mods, now) > 0 then
			table.insert(active, slot)
			if data.rigs[slot].pipeline then
				table.insert(piped, slot)
			end
		end
	end
	local options, weights = {}, {}
	local function option(name, weight, cond)
		if cond then
			table.insert(options, name)
			table.insert(weights, weight)
		end
	end
	option("breakdown", 30, #active > 0)
	option("leak", 25, #piped > 0)
	option("theft", 25, data.crude > 150)
	option("gusher", 20, #active > 0)
	if #options == 0 then
		return
	end
	local kind = options[Util.weightedIndex(weights, rng)]
	local engineers = data.staff.engineers
	local player = profile.player
	if kind == "breakdown" then
		local slot = active[rng:NextInteger(1, #active)]
		if rng:NextNumber() < math.min(0.7, engineers * 0.06) then
			ps().notify(player, "🧑‍🔧 Your engineers prevented a breakdown at Site " .. slot .. ".", "success")
			return
		end
		local duration = math.max(20, Economy.Incidents.breakdownRepair * (1 - 0.05 * engineers))
		data.rigs[slot].brokenUntil = now + duration
		ps().notify(
			player,
			"⚠️ Equipment breakdown at Site " .. slot .. "! Repair it at the rig or wait " .. Format.time(duration) .. ".",
			"warning"
		)
	elseif kind == "leak" then
		local slot = piped[rng:NextInteger(1, #piped)]
		if rng:NextNumber() < math.min(0.7, engineers * 0.06) then
			ps().notify(player, "🧑‍🔧 Your engineers sealed a pipeline crack at Site " .. slot .. " in time.", "success")
			return
		end
		local rig = data.rigs[slot]
		local lost = rig.buffer * 0.3
		rig.buffer -= lost
		local duration = math.max(15, Economy.Incidents.leakRepair * (1 - 0.05 * engineers))
		rig.leakUntil = now + duration
		ps().notify(
			player,
			"💧 Pipeline leak at Site " .. slot .. "! Lost " .. Format.barrels(lost) .. ". Repair it or wait " .. Format.time(duration) .. ".",
			"warning"
		)
	elseif kind == "theft" then
		local reduction = Formulas.theftReduction(data)
		if rng:NextNumber() < reduction then
			ps().notify(player, "💂 Your security stopped oil thieves at your storage tanks!", "success")
			return
		end
		local r = Economy.Incidents.theftLoss
		local lost = data.crude * rng:NextNumber(r[1], r[2]) * (1 - reduction)
		data.crude -= lost
		ps().notify(
			player,
			"🚨 Thieves siphoned " .. Format.barrels(lost) .. " of crude! Hire security or bodyguards to protect your oil.",
			"warning"
		)
	elseif kind == "gusher" then
		local slot = active[rng:NextInteger(1, #active)]
		data.rigs[slot].gusherUntil = now + Economy.Incidents.gusherDuration
		ps().notify(player, "🛢️ GUSHER! Site " .. slot .. " is producing 3x oil for 60 seconds!", "success")
	end
	ps().markDirty(profile)
end

-- Payroll ---------------------------------------------------------------------
local function payroll(profile)
	local data = profile.data
	local salary = Formulas.salaryPerMinute(data) * (Economy.PAYROLL_INTERVAL / 60)
	if salary <= 0 then
		profile.rt.unpaid = false
		return
	end
	local wasUnpaid = profile.rt.unpaid
	if data.cash >= salary then
		ps().spend(profile, salary, "salaries", false)
		profile.rt.unpaid = false
		if wasUnpaid then
			ps().notify(profile.player, "✅ Salaries paid. Your staff are back to full efficiency.", "success")
		end
	else
		ps().charge(profile, salary, "salaries")
		profile.rt.unpaid = true
		if not wasUnpaid then
			ps().notify(profile.player, "❌ Not enough cash for salaries! Staff efficiency halved until paid.", "warning")
		end
	end
	ps().invalidateMods(profile)
end

-- Main tick -------------------------------------------------------------------
local function tickProfile(profile, dt: number)
	local data = profile.data
	local rt = profile.rt
	local now = os.time()
	local mods = ps().mods(profile)
	local free = freeStorage(profile)

	-- extraction & pipelines
	local extracted = 0
	for slot = 1, Economy.RIG_SLOTS do
		local rig = data.rigs[slot]
		local rate = Formulas.rigRate(data, slot, mods, now)
		if rate > 0 then
			local cap = Formulas.rigBuffer(rig)
			local amount = math.min(rate * dt, rig.reserve, math.max(0, cap - rig.buffer))
			if amount > 0 then
				rig.reserve -= amount
				rig.buffer += amount
				extracted += amount
				if rig.reserve <= 0.01 then
					rig.reserve = 0
					ps().notify(
						profile.player,
						"🏜️ The reserve at Site " .. slot .. " is depleted. Survey the site again to find new oil!",
						"warning"
					)
				end
			end
		end
		if rig.pipeline and rig.buffer > 0 and (rig.leakUntil or 0) <= now and free > 0 then
			local moved = math.min(rig.buffer, free)
			rig.buffer -= moved
			data.crude += moved
			free -= moved
		end
	end
	if extracted > 0 then
		ps().charge(profile, extracted * Economy.EXTRACTION_COST, "rig operations")
		ps().progress(profile, "extracted", extracted)
	end

	-- refining
	if data.refineries > 0 and data.crude > 0 then
		local amount = math.min(Formulas.refineryRate(data, mods) * dt, data.crude)
		if amount > 0 then
			data.crude -= amount
			data.refined += amount
			ps().charge(profile, amount * Economy.REFINING_COST, "refinery operations")
			ps().progress(profile, "refined", amount)
		end
	end

	-- transport & sales
	dispatchFleet(profile, workspace:GetServerTimeNow())

	-- incidents
	if not rt.nextIncident then
		scheduleIncident(profile)
	elseif now >= rt.nextIncident then
		scheduleIncident(profile)
		rollIncident(profile, now)
	end

	-- payroll
	rt.payrollAt = rt.payrollAt or (os.clock() + Economy.PAYROLL_INTERVAL)
	if os.clock() >= rt.payrollAt then
		rt.payrollAt = os.clock() + Economy.PAYROLL_INTERVAL
		payroll(profile)
	end

	ps().markDirty(profile)
end

-- Pay out cargo still in transit when a player leaves
function OilService.settle(profile)
	local fleet = profile.rt.fleet
	if not fleet then
		return
	end
	for _, v in ipairs(fleet.list) do
		if v.cargo then
			deliverCargo(profile, v)
		end
	end
end

-- Surveying ---------------------------------------------------------------------
local function resolveSurvey(profile, slot: number)
	local data = profile.data
	local rt = profile.rt
	rt.surveying[slot] = nil
	if profile.released then
		return
	end
	local rig = data.rigs[slot]
	local weights = Formulas.rarityWeights(data.tech.geology, Registry.MarketService.discoveryActive())
	local index = Util.weightedIndex(weights, rng)
	local rarity = Economy.Rarities[index]
	local size = Formulas.reserveSize(rarity.id, rig.tier)
	rig.rarity = rarity.id
	rig.reserve = size
	rig.reserveMax = size
	rig.surveys += 1
	rig.brokenUntil = 0
	ps().progress(profile, "surveys", 1)
	ps().notify(
		profile.player,
		string.format("🔎 Site %d: %s discovered! %s of oil (x%.1f output).", slot, rarity.name, Format.barrels(size), rarity.mult),
		index >= 3 and "success" or "info"
	)
	EffectEvent:FireClient(profile.player, "discovery", { slot = slot, rarity = rarity.id })
	if index >= 4 then
		ps().notifyAll(
			"🌟 " .. profile.player.DisplayName .. " struck " .. rarity.name .. " (" .. Format.barrels(size) .. ")!",
			"rare"
		)
		if Registry.SocialService then
			Registry.SocialService.crossServerAnnounce(profile.player.DisplayName .. " struck " .. rarity.name .. "!")
		end
	end
	Registry.PlotService.refresh(profile)
	ps().flush(profile)
end

-- Actions -----------------------------------------------------------------------
local function slotArg(payload): number?
	return Registry.Actions.int(payload.slot, 1, Economy.RIG_SLOTS)
end

local function registerActions()
	local Actions = Registry.Actions

	Actions.register("SurveySlot", function(_player, profile, payload)
		local slot = slotArg(payload)
		if not slot then
			return false, "Invalid site"
		end
		local data = profile.data
		local def = Economy.Slots[slot]
		if data.rank < def.rank then
			return false, "Reach rank " .. def.rank .. " to unlock this site"
		end
		profile.rt.surveying = profile.rt.surveying or {}
		if profile.rt.surveying[slot] then
			return false, "Survey already in progress"
		end
		local rig = data.rigs[slot]
		local cost = Formulas.surveyCost(slot, rig.surveys)
		if not ps().spend(profile, cost, "surveys", false) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		local finish = workspace:GetServerTimeNow() + Economy.SURVEY_TIME
		profile.rt.surveying[slot] = finish
		Registry.PlotService.surveyEffect(profile, slot, Economy.SURVEY_TIME)
		task.delay(Economy.SURVEY_TIME, resolveSurvey, profile, slot)
		upgraded(profile)
		return true, "Seismic survey started at Site " .. slot .. "..."
	end)

	Actions.register("BuildRig", function(_player, profile, payload)
		local slot = slotArg(payload)
		if not slot then
			return false, "Invalid site"
		end
		local data = profile.data
		local rig = data.rigs[slot]
		if rig.tier >= 1 then
			return false, "A rig is already built here"
		end
		if rig.rarity == "" then
			return false, "Survey this site first"
		end
		if data.rank < Economy.Slots[slot].rank then
			return false, "Site locked"
		end
		local cost = Economy.RigTiers[1].cost
		if not ps().spend(profile, cost, "rigs", true) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		rig.tier = 1
		upgraded(profile)
		Registry.PlotService.refresh(profile)
		return true, Economy.RigTiers[1].name .. " built at Site " .. slot .. "!"
	end)

	Actions.register("UpgradeRig", function(_player, profile, payload)
		local slot = slotArg(payload)
		if not slot then
			return false, "Invalid site"
		end
		local data = profile.data
		local rig = data.rigs[slot]
		if rig.tier < 1 then
			return false, "Build a rig first"
		end
		local nextTier = Economy.RigTiers[rig.tier + 1]
		if not nextTier then
			return false, "Rig is fully upgraded"
		end
		if data.rank < nextTier.rank then
			return false, "Requires rank " .. nextTier.rank
		end
		if not ps().spend(profile, nextTier.cost, "rigs", true) then
			return false, "Not enough cash (" .. Format.money(nextTier.cost) .. ")"
		end
		-- deeper drilling reaches more of the reserve
		local ratio = nextTier.rate / Economy.RigTiers[rig.tier].rate
		rig.reserve *= ratio
		rig.reserveMax *= ratio
		rig.tier += 1
		upgraded(profile)
		Registry.PlotService.refresh(profile)
		return true, "Site " .. slot .. " upgraded to " .. nextTier.name .. "!"
	end)

	Actions.register("BuildPipeline", function(_player, profile, payload)
		local slot = slotArg(payload)
		if not slot then
			return false, "Invalid site"
		end
		local rig = profile.data.rigs[slot]
		if rig.tier < 1 then
			return false, "Build a rig first"
		end
		if rig.pipeline then
			return false, "Pipeline already connected"
		end
		local cost = Formulas.pipelineCost(slot)
		if not ps().spend(profile, cost, "pipelines", true) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		rig.pipeline = true
		upgraded(profile)
		Registry.PlotService.refresh(profile)
		return true, "Pipeline connected! Site " .. slot .. " now flows into storage automatically."
	end)

	Actions.register("CollectRig", function(player, profile, payload)
		local slot = slotArg(payload)
		if not slot then
			return false, "Invalid site"
		end
		if not nearRig(player, profile, slot) then
			return false, "Walk to the rig to collect its oil (or build a pipeline)"
		end
		local rig = profile.data.rigs[slot]
		if rig.buffer < 1 then
			return false, "No oil waiting at this rig yet"
		end
		local free = freeStorage(profile)
		if free < 1 then
			return false, "Storage full! Buy tanks, upgrade storage or sell oil."
		end
		local moved = math.min(rig.buffer, free)
		rig.buffer -= moved
		profile.data.crude += moved
		ps().progress(profile, "collect", 1)
		return true, "Collected " .. Format.barrels(moved) .. " into storage"
	end)

	Actions.register("RepairRig", function(player, profile, payload)
		local slot = slotArg(payload)
		if not slot then
			return false, "Invalid site"
		end
		local data = profile.data
		local rig = data.rigs[slot]
		local now = os.time()
		if (rig.brokenUntil or 0) <= now and (rig.leakUntil or 0) <= now then
			return false, "Nothing to repair here"
		end
		if payload.remote == true then
			local tier = Economy.RigTiers[math.max(1, rig.tier)]
			local cost = math.max(1_000, math.floor(tier.cost * 0.05))
			if not ps().spend(profile, cost, "repairs", false) then
				return false, "Not enough cash for an emergency crew (" .. Format.money(cost) .. ")"
			end
		elseif not nearRig(player, profile, slot) then
			return false, "Walk to the rig to repair it for free"
		end
		rig.brokenUntil = 0
		rig.leakUntil = 0
		ps().progress(profile, "collect", 1)
		Registry.PlotService.refresh(profile)
		return true, "Site " .. slot .. " repaired!"
	end)

	Actions.register("BuyTank", function(_player, profile)
		local data = profile.data
		if data.tanks >= Economy.MAX_TANKS then
			return false, "Tank yard is full"
		end
		local cost = Formulas.tankCost(data.tanks)
		if not ps().spend(profile, cost, "storage", true) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		data.tanks += 1
		upgraded(profile)
		Registry.PlotService.refresh(profile)
		return true, "Storage tank #" .. data.tanks .. " built!"
	end)

	Actions.register("BuyRefinery", function(_player, profile)
		local data = profile.data
		local def = Economy.Refineries[data.refineries + 1]
		if not def then
			return false, "Maximum refineries built"
		end
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		if not ps().spend(profile, def.cost, "refineries", true) then
			return false, "Not enough cash (" .. Format.money(def.cost) .. ")"
		end
		data.refineries += 1
		upgraded(profile)
		Registry.PlotService.refresh(profile)
		return true, "Refinery #" .. data.refineries .. " is online! Crude is now refined automatically."
	end)

	Actions.register("BuyPortTerminal", function(_player, profile)
		local data = profile.data
		if data.portTerminal then
			return false, "You already own a port terminal"
		end
		if data.rank < Economy.PORT_TERMINAL.rank then
			return false, "Requires rank " .. Economy.PORT_TERMINAL.rank
		end
		if not ps().spend(profile, Economy.PORT_TERMINAL.cost, "port terminal", true) then
			return false, "Not enough cash (" .. Format.money(Economy.PORT_TERMINAL.cost) .. ")"
		end
		data.portTerminal = true
		upgraded(profile)
		Registry.PlotService.refresh(profile)
		return true, "Port terminal acquired! Buy tankers and accept international contracts."
	end)

	Actions.register("UpgradeTech", function(_player, profile, payload)
		local id = Actions.str(payload.id, 20)
		local index = id and Economy.TechIndex[id]
		if not index then
			return false, "Invalid technology"
		end
		local def = Economy.Tech[index]
		local data = profile.data
		local level = data.tech[id] or 1
		if level >= def.max then
			return false, "Already at max level"
		end
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		local cost = Formulas.techCost(id, level)
		if not ps().spend(profile, cost, "technology", true) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		data.tech[id] = level + 1
		upgraded(profile)
		return true, def.name .. " upgraded to level " .. (level + 1)
	end)

	Actions.register("BuyFleet", function(_player, profile, payload)
		local id = Actions.str(payload.id, 20)
		local index = id and Economy.FleetIndex[id]
		if not index then
			return false, "Invalid vehicle"
		end
		local def = Economy.Fleet[index]
		local data = profile.data
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		local land, sea = Formulas.fleetCounts(data)
		if def.kind == "sea" then
			if not data.portTerminal then
				return false, "Buy a port terminal first"
			end
			if sea >= Economy.MAX_SHIPS then
				return false, "Your port berths are full (" .. Economy.MAX_SHIPS .. " ships)"
			end
		elseif land >= Economy.MAX_LAND_VEHICLES then
			return false, "Your truck depot is full (" .. Economy.MAX_LAND_VEHICLES .. " trucks)"
		end
		if not ps().spend(profile, def.cost, "fleet", true) then
			return false, "Not enough cash (" .. Format.money(def.cost) .. ")"
		end
		data.fleet[id] = (data.fleet[id] or 0) + 1
		upgraded(profile)
		return true, def.name .. " added to your fleet!"
	end)

	Actions.register("SetAutoSell", function(_player, profile, payload)
		local product = payload.product
		if product ~= "crude" and product ~= "refined" then
			return false, "Invalid product"
		end
		profile.data.autoSell[product] = payload.value == true
		return true
	end)

	Actions.register("SellNow", function(_player, profile, payload)
		local product = payload.product
		if product ~= "crude" and product ~= "refined" then
			return false, "Invalid product"
		end
		local fraction = Actions.num(payload.fraction, 0.01, 1) or 1
		local data = profile.data
		local amount = data[product] * fraction
		if amount < 1 then
			return false, "Nothing to sell"
		end
		data[product] -= amount
		local mods = ps().mods(profile)
		local gross = amount * Registry.MarketService.price(product) * Formulas.saleMult(mods)
		local fee = gross * Economy.INSTANT_SELL_FEE
		ps().addCash(profile, gross, product == "refined" and "refined sales" or "crude sales")
		ps().charge(profile, fee, "broker fees")
		ps().progress(profile, "oilsold", amount)
		if Registry.CompanyService then
			Registry.CompanyService.contribute(profile, gross)
		end
		return true, "Sold " .. Format.barrels(amount) .. " for " .. Format.money(gross - fee) .. " (after 20% broker fee)"
	end)

	Actions.register("Hire", function(_player, profile, payload)
		local role = Actions.str(payload.role, 20)
		local index = role and Economy.StaffIndex[role]
		if not index then
			return false, "Invalid role"
		end
		local def = Economy.Staff[index]
		local data = profile.data
		local count = data.staff[role] or 0
		if count >= def.max then
			return false, "Maximum " .. def.name .. " hired"
		end
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		local cost = Formulas.hireCost(role, count)
		if not ps().spend(profile, cost, "hiring", false) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		data.staff[role] = count + 1
		upgraded(profile)
		Registry.PlotService.refresh(profile)
		return true, "Hired a new member of your " .. def.name .. " team!"
	end)

	Actions.register("Fire", function(_player, profile, payload)
		local role = Actions.str(payload.role, 20)
		if not role or not Economy.StaffIndex[role] then
			return false, "Invalid role"
		end
		local data = profile.data
		if (data.staff[role] or 0) <= 0 then
			return false, "Nobody to dismiss"
		end
		data.staff[role] -= 1
		Registry.PlotService.refresh(profile)
		return true, "Staff member dismissed"
	end)
end

-- Snapshot ----------------------------------------------------------------------
local function snapshotHook(profile, snap)
	local fleet = ensureFleet(profile)
	local status = {}
	for _, v in ipairs(fleet.list) do
		local s = status[v.id]
		if not s then
			s = { total = 0, busy = 0, cargo = 0 }
			status[v.id] = s
		end
		s.total += 1
		if v.cargo or v.busyUntil > workspace:GetServerTimeNow() then
			s.busy += 1
		end
		if v.cargo then
			s.cargo += v.cargo.amount
		end
	end
	snap.calc.fleet = status
	local surveying = {}
	for slot, finish in pairs(profile.rt.surveying or {}) do
		surveying[tostring(slot)] = finish
	end
	snap.calc.surveying = surveying
	snap.calc.serverNow = workspace:GetServerTimeNow()
end

function OilService.Start()
	registerActions()
	Registry.PlayerState.addSnapshotHook(snapshotHook)
	Registry.PlayerState.ProfileLoaded:Connect(function(_player, profile)
		profile.rt.surveying = {}
		scheduleIncident(profile)
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(TICK)
			local now = os.clock()
			local dt = math.min(5, now - last)
			last = now
			for _, profile in ipairs(Registry.PlayerState.all()) do
				local ok, err = pcall(tickProfile, profile, dt)
				if not ok then
					warn("[OilService] tick error:", err)
				end
			end
		end
	end)
end

return OilService
