-- Player data persistence with session locking, autosave and safe shutdown.
-- Falls back to an in-memory store in Studio when API access is disabled.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Util = require(Shared.Util)

local DataService = {}

local STORE_NAME = "DST_PlayerData_v1"
local LOCK_TIMEOUT = 1800 -- seconds before a session lock is considered stale
local LOAD_ATTEMPTS = 6
local AUTOSAVE_INTERVAL = 90

DataService.usingMock = false

local store
local mockStore = {}

local function emptyRig()
	return {
		tier = 0,
		rarity = "",
		reserve = 0,
		reserveMax = 0,
		buffer = 0,
		pipeline = false,
		surveys = 0,
		brokenUntil = 0,
		leakUntil = 0,
		gusherUntil = 0,
	}
end

local function buildDefault()
	local rigs = {}
	for i = 1, Economy.RIG_SLOTS do
		rigs[i] = emptyRig()
	end
	-- Starter well: a Common reserve with a Starter Pumpjack already built
	rigs[1].tier = 1
	rigs[1].rarity = "common"
	rigs[1].reserve = Economy.Rarities[1].size
	rigs[1].reserveMax = Economy.Rarities[1].size
	rigs[1].surveys = 1

	return {
		v = 1,
		cash = Economy.START_CASH,
		crude = 0,
		refined = 0,
		assetValue = 0,
		rank = 1,
		rigs = rigs,
		tanks = 1,
		refineries = 0,
		portTerminal = false,
		tech = { drill = 1, refining = 1, storage = 1, logistics = 1, geology = 1 },
		fleet = { hauler = 1, xl = 0, roadtrain = 0, coastal = 0, aframax = 0, vlcc = 0 },
		autoSell = { crude = true, refined = true },
		staff = { workers = 0, engineers = 0, security = 0, managers = 0 },
		businesses = {},
		vehicles = { pickup = true },
		paints = {},
		unlockedPaints = {},
		properties = {},
		active = { mansion = "", penthouse = "", island = "" },
		bodyguards = true,
		daily = { streak = 0, lastDay = -1 },
		missions = { day = -1, list = {}, bonus = false },
		weekly = { week = -1, list = {} },
		contracts = { offers = {}, active = {}, nextRefresh = 0, seq = 0 },
		partners = {},
		companyId = "",
		stars = 0,
		starGiven = { day = -1, list = {} },
		stats = {
			earned = 0,
			oilsold = 0,
			refined = 0,
			extracted = 0,
			contracts = 0,
			surveys = 0,
			distance = 0,
			upgrades = 0,
			clicks = 0,
			bizincome = 0,
			collect = 0,
			social = 0,
			playtime = 0,
		},
		rewardsClaimed = {},
		clicker = {
			level = 1,
			clicks = 0,
			extractors = { basic = 0, advanced = 0, industrial = 0, mega = 0, super = 0 },
			boosts = { x2 = 0, x5 = 0, x10 = 0 },
			active = { id = "", endsAt = 0 },
		},
		achievements = {},
		tutorial = 1,
		settings = { sfx = true, music = true, spawnAt = "plot", graphics = "auto" },
		lastOnline = 0,
		joins = 0,
		createdAt = 0,
	}
end

DataService.TEMPLATE = buildDefault()
DataService.emptyRig = emptyRig

local profiles = {} -- [Player] = profile

local function key(userId: number): string
	return "u_" .. tostring(userId)
end

-- Removes NaN / infinite numbers before saving so the record stays valid.
local function sanitize(t, depth)
	depth = depth or 0
	if depth > 12 then
		return
	end
	for k, v in pairs(t) do
		if type(v) == "number" then
			if v ~= v or v == math.huge or v == -math.huge then
				t[k] = 0
			end
		elseif type(v) == "table" then
			sanitize(v, depth + 1)
		end
	end
end

