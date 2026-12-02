-- EXTRACT OIL click-to-earn system (server-authoritative): rate-limited
-- clicks, click upgrades, automatic extractors, money boosts, VIP and
-- achievements.

local MarketplaceService = game:GetService("MarketplaceService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Clicker = require(Shared.Config.Clicker)
local Achievements = require(Shared.Config.Achievements)
local Properties = require(Shared.Config.Properties)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local Registry = require(script.Parent.Parent.Registry)

local ClickerService = {}

local EffectEvent = Remotes.event("Effect")

local function ps()
	return Registry.PlayerState
end

-- VIP & multipliers ------------------------------------------------------------------
function ClickerService.isVip(profile): boolean
	if profile.rt.vipPass then
		return true
	end
	return Properties.best(profile.data.properties, "security") ~= nil
end

function ClickerService.activeBoost(profile)
	local active = profile.data.clicker.active
	if active.id ~= "" and active.endsAt > os.time() then
		return Clicker.BoostById[active.id]
	end
	return nil
end

-- Returns total multiplier for click & extractor income and its parts
function ClickerService.multiplier(profile)
	local boost = ClickerService.activeBoost(profile)
	local boostMult = boost and boost.mult or 1
	local vip = ClickerService.isVip(profile)
	local event = Registry.EventService and Registry.EventService.moneyRushActive() or false
	local total = boostMult * (vip and Clicker.VIP_MULT or 1) * (event and Clicker.EVENT_MULT or 1)
	return math.min(total, Clicker.MAX_MULT), boostMult, vip, event
end

function ClickerService.applyMods(profile, mods)
	if ClickerService.isVip(profile) then
		mods.income += Clicker.VIP_INCOME_BONUS
	end
end

function ClickerService.clickValue(profile): number
	local level = Clicker.Levels[profile.data.clicker.level] or Clicker.Levels[1]
	return level.value * (ClickerService.multiplier(profile))
end

-- base extractor income per payout (before multipliers)
local function extractorBase(data): number
	local total = 0
	for _, e in ipairs(Clicker.Extractors) do
		total += (data.clicker.extractors[e.id] or 0) * e.income
	end
	return total
end
ClickerService.extractorBase = extractorBase

-- click + extractor income per second used to price boosts
local function clickerIncome(profile): number
	local data = profile.data
	local level = Clicker.Levels[data.clicker.level] or Clicker.Levels[1]
	return level.value * Clicker.PRICE_CPS + extractorBase(data) / Clicker.PAYOUT_INTERVAL
end

local function boostPrice(profile, boostId: string): number
	local b = Clicker.BoostById[boostId]
	return math.floor(math.max(b.minPrice, clickerIncome(profile) * 60 * b.priceMinutes))
end

-- Clicks -----------------------------------------------------------------------------------
local function onClick(player: Player)
	local profile = ps().get(player)
	if not profile then
		return
	end
	local rt = profile.rt
	local now = os.clock()
	rt.clickTokens = math.min(Clicker.BURST, (rt.clickTokens or Clicker.BURST) + (now - (rt.clickAt or now)) * Clicker.MAX_CPS)
	rt.clickAt = now
	if rt.clickTokens < 1 then
		return -- faster than humanly possible: ignored
	end
	rt.clickTokens -= 1
	local data = profile.data
	data.clicker.clicks += 1
	ps().addCash(profile, ClickerService.clickValue(profile), "clicking")
	ps().progress(profile, "clicks", 1)
end

-- Achievements -------------------------------------------------------------------------------
local function grantReward(profile, reward): string
	local parts = {}
	if reward.cash then
		ps().addCash(profile, reward.cash, "achievements", false)
		table.insert(parts, Format.money(reward.cash))
	end
	if reward.minutes then
		local cash = ps().incomeReward(profile, reward.minutes, reward.minCash)
		ps().addCash(profile, cash, "achievements", false)
		table.insert(parts, Format.money(cash))
	end
	for id, count in pairs(reward.boosts or {}) do
		local boosts = profile.data.clicker.boosts
		boosts[id] = (boosts[id] or 0) + count
		table.insert(parts, count .. "x " .. Clicker.BoostById[id].name .. " boost")
	end
	return table.concat(parts, " + ")
end

function ClickerService.grantBoosts(profile, boosts)
	return grantReward(profile, { boosts = boosts })
end

local function checkAchievements(profile)
	local data = profile.data
	for _, a in ipairs(Achievements.List) do
		if not data.achievements[a.id] then
			local ok, done = pcall(a.check, data)
			if ok and done then
				data.achievements[a.id] = true
				local rewardText = grantReward(profile, a.reward)
				ps().notify(profile.player, "🏆 Achievement unlocked: " .. a.name .. "! Reward: " .. rewardText, "rank")
				EffectEvent:FireClient(profile.player, "achievement", { id = a.id })
				ps().markDirty(profile)
			end
		end
	end
end

-- Actions --------------------------------------------------------------------------------------
local function registerActions()
	local Actions = Registry.Actions

	Actions.register("ClickUpgrade", function(_player, profile)
		local c = profile.data.clicker
		local nextLevel = Clicker.Levels[c.level + 1]
		if not nextLevel then
			return false, "EXTRACT OIL is fully upgraded"
		end
		if not ps().spend(profile, nextLevel.cost, "click upgrades", true) then
			return false, "Not enough cash (" .. Format.money(nextLevel.cost) .. ")"
		end
		c.level += 1
		ps().progress(profile, "upgrades", 1)
		return true, "Click power upgraded to " .. Format.money(nextLevel.value) .. " per click!"
	end)

	Actions.register("BuyExtractor", function(_player, profile, payload)
		local id = Actions.str(payload.id, 20)
		local def = id and Clicker.ExtractorById[id]
		if not def then
			return false, "Unknown extractor"
		end
		local data = profile.data
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		local owned = data.clicker.extractors[id] or 0
		if owned >= def.max then
			return false, "Maximum " .. def.name .. "s owned"
		end
		local cost = Clicker.extractorCost(id, owned)
		if not ps().spend(profile, cost, "auto extractors", true) then
			return false, "Not enough cash (" .. Format.money(cost) .. ")"
		end
		data.clicker.extractors[id] = owned + 1
		ps().progress(profile, "upgrades", 1)
		Registry.PlotService.refresh(profile)
		return true, def.name .. " installed! +" .. Format.money(def.income) .. " every " .. Clicker.PAYOUT_INTERVAL .. "s"
	end)

	Actions.register("BuyBoost", function(_player, profile, payload)
		local id = Actions.str(payload.id, 8)
		if not id or not Clicker.BoostById[id] then
			return false, "Unknown boost"
		end
		local price = boostPrice(profile, id)
		if not ps().spend(profile, price, "money boosts", false) then
			return false, "Not enough cash (" .. Format.money(price) .. ")"
		end
		local boosts = profile.data.clicker.boosts
		boosts[id] = (boosts[id] or 0) + 1
		return true, Clicker.BoostById[id].name .. " boost added to your inventory"
	end)

	Actions.register("ActivateBoost", function(_player, profile, payload)
		local id = Actions.str(payload.id, 8)
		local def = id and Clicker.BoostById[id]
		local c = profile.data.clicker
		if not def or (c.boosts[id] or 0) <= 0 then
			return false, "You don't have that boost"
		end
		local now = os.time()
		local current = ClickerService.activeBoost(profile)
		if current and current.mult > def.mult then
			return false, "A stronger boost (" .. current.name .. ") is already running"
		end
		c.boosts[id] -= 1
		if current and current.id == def.id then
			c.active.endsAt = math.min(now + Clicker.MAX_BOOST_TIME, c.active.endsAt + def.duration)
		else
			c.active.id = def.id
			c.active.endsAt = now + def.duration
		end
		EffectEvent:FireClient(profile.player, "boost", { id = def.id })
		return true, def.name .. " active for " .. Format.time(c.active.endsAt - now) .. "!"
	end)
end

local function snapshotHook(profile, snap)
	local data = profile.data
	local total, boostMult, vip, event = ClickerService.multiplier(profile)
	local level = Clicker.Levels[data.clicker.level] or Clicker.Levels[1]
	local nextLevel = Clicker.Levels[data.clicker.level + 1]
	local prices = {}
	for _, b in ipairs(Clicker.Boosts) do
		prices[b.id] = boostPrice(profile, b.id)
	end
	snap.calc.clicker = {
		value = level.value * total,
		baseValue = level.value,
		mult = total,
		boostMult = boostMult,
		vip = vip,
		event = event,
		nextCost = nextLevel and nextLevel.cost or false,
		nextValue = nextLevel and nextLevel.value or false,
		extractorIncome = extractorBase(data) * total,
		boostPrices = prices,
		vipPass = Clicker.VIP_GAMEPASS_ID,
		vipOwnedPass = profile.rt.vipPass == true,
	}
end

local function checkPass(player: Player, profile)
	if Clicker.VIP_GAMEPASS_ID <= 0 then
		return
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Clicker.VIP_GAMEPASS_ID)
	end)
	if ok and owns then
		profile.rt.vipPass = true
		ps().invalidateMods(profile)
	end
