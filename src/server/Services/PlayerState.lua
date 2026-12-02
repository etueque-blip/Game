-- Owns loaded player profiles: money operations, ledger (profit & loss),
-- stat progress, modifiers, leaderstats and state replication to clients.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Ranks = require(Shared.Config.Ranks)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local Registry = require(script.Parent.Parent.Registry)

local PlayerState = {}

PlayerState.ProfileLoaded = Util.Signal.new() -- (player, profile)
PlayerState.ProfileReleasing = Util.Signal.new() -- (player, profile)
PlayerState.StatProgress = Util.Signal.new() -- (player, profile, stat, amount)

local StateEvent = Remotes.event("State")
local NotifyEvent = Remotes.event("Notify")

local snapshotHooks = {}
local REPLICATE_INTERVAL = 0.5
local LEDGER_BUCKETS = 10 -- minutes of rolling P&L history

function PlayerState.get(player: Player)
	local profile = Registry.DataService.getProfile(player)
	if profile and not profile.released then
		return profile
	end
	return nil
end

function PlayerState.all()
	local list = {}
	for player, profile in pairs(Registry.DataService.allProfiles()) do
		if not profile.released and player.Parent then
			table.insert(list, profile)
		end
	end
	return list
end

function PlayerState.markDirty(profile)
	profile.rt.dirty = true
end

function PlayerState.notify(player: Player, text: string, kind: string?)
	NotifyEvent:FireClient(player, text, kind or "info")
end

function PlayerState.notifyAll(text: string, kind: string?)
	NotifyEvent:FireAllClients(text, kind or "info")
end

function PlayerState.addSnapshotHook(fn)
	table.insert(snapshotHooks, fn)
end

