-- Daily login rewards (7-day streak), daily business missions.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Missions = require(Shared.Config.Missions)
local Vehicles = require(Shared.Config.Vehicles)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Util = require(Shared.Util)

local Registry = require(script.Parent.Parent.Registry)

local DailyService = {}

local function ps()
	return Registry.PlayerState
end

local function today(): number
	return Util.dayNumber(os.time())
end

local function context(profile)
	local data = profile.data
	local mods = ps().mods(profile)
	return {
		income = math.max(50, ps().income(profile)),
		production = math.max(0.5, Formulas.totalProduction(data, mods)),
		refining = Formulas.refineryRate(data, mods),
		businessIncome = Formulas.totalBusinessIncome(data, mods),
		rank = data.rank,
		hasRefinery = data.refineries > 0,
		playersOnline = #Players:GetPlayers(),
	}
end

-- Daily missions ----------------------------------------------------------------------
local function ensureMissions(profile)
	local data = profile.data
	local day = today()
	if data.missions.day == day then
		return
	end
	local ctx = context(profile)
	local rng = Random.new(profile.userId % 100000 * 1000 + day)
	local pool = {}
	for _, t in ipairs(Missions.Templates) do
		if not t.requires or t.requires(ctx) then
			table.insert(pool, t)
		end
	end
	local list = {}
	for _ = 1, math.min(Missions.DAILY_COUNT, #pool) do
		local i = rng:NextInteger(1, #pool)
		local t = pool[i]
		table.remove(pool, i)
		table.insert(list, { id = t.id, target = t.target(ctx), progress = 0, claimed = false })
	end
	data.missions = { day = day, list = list, bonus = false }
	ps().markDirty(profile)
end

local function onProgress(_player, profile, stat: string, amount: number)
	local missions = profile.data.missions
	if missions.day ~= today() then
		return
	end
	for _, m in ipairs(missions.list) do
		local t = Missions.ById[m.id]
		if t and t.stat == stat and m.progress < m.target then
			m.progress = math.min(m.target, m.progress + amount)
		end
	end
end

-- Daily login --------------------------------------------------------------------------
local function rewardIndex(streak: number): number
	return ((streak - 1) % #Missions.DailyRewards) + 1
end

local function nextStreak(data): number
	local t = today()
	if data.daily.lastDay == t - 1 then
		return data.daily.streak + 1
	end
	return 1
end

local function grantCrate(profile): string
	local data = profile.data
	local options = {}
	for _, id in ipairs(Vehicles.RarePool) do
		if not data.vehicles[id] then
			table.insert(options, id)
		end
	end
	local garageFull = Formulas.ownedCarCount(data) >= Formulas.garageCapacity(data)
	if #options > 0 and not garageFull then
		local id = options[math.random(1, #options)]
		Registry.ShopService.grantVehicle(profile, id, false)
		return "a rare " .. Vehicles.ById[id].name .. "!"
	end
	local cash = ps().incomeReward(profile, 30, 250_000)
	ps().addCash(profile, cash, "daily rewards", false)
	return Format.money(cash) .. " (bonus cash)"
end

local function registerActions()
	local Actions = Registry.Actions

	Actions.register("ClaimDaily", function(_player, profile)
		local data = profile.data
		local t = today()
		if data.daily.lastDay == t then
			return false, "Come back tomorrow for your next reward!"
		end
		local streak = nextStreak(data)
		local reward = Missions.DailyRewards[rewardIndex(streak)]
		data.daily.streak = streak
		data.daily.lastDay = t
		local cash = ps().incomeReward(profile, reward.minutes, reward.minCash)
		ps().addCash(profile, cash, "daily rewards", false)
		local parts = { Format.money(cash) }
		if reward.crudeMinutes then
			local mods = ps().mods(profile)
			local amount = math.max(200, Formulas.totalProduction(data, mods) * 60 * reward.crudeMinutes)
			local free = math.max(0, Formulas.storageCapacity(data, mods) - data.crude - data.refined)
			local stored = math.min(free, amount)
			data.crude += stored
			table.insert(parts, Format.barrels(stored) .. " crude")
			if amount > stored then
				local extra = (amount - stored) * Registry.MarketService.crude()
				ps().addCash(profile, extra, "daily rewards", false)
				table.insert(parts, "+" .. Format.money(extra) .. " for crude that didn't fit")
			end
		end
		if reward.crate then
			table.insert(parts, "Royal Crate: " .. grantCrate(profile))
		end
		if reward.boosts then
			table.insert(parts, Registry.ClickerService.grantBoosts(profile, reward.boosts))
		end
		return true, "Day " .. reward.day .. " reward: " .. table.concat(parts, ", ")
	end)

	Actions.register("ClaimMission", function(_player, profile, payload)
		ensureMissions(profile)
		local index = Actions.int(payload.index, 1, 10)
		local m = index and profile.data.missions.list[index]
		if not m then
			return false, "Invalid mission"
		end
		if m.claimed then
			return false, "Already claimed"
		end
		if m.progress < m.target then
			return false, "Mission not complete yet"
		end
		local t = Missions.ById[m.id]
		local mods = ps().mods(profile)
		local cash = math.floor(ps().incomeReward(profile, t.reward, 5_000) * (mods.missionMult or 1))
		m.claimed = true
		ps().addCash(profile, cash, "missions", false)
		return true, "Mission complete! +" .. Format.money(cash)
	end)

	Actions.register("ClaimMissionBonus", function(_player, profile)
		local missions = profile.data.missions
		if missions.bonus then
			return false, "Bonus already claimed today"
		end
		for _, m in ipairs(missions.list) do
			if not m.claimed then
				return false, "Claim all daily missions first"
			end
		end
		local mods = ps().mods(profile)
		local cash = math.floor(ps().incomeReward(profile, Missions.ALL_COMPLETE_BONUS_MINUTES, 20_000) * (mods.missionMult or 1))
		missions.bonus = true
		ps().addCash(profile, cash, "missions", false)
		return true, "All daily missions done! Bonus +" .. Format.money(cash)
	end)
end

local function snapshotHook(profile, snap)
	local data = profile.data
	local t = today()
	local streak = nextStreak(data)
	local reward = Missions.DailyRewards[rewardIndex(streak)]
	local missions = {}
	local mods = ps().mods(profile)
	for i, m in ipairs(data.missions.list) do
		local tpl = Missions.ById[m.id]
		if tpl then
			local target = tpl.money and Format.money(m.target) or Format.comma(m.target)
			missions[i] = {
				text = string.format(tpl.text, target),
				progress = m.progress,
				target = m.target,
				claimed = m.claimed,
				reward = math.floor(ps().incomeReward(profile, tpl.reward, 5_000) * (mods.missionMult or 1)),
				money = tpl.money == true,
			}
		end
	end
	snap.calc.daily = {
		canClaim = data.daily.lastDay ~= t,
		nextDay = reward.day,
		streak = data.daily.streak,
		preview = ps().incomeReward(profile, reward.minutes, reward.minCash),
		nextResetAt = (t + 1) * 86400,
	}
	snap.calc.missions = missions
	snap.calc.missionBonus = math.floor(ps().incomeReward(profile, Missions.ALL_COMPLETE_BONUS_MINUTES, 20_000) * (mods.missionMult or 1))
end

function DailyService.Start()
	registerActions()
	Registry.PlayerState.addSnapshotHook(snapshotHook)
	Registry.PlayerState.StatProgress:Connect(onProgress)
	Registry.PlayerState.ProfileLoaded:Connect(function(player, profile)
		ensureMissions(profile)
		if profile.data.daily.lastDay ~= today() then
			task.delay(4, function()
				if player.Parent then
					Registry.PlayerState.notify(player, "🎁 Your daily reward is ready! Open Goals to claim it.", "event")
				end
			end)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(30)
			for _, profile in ipairs(Registry.PlayerState.all()) do
				pcall(ensureMissions, profile)
			end
		end
	end)
end

return DailyService