end

function ClickerService.Start()
	registerActions()
	Registry.PlayerState.addSnapshotHook(snapshotHook)
	Remotes.event("Click").OnServerEvent:Connect(onClick)
	Registry.PlayerState.ProfileLoaded:Connect(function(player, profile)
		task.spawn(checkPass, player, profile)
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Clicker.VIP_GAMEPASS_ID then
			local profile = ps().get(player)
			if profile then
				profile.rt.vipPass = true
				ps().invalidateMods(profile)
				ps().notify(player, "👑 VIP unlocked! x1.5 click & pump income and +10% all income.", "success")
			end
		end
	end)

	-- extractor payouts & achievements
	task.spawn(function()
		local elapsed = 0
		while true do
			task.wait(1)
			elapsed += 1
			for _, profile in ipairs(ps().all()) do
				local ok, err = pcall(function()
					if elapsed % Clicker.PAYOUT_INTERVAL == 0 then
						local base = extractorBase(profile.data)
						if base > 0 then
							local amount = base * (ClickerService.multiplier(profile))
							ps().addCash(profile, amount, "auto extractors")
							EffectEvent:FireClient(profile.player, "pump", { amount = amount })
						end
					end
					if elapsed % 2 == 0 then
						checkAchievements(profile)
					end
				end)
				if not ok then
					warn("[ClickerService] tick error:", err)
				end
			end
		end
	end)
end

return ClickerService