-- Ledger --------------------------------------------------------------------
local function bucket(profile)
	local minute = math.floor(os.time() / 60)
	local ledger = profile.rt.ledger
	local b = ledger.buckets[#ledger.buckets]
	if not b or b.minute ~= minute then
		b = { minute = minute, income = 0, expense = 0 }
		table.insert(ledger.buckets, b)
		while #ledger.buckets > LEDGER_BUCKETS do
			table.remove(ledger.buckets, 1)
		end
	end
	return b
end

local function recordIncome(profile, amount: number, source: string)
	local ledger = profile.rt.ledger
	ledger.income[source] = (ledger.income[source] or 0) + amount
	bucket(profile).income += amount
end

local function recordExpense(profile, amount: number, category: string)
	local ledger = profile.rt.ledger
	ledger.expense[category] = (ledger.expense[category] or 0) + amount
	bucket(profile).expense += amount
end

-- Money -----------------------------------------------------------------------
-- Adds revenue. source: "oil", "contracts", "business", "rewards", "trade", ...
function PlayerState.addCash(profile, amount: number, source: string, countsAsEarned: boolean?)
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	local data = profile.data
	data.cash += amount
	recordIncome(profile, amount, source)
	if countsAsEarned ~= false then
		PlayerState.progress(profile, "earned", amount)
	end
	profile.rt.dirty = true
end

-- Spends cash if affordable. asset = true adds the amount to net worth assets.
function PlayerState.spend(profile, amount: number, category: string, asset: boolean?): boolean
	if amount ~= amount or amount < 0 or amount == math.huge then
		return false
	end
	local data = profile.data
	if data.cash < amount then
		return false
	end
	data.cash -= amount
	if asset then
		data.assetValue += amount
	end
	recordExpense(profile, amount, category)
	profile.rt.dirty = true
	return true
end

-- Operating costs: deducted from cash but never below zero.
function PlayerState.charge(profile, amount: number, category: string): number
	if amount ~= amount or amount <= 0 then
		return 0
	end
	local data = profile.data
	local paid = math.min(amount, math.max(0, data.cash))
	data.cash -= paid
	recordExpense(profile, paid, category)
	profile.rt.dirty = true
	return paid
end

-- Removes value from net worth assets (e.g. selling a vehicle)
function PlayerState.removeAsset(profile, amount: number)
	profile.data.assetValue = math.max(0, profile.data.assetValue - amount)
	profile.rt.dirty = true
end

function PlayerState.progress(profile, stat: string, amount: number)
	if amount <= 0 then
		return
	end
	local stats = profile.data.stats
	stats[stat] = (stats[stat] or 0) + amount
	PlayerState.StatProgress:Fire(profile.player, profile, stat, amount)
end

-- Modifiers -----------------------------------------------------------------------
function PlayerState.mods(profile)
	local rt = profile.rt
	local now = os.clock()
	if rt.modsCache and now - rt.modsAt < 1 then
		return rt.modsCache
	end
	local mods = Formulas.defaultMods()
	if Registry.EventService then
		Registry.EventService.applyMods(mods)
	end
	if Registry.SocialService then
		mods.income += Registry.SocialService.partnerBonus(profile)
	end
	if Registry.CompanyService then
		Registry.CompanyService.applyMods(profile, mods)
	end
	if Registry.ClickerService then
		Registry.ClickerService.applyMods(profile, mods)
	end
	mods.unpaid = rt.unpaid == true
	rt.modsCache = mods
	rt.modsAt = now
	return mods
end

function PlayerState.invalidateMods(profile)
	profile.rt.modsCache = nil
end

function PlayerState.netWorth(profile): number
	return Formulas.netWorth(profile.data)
end

function PlayerState.income(profile): number
	local price = Registry.MarketService and Registry.MarketService.crude() or Economy.BASE_CRUDE_PRICE
	return Formulas.incomeEstimate(profile.data, PlayerState.mods(profile), price)
end

-- Reward helper: max(minCash, minutes of current income)
function PlayerState.incomeReward(profile, minutes: number, minCash: number?): number
	local value = PlayerState.income(profile) * 60 * minutes
	return math.floor(math.max(minCash or 1_000, value))
end

-- Leaderstats ---------------------------------------------------------------------
local function setupLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local worth = Instance.new("StringValue")
	worth.Name = "Net Worth"
	worth.Value = "$0"
	worth.Parent = folder
	local rank = Instance.new("StringValue")
	rank.Name = "Rank"
	rank.Value = Ranks.List[1].name
	rank.Parent = folder
	folder.Parent = player
end

local function updateLeaderstats(profile)
	local player = profile.player
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		return
	end
	local worth = folder:FindFirstChild("Net Worth") :: StringValue?
	local rank = folder:FindFirstChild("Rank") :: StringValue?
	if worth then
		worth.Value = Format.money(PlayerState.netWorth(profile))
	end
	local r = Ranks.get(profile.data.rank)
	if rank then
		rank.Value = r.name
	end
	player:SetAttribute("RankIndex", r.index)
	player:SetAttribute("RankName", r.name)
	player:SetAttribute("NetWorth", PlayerState.netWorth(profile))
end
PlayerState.updateLeaderstats = updateLeaderstats

-- Snapshot ------------------------------------------------------------------------
local function ledgerSummary(profile)
	local ledger = profile.rt.ledger
	local recentIncome, recentExpense = 0, 0
	for _, b in ipairs(ledger.buckets) do
		recentIncome += b.income
		recentExpense += b.expense
	end
	return {
		income = ledger.income,
		expense = ledger.expense,
		recentIncome = recentIncome,
		recentExpense = recentExpense,
		recentMinutes = math.max(1, #ledger.buckets),
		since = ledger.since,
	}
end

function PlayerState.buildSnapshot(profile)
	local data = profile.data
	local mods = PlayerState.mods(profile)
	local now = os.time()
	local rigs = {}
	for slot = 1, Economy.RIG_SLOTS do
		local rig = data.rigs[slot]
		rigs[slot] = {
			rate = Formulas.rigRate(data, slot, mods, now),
			bufferCap = Formulas.rigBuffer(rig),
		}
	end
	local calc = {
		netWorth = Formulas.netWorth(data),
		production = Formulas.totalProduction(data, mods, now),
		capacity = Formulas.storageCapacity(data, mods),
		refineryRate = Formulas.refineryRate(data, mods),
		fleetThroughput = Formulas.fleetThroughput(data),
		salary = Formulas.salaryPerMinute(data),
		businessIncome = Formulas.totalBusinessIncome(data, mods),
		income = PlayerState.income(profile),
		garageCapacity = Formulas.garageCapacity(data),
		carCount = Formulas.ownedCarCount(data),
		theftReduction = Formulas.theftReduction(data),
		offlineCap = Formulas.offlineCapSeconds(data),
		offlineEff = Formulas.offlineEfficiency(data),
		mods = mods,
		rigs = rigs,
		ledger = ledgerSummary(profile),
		unpaid = profile.rt.unpaid == true,
		plotIndex = profile.rt.plotIndex,
	}
	local snap = { data = data, calc = calc, time = now }
	for _, hook in ipairs(snapshotHooks) do
		local ok, err = pcall(hook, profile, snap)
		if not ok then
			warn("[PlayerState] snapshot hook error:", err)
		end
	end
	return snap
end

function PlayerState.flush(profile)
	profile.rt.dirty = false
	profile.rt.lastSent = os.clock()
	StateEvent:FireClient(profile.player, PlayerState.buildSnapshot(profile))
end

-- Offline earnings ----------------------------------------------------------------
local function applyOffline(profile)
	local data = profile.data
	if data.lastOnline <= 0 then
		return nil
	end
	local away = os.time() - data.lastOnline
	if away < Economy.OFFLINE_MIN_SECONDS then
		return nil
	end
	local seconds = math.min(away, Formulas.offlineCapSeconds(data))
	local eff = Formulas.offlineEfficiency(data)
	local mods = Formulas.defaultMods()
	-- Oil: production limited by fleet, reserves deplete accordingly
	local production = Formulas.totalProduction(data, mods)
	local throughput = Formulas.fleetThroughput(data)
	local factor = production > 0 and math.min(1, throughput / production) or 0
	local oilValue = 0
	local refineRate = Formulas.refineryRate(data, mods)
	local refinedShare = production > 0 and math.min(1, refineRate / math.max(production * factor, 0.0001)) or 0
	for slot = 1, Economy.RIG_SLOTS do
		local rate = Formulas.rigRate(data, slot, mods)
		if rate > 0 then
			local rig = data.rigs[slot]
			local barrels = math.min(rig.reserve, rate * seconds * factor * eff)
			rig.reserve -= barrels
			oilValue += barrels
				* Economy.BASE_CRUDE_PRICE
				* ((1 - refinedShare) + refinedShare * Economy.REFINED_RATIO)
		end
	end
	local business = Formulas.totalBusinessIncome(data, mods) * seconds * eff
	-- automatic extractors only earn offline once a manager is hired
	local extractors = 0
	if (data.staff.managers or 0) > 0 and Registry.ClickerService then
		extractors = Registry.ClickerService.extractorBase(data) / 5 * seconds * eff
	end
	local total = math.floor(oilValue + business + extractors)
	if total > 0 then
		PlayerState.addCash(profile, total, "offline", false)
	end
	return { seconds = seconds, away = away, cash = total, efficiency = eff }
end

-- Player lifecycle ------------------------------------------------------------------
local function newRuntime()
	return {
		dirty = true,
		lastSent = 0,
		ledger = { income = {}, expense = {}, buckets = {}, since = os.time() },
		unpaid = false,
		joinedAt = os.clock(),
	}
end

local function onPlayerAdded(player: Player)
	setupLeaderstats(player)
	local data = Registry.DataService.loadAsync(player.UserId)
	if not player.Parent then
		if data then
			-- player left while loading: release the lock without changes
			Registry.DataService.saveAsync({ userId = player.UserId, data = data }, true)
		end
		return
	end
	if not data then
		player:Kick("Your Dubai Sheikh Tycoon data could not be loaded. Please rejoin in a minute.")
		return
	end
	local profile = {
		player = player,
		userId = player.UserId,
		data = data,
		rt = newRuntime(),
		lastSave = os.clock(),
	}
	data.joins += 1
	if data.createdAt == 0 then
		data.createdAt = os.time()
	end
	Registry.DataService.setProfile(player, profile)

	local offline = applyOffline(profile)
	updateLeaderstats(profile)
	PlayerState.ProfileLoaded:Fire(player, profile)
	task.delay(1, function()
		if player.Parent then
			PlayerState.flush(profile)
			if offline and offline.cash > 0 then
				Remotes.event("Request"):FireClient(player, "welcome", offline)
			end
		end
	end)
end

function PlayerState.beforeSave(player: Player, profile)
	profile.data.stats.playtime += math.floor(os.clock() - profile.rt.joinedAt)
	profile.rt.joinedAt = os.clock()
	PlayerState.ProfileReleasing:Fire(player, profile)
end

local function onPlayerRemoving(player: Player)
	local profile = Registry.DataService.getProfile(player)
	if not profile or profile.released then
		return
	end
	-- let services settle runtime state (in-flight cargo, etc.) synchronously
	if Registry.OilService then
		pcall(Registry.OilService.settle, profile)
	end
	PlayerState.beforeSave(player, profile)
	profile.released = true
	Registry.DataService.saveAsync(profile, true)
	Registry.DataService.removeProfile(player)
end

function PlayerState.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	-- replication loop
	task.spawn(function()
		while true do
			task.wait(REPLICATE_INTERVAL)
			for _, profile in ipairs(PlayerState.all()) do
				if profile.rt.dirty and os.clock() - profile.rt.lastSent >= 0.9 then
					local ok, err = pcall(PlayerState.flush, profile)
					if not ok then
						warn("[PlayerState] flush failed:", err)
					end
				end
			end
		end
	end)

	-- leaderstats refresh
	task.spawn(function()
		while true do
			task.wait(3)
			for _, profile in ipairs(PlayerState.all()) do
				updateLeaderstats(profile)
			end
		end
	end)
end

return PlayerState
