-- Oil Empire panel: oil fields, facilities, fleet, technology and staff.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Ranks = require(Shared.Config.Ranks)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)

local function rankName(i: number): string
	return Ranks.get(i).name
end

-- Oil fields ------------------------------------------------------------------------------
local function buildFields(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 4, 0)
	local cards = {}
	for slot = 1, Economy.RIG_SLOTS do
		cards[slot] = Kit.item(scroll, {
			order = slot,
			icon = "🛢️",
			title = "Site " .. slot,
			button = "...",
			button2 = "...",
			height = 100,
			onClick = function()
				local c = cards[slot]
				if c.action then
					State.act(c.action, { slot = slot })
				end
			end,
			onClick2 = function()
				local c = cards[slot]
				if c.action2 then
					State.act(c.action2, c.payload2 or { slot = slot })
				end
			end,
		})
	end
	Kit.text(scroll, "💡 Walk to a rig and press E to collect its oil, or build a pipeline to send it to storage automatically. Trucks sell your stored oil automatically (toggle in Market).", 13, Theme.muted, Theme.font, {
		LayoutOrder = 20,
		Size = UDim2.new(1, 0, 0, 40),
	})

	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		local now = State.now()
		local active, reserves = 0, 0
		for slot = 1, Economy.RIG_SLOTS do
			local rig = data.rigs[slot]
			local c = cards[slot]
			local def = Economy.Slots[slot]
			local rate = calc.rigs[slot] and calc.rigs[slot].rate or 0
			if rate > 0 then
				active += 1
			end
			reserves += rig.reserve
			local surveyingUntil = calc.surveying and calc.surveying[tostring(slot)]
			local broken = (rig.brokenUntil or 0) > now
			local leaking = (rig.leakUntil or 0) > now
			c.action, c.action2, c.payload2 = nil, nil, nil
			c.button2.Visible = true
			if data.rank < def.rank then
				c.icon.Text = "🔒"
				c.title.Text = "Site " .. slot .. " - Locked"
				c.desc.Text = "Unlocks at " .. rankName(def.rank) .. " rank."
				c.info.Text = ""
				Kit.setButton(c.button, "Locked", false)
				c.button2.Visible = false
			elseif surveyingUntil then
				c.icon.Text = "📡"
				c.title.Text = "Site " .. slot .. " - Surveying..."
				c.desc.Text = "Seismic crews are mapping the reserve underground."
				c.info.Text = "Results in " .. Format.time(surveyingUntil - State.serverClock())
				Kit.setButton(c.button, "Scanning...", false)
				c.button2.Visible = false
			elseif rig.rarity == "" then
				c.icon.Text = "🚩"
				c.title.Text = "Site " .. slot .. " - Unexplored"
				c.desc.Text = "Run a seismic survey to discover what lies beneath. Rare fields produce far more oil!"
				local cost = Formulas.surveyCost(slot, rig.surveys)
				c.info.Text = "Survey cost " .. Format.money(cost)
				c.action = "SurveySlot"
				Kit.setButton(c.button, "Survey " .. Format.money(cost), data.cash >= cost)
				c.button2.Visible = false
			else
				local rarity = Economy.Rarities[Economy.RarityIndex[rig.rarity] or 1]
				c.title.TextColor3 = rarity.color
				local tier = Economy.RigTiers[rig.tier]
				if rig.tier == 0 then
					c.icon.Text = "💧"
					c.title.Text = "Site " .. slot .. " - " .. rarity.name
					c.desc.Text = string.format("%s of oil waiting (x%.1f output). Build a rig to start extracting.", Format.barrels(rig.reserve), rarity.mult)
					c.info.Text = "Starter Pumpjack " .. Format.money(Economy.RigTiers[1].cost)
					c.action = "BuildRig"
					Kit.setButton(c.button, "Build Rig " .. Format.money(Economy.RigTiers[1].cost), data.cash >= Economy.RigTiers[1].cost)
					c.action2 = "SurveySlot"
					Kit.setButton(c.button2, "Re-survey " .. Format.money(Formulas.surveyCost(slot, rig.surveys)), true, Theme.cardHover)
				else
					c.icon.Text = broken and "⚠️" or (leaking and "💧" or "🛢️")
					c.title.Text = string.format("Site %d - %s", slot, tier.name)
					local status
					if broken then
						status = "BROKEN DOWN - repairs in " .. Format.time(rig.brokenUntil - now)
					elseif leaking then
						status = "PIPELINE LEAK - repairs in " .. Format.time(rig.leakUntil - now)
					elseif rig.reserve <= 0 then
						status = "Reserve depleted - survey again"
					elseif (rig.gusherUntil or 0) > now then
						status = "🔥 GUSHER! 3x output"
					else
						status = Format.short(rate) .. " bbl/s"
					end
					c.desc.Text = string.format(
						"%s · %s · reserve %s / %s\nBuffer %s / %s%s",
						rarity.name,
						status,
						Format.short(rig.reserve),
						Format.short(rig.reserveMax),
						Format.short(rig.buffer),
						Format.short(calc.rigs[slot].bufferCap),
						rig.pipeline and " · 🔗 pipeline" or " · walk here to collect"
					)
					local nextTier = Economy.RigTiers[rig.tier + 1]
					if nextTier then
						c.info.Text = "Next: " .. nextTier.name .. " (" .. nextTier.rate .. " base bbl/s)"
						if data.rank < nextTier.rank then
							Kit.setButton(c.button, "Upgrade: " .. rankName(nextTier.rank), false)
						else
							c.action = "UpgradeRig"
							Kit.setButton(c.button, "Upgrade " .. Format.money(nextTier.cost), data.cash >= nextTier.cost)
						end
					else
						c.info.Text = "Maximum rig tier"
						Kit.setButton(c.button, "Max Tier", false)
					end
					if broken or leaking then
						local cost = math.max(1000, math.floor(tier.cost * 0.05))
						c.action2 = "RepairRig"
						c.payload2 = { slot = slot, remote = true }
						Kit.setButton(c.button2, "Emergency repair " .. Format.money(cost), data.cash >= cost, Theme.red)
					elseif rig.reserve <= 0 then
						c.action2 = "SurveySlot"
						Kit.setButton(c.button2, "Survey " .. Format.money(Formulas.surveyCost(slot, rig.surveys)), true, Theme.blue)
					elseif not rig.pipeline then
						local cost = Formulas.pipelineCost(slot)
						c.action2 = "BuildPipeline"
						Kit.setButton(c.button2, "Pipeline " .. Format.money(cost), data.cash >= cost, Theme.blue)
					else
						c.action2 = "SurveySlot"
						Kit.setButton(c.button2, "Re-survey " .. Format.money(Formulas.surveyCost(slot, rig.surveys)), true, Theme.cardHover)
					end
				end
			end
			if rig.rarity == "" or data.rank < def.rank or surveyingUntil then
				c.title.TextColor3 = Theme.text
			end
		end
		stats[1].caption.Text = "PRODUCTION"
		stats[1].value.Text = Format.short(calc.production) .. " bbl/s"
		stats[2].caption.Text = "ACTIVE RIGS"
		stats[2].value.Text = active .. " / " .. Economy.RIG_SLOTS
		stats[3].caption.Text = "RESERVES"
		stats[3].value.Text = Format.barrels(reserves)
		stats[4].caption.Text = "DRILL TECH"
		stats[4].value.Text = "Lv " .. Formulas.techLevel(data, "drill")
	end