local function initStore()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
		if RunService:IsStudio() then
			local probeOk = pcall(function()
				store:GetAsync("__probe")
			end)
			if not probeOk then
				store = nil
			end
		end
	end
	if not store then
		DataService.usingMock = true
		warn("[DataService] DataStores unavailable - using in-memory data (progress will NOT persist).")
		warn("[DataService] Enable 'Studio Access to API Services' in Game Settings > Security to test saving.")
	end
end

local function updateAsync(k: string, transform)
	if DataService.usingMock then
		local result = transform(Util.deepCopy(mockStore[k]))
		if result ~= nil then
			mockStore[k] = Util.deepCopy(result)
		end
		return true
	end
	return pcall(function()
		store:UpdateAsync(k, transform)
	end)
end

-- Loads and session-locks a player's data. Returns data table or nil.
function DataService.loadAsync(userId: number)
	local k = key(userId)
	for attempt = 1, LOAD_ATTEMPTS do
		local loaded = nil
		local locked = false
		local ok, err = updateAsync(k, function(old)
			old = old or {}
			local lock = old.lock
			local now = os.time()
			if
				lock
				and lock.job ~= game.JobId
				and now - (lock.time or 0) < LOCK_TIMEOUT
				and attempt < LOAD_ATTEMPTS
			then
				locked = true
				return nil
			end
			old.lock = { job = game.JobId, time = now }
			loaded = old
			return old
		end)
		if ok and loaded then
			local data = loaded.data or buildDefault()
			Util.reconcile(data, DataService.TEMPLATE)
			return data
		end
		if not ok then
			warn("[DataService] load failed for", userId, err)
		elseif locked then
			warn("[DataService] data for", userId, "is locked by another server, retrying...")
		end
		task.wait(attempt < LOAD_ATTEMPTS and 6 or 1)
	end
	return nil
end

function DataService.saveAsync(profile, release: boolean)
	if profile.saving then
		-- wait for the in-flight save to finish, then save again
		local start = os.clock()
		while profile.saving and os.clock() - start < 20 do
			task.wait(0.2)
		end
	end
	profile.saving = true
	profile.data.lastOnline = os.time()
	sanitize(profile.data)
	local lostLock = false
	local ok, err = updateAsync(key(profile.userId), function(old)
		if old and old.lock and old.lock.job ~= game.JobId then
			lostLock = true
			return nil
		end
		return {
			data = profile.data,
			lock = (not release) and { job = game.JobId, time = os.time() } or nil,
		}
	end)
	profile.saving = false
	if not ok then
		warn("[DataService] save failed for", profile.userId, err)
		return false
	end
	if lostLock then
		warn("[DataService] session lock lost for", profile.userId, "- save skipped")
		return false
	end
	profile.lastSave = os.clock()
	return true
end

function DataService.getProfile(player: Player)
	return profiles[player]
end

function DataService.setProfile(player: Player, profile)
	profiles[player] = profile
end

function DataService.removeProfile(player: Player)
	profiles[player] = nil
end

function DataService.allProfiles()
	return profiles
end

function DataService.Init()
	initStore()
end

function DataService.Start()
	-- Autosave loop
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for _, profile in pairs(profiles) do
				if not profile.released then
					task.spawn(DataService.saveAsync, profile, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player, profile in pairs(profiles) do
			if not profile.released then
				pending += 1
				task.spawn(function()
					local Registry = require(script.Parent.Parent.Registry)
					if Registry.PlayerState then
						pcall(Registry.PlayerState.beforeSave, player, profile)
					end
					profile.released = true
					DataService.saveAsync(profile, true)
					pending -= 1
				end)
			end
		end
		local start = os.clock()
		while pending > 0 and os.clock() - start < 25 do
			task.wait(0.1)
		end
	end)

	Players.PlayerRemoving:Connect(function(_player)
		-- handled by PlayerState (it needs to finalize runtime state first)
	end)
end

return DataService