end

-- Facilities -----------------------------------------------------------------------------------
local function buildFacilities(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)
	local tanks = Kit.item(scroll, {
		order = 1,
		icon = "🛢️",
		title = "Storage Tanks",
		button = "Build Tank",
		onClick = function()
			State.act("BuyTank")
		end,
	})
	local refinery = Kit.item(scroll, {
		order = 2,
		icon = "🏭",
		title = "Oil Refineries",
		button = "Build Refinery",
		onClick = function()
			State.act("BuyRefinery")
		end,
	})
	local port = Kit.item(scroll, {
		order = 3,
		icon = "⚓",
		title = "Port Terminal (Jebel Port)",
		button = "Buy Terminal",
		onClick = function()
			State.act("BuyPortTerminal")
		end,
	})
	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		stats[1].caption.Text = "STORAGE CAPACITY"
		stats[1].value.Text = Format.barrels(calc.capacity)
		stats[2].caption.Text = "REFINING"
		stats[2].value.Text = Format.short(calc.refineryRate) .. " bbl/s"
		stats[3].caption.Text = "REFINED VALUE"
		stats[3].value.Text = "x" .. Economy.REFINED_RATIO .. " crude"

		tanks.desc.Text = string.format("%d / %d tanks · %s each. Pipelines and collections fill your tanks.", data.tanks, Economy.MAX_TANKS, Format.barrels(Formulas.tankCapacity(data)))
		if data.tanks >= Economy.MAX_TANKS then
			tanks.info.Text = "Tank yard full - upgrade Storage Technology for bigger tanks"
			Kit.setButton(tanks.button, "Yard Full", false)
		else
			local cost = Formulas.tankCost(data.tanks)
			tanks.info.Text = "Next tank: " .. Format.money(cost)
			Kit.setButton(tanks.button, "Build " .. Format.money(cost), data.cash >= cost)
		end

		local nextRef = Economy.Refineries[data.refineries + 1]
		refinery.desc.Text = string.format("%d / %d refineries · each turns %s crude/s into fuel worth %sx more.", data.refineries, #Economy.Refineries, Format.short(Formulas.refineryRatePer(data, calc.mods)), Economy.REFINED_RATIO)
		if not nextRef then
			refinery.info.Text = "All refineries built - upgrade Refining Technology"
			Kit.setButton(refinery.button, "Complete", false)
		elseif data.rank < nextRef.rank then
			refinery.info.Text = "Next refinery unlocks at " .. rankName(nextRef.rank)
			Kit.setButton(refinery.button, "Locked", false)
		else
			refinery.info.Text = "Next refinery: " .. Format.money(nextRef.cost)
			Kit.setButton(refinery.button, "Build " .. Format.money(nextRef.cost), data.cash >= nextRef.cost)
		end

		port.desc.Text = "A berth at Jebel Port. Unlocks sea tankers and international export contracts."
		if data.portTerminal then
			port.info.Text = "✅ Owned"
			Kit.setButton(port.button, "Owned", false)
		elseif data.rank < Economy.PORT_TERMINAL.rank then
			port.info.Text = "Unlocks at " .. rankName(Economy.PORT_TERMINAL.rank)
			Kit.setButton(port.button, "Locked", false)
		else
			port.info.Text = Format.money(Economy.PORT_TERMINAL.cost)
			Kit.setButton(port.button, "Buy " .. Format.money(Economy.PORT_TERMINAL.cost), data.cash >= Economy.PORT_TERMINAL.cost)
		end
	end
end

-- Fleet -------------------------------------------------------------------------------------------
local function buildFleet(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)
	local cards = {}
	for i, f in ipairs(Economy.Fleet) do
		cards[f.id] = Kit.item(scroll, {
			order = i,
			icon = f.kind == "land" and "🚚" or "🚢",
			title = f.name,
			button = "Buy",
			onClick = function()
				State.act("BuyFleet", { id = f.id })
			end,
		})
	end
	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		local land, sea = Formulas.fleetCounts(data)
		stats[1].caption.Text = "THROUGHPUT"
		stats[1].value.Text = Format.short(calc.fleetThroughput) .. " bbl/s"
		stats[2].caption.Text = "TRUCKS"
		stats[2].value.Text = land .. " / " .. Economy.MAX_LAND_VEHICLES
		stats[3].caption.Text = "TANKER SHIPS"
		stats[3].value.Text = sea .. " / " .. Economy.MAX_SHIPS
		for _, f in ipairs(Economy.Fleet) do
			local c = cards[f.id]
			local owned = data.fleet[f.id] or 0
			local status = calc.fleet and calc.fleet[f.id]
			local trip = Formulas.tripTime(f.id, data)
			c.desc.Text = string.format("Carries %s per trip · %s round trip · %s/s each", Format.barrels(f.capacity), Format.time(trip), Format.short(f.capacity / trip))
			local busy = status and status.busy or 0
			c.info.Text = string.format("Owned %d · on the road %d%s", owned, busy, (status and status.cargo > 0) and (" · carrying " .. Format.barrels(status.cargo)) or "")
			if data.rank < f.rank then
				Kit.setButton(c.button, "Rank: " .. rankName(f.rank), false)
			elseif f.kind == "sea" and not data.portTerminal then
				Kit.setButton(c.button, "Needs Port", false)
			elseif (f.kind == "land" and land >= Economy.MAX_LAND_VEHICLES) or (f.kind == "sea" and sea >= Economy.MAX_SHIPS) then
				Kit.setButton(c.button, "Depot Full", false)
			else
				Kit.setButton(c.button, "Buy " .. Format.money(f.cost), data.cash >= f.cost)
			end
		end
	end
end

-- Technology -----------------------------------------------------------------------------------
local TECH_ICONS = { drill = "⛏️", refining = "🏭", storage = "🛢️", logistics = "🚚", geology = "🔎" }

local function techEffect(id: string, level: number): string
	if id == "drill" then
		return string.format("x%.2f extraction", Formulas.drillMult(level))
	elseif id == "refining" then
		return string.format("%s bbl/s per refinery", Format.short(Economy.REFINERY_BASE_RATE * Economy.REFINERY_RATE_GROWTH ^ (level - 1)))
	elseif id == "storage" then
		return Format.barrels(Economy.TANK_BASE_CAPACITY * Economy.TANK_CAPACITY_GROWTH ^ (level - 1)) .. " per tank"
	elseif id == "logistics" then
		return string.format("trips x%.2f faster", 1 / Formulas.logisticsMult(level))
	else
		local w = Formulas.rarityWeights(level)
		local total = 0
		for _, v in ipairs(w) do
			total += v
		end
		return string.format("Rare+ odds %.1f%%", (w[3] + w[4] + w[5]) / total * 100)
	end
end

local function buildTech(container)
	local scroll = Kit.scroll(container)
	local cards = {}
	for i, t in ipairs(Economy.Tech) do
		cards[t.id] = Kit.item(scroll, {
			order = i,
			icon = TECH_ICONS[t.id],
			title = t.name,
			desc = t.desc,
			button = "Upgrade",
			onClick = function()
				State.act("UpgradeTech", { id = t.id })
			end,
		})
	end
	return function()
		local data = State.data
		if not data then
			return
		end
		for _, t in ipairs(Economy.Tech) do
			local c = cards[t.id]
			local level = Formulas.techLevel(data, t.id)
			c.title.Text = string.format("%s  ·  Lv %d/%d", t.name, level, t.max)
			if level >= t.max then
				c.info.Text = "MAX · " .. techEffect(t.id, level)
				Kit.setButton(c.button, "Maxed", false)
			elseif data.rank < t.rank then
				c.info.Text = techEffect(t.id, level)
				Kit.setButton(c.button, "Rank: " .. rankName(t.rank), false)
			else
				local cost = Formulas.techCost(t.id, level)
				c.info.Text = techEffect(t.id, level) .. "  →  " .. techEffect(t.id, level + 1)
				Kit.setButton(c.button, Format.money(cost), data.cash >= cost)
			end
		end
	end
end

-- Staff ------------------------------------------------------------------------------------------
local function buildStaff(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)
	local cards = {}
	for i, s in ipairs(Economy.Staff) do
		cards[s.id] = Kit.item(scroll, {
			order = i,
			icon = s.icon,
			title = s.name,
			desc = s.effect,
			button = "Hire",
			button2 = "Dismiss",
			onClick = function()
				State.act("Hire", { role = s.id })
			end,
			onClick2 = function()
				State.act("Fire", { role = s.id })
			end,
		})
	end
	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		stats[1].caption.Text = "SALARIES"
		stats[1].value.Text = Format.money(calc.salary) .. "/min"
		stats[2].caption.Text = "PAYROLL"
		stats[2].value.Text = calc.unpaid and "⚠️ UNPAID" or "✅ Paid"
		stats[2].value.TextColor3 = calc.unpaid and Theme.red or Theme.green
		stats[3].caption.Text = "OFFLINE EARNINGS"
		stats[3].value.Text = string.format("%dh @ %d%%", math.floor(calc.offlineCap / 3600), math.floor(calc.offlineEff * 100))
		local scale = Formulas.salaryScale(data.rank)
		for _, s in ipairs(Economy.Staff) do
			local c = cards[s.id]
			local count = data.staff[s.id] or 0
			c.title.Text = string.format("%s  ·  %d/%d", s.name, count, s.max)
			c.info.Text = "Salary " .. Format.money(s.salary * scale) .. "/min each"
			if count >= s.max then
				Kit.setButton(c.button, "Team Full", false)
			elseif data.rank < s.rank then
				Kit.setButton(c.button, "Rank: " .. rankName(s.rank), false)
			else
				local cost = Formulas.hireCost(s.id, count)
				Kit.setButton(c.button, "Hire " .. Format.money(cost), data.cash >= cost)
			end
			Kit.setButton(c.button2, nil, count > 0)
		end
	end
end

return {
	id = "oil",
	title = "Oil Empire",
	icon = "🛢️",
	tabs = {
		{ id = "fields", label = "Oil Fields", build = buildFields },
		{ id = "facilities", label = "Facilities", build = buildFacilities },
		{ id = "fleet", label = "Fleet", build = buildFleet },
		{ id = "tech", label = "Technology", build = buildTech },
		{ id = "staff", label = "Staff", build = buildStaff },
	},
}
