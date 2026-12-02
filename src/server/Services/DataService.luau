--!strict
-- DataStore persistence with session locking, retries, autosave and BindToClose.
-- Falls back to in-memory storage (with a warning) when DataStores are unavailable
-- e.g. in an unpublished Studio place without "Enable Studio Access to API Services".

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Schema = require(script.Parent.Parent.Core.DataSchema)

local DataService = {}

local STORE_NAME = "MafiaEmpire_Players_v1"
local LOCK_TIMEOUT = 180 -- seconds; a lock older than this is considered stale
local AUTOSAVE_INTERVAL = 90
local MAX_ATTEMPTS = 5

local store: DataStore? = nil
local memoryMode = false
local memory: { [string]: any } = {}

local profiles: { [Player]: { [string]: any } } = {}
local loadedAt: { [Player]: number } = {}
local saving: { [Player]: boolean } = {}

local function keyFor(userId: number): string
	return "p_" .. tostring(userId)
end

local function now(): number
	return os.time()
end

local function retry<T>(fn: () -> T, label: string): (boolean, any)
	local lastErr: any = nil
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn(string.format("[DataService] %s failed (attempt %d): %s", label, attempt, tostring(result)))
		task.wait(math.min(2 ^ attempt, 12))
	end
	return false, lastErr
end

function DataService:Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
		-- In Studio, probe once so we fail fast to memory mode if API access is off.
		if RunService:IsStudio() then
			local probeOk = pcall(function()
				(store :: DataStore):GetAsync("__probe")
			end)
			if not probeOk then
				memoryMode = true
				warn("[DataService] DataStores unavailable in Studio -> using in-memory saves for this session.")
			end
		end
	else
		memoryMode = true
		warn("[DataService] Could not open DataStore -> in-memory mode: " .. tostring(result))
	end
end

-- Loads (and session-locks) a profile. Returns nil if it could not be loaded safely.
function DataService:Load(player: Player): { [string]: any }?
	local key = keyFor(player.UserId)
	if memoryMode then
		local data = Schema.reconcile(memory[key] and table.clone(memory[key]) or nil)
		profiles[player] = data
		loadedAt[player] = now()
		return data
	end

	local jobId = game.JobId
	for attempt = 1, 4 do
		local lockedByOther = false
		local ok, result = retry(function()
			return (store :: DataStore):UpdateAsync(key, function(old: any)
				if typeof(old) == "table" and typeof(old._lock) == "table" then
					local lock = old._lock
					if lock.job ~= jobId and now() - (lock.t or 0) < LOCK_TIMEOUT then
						lockedByOther = true
						return nil -- abort write, another server holds the session
					end
				end
				local data = Schema.reconcile(old)
				data._lock = { job = jobId, t = now() }
				return data
			end)
		end, "Load " .. player.Name)
		if not ok then
			return nil
		end
		if not lockedByOther and typeof(result) == "table" then
			result._lock = nil
			profiles[player] = result
			loadedAt[player] = now()
			return result
		end
		-- another server still has the session (e.g. fast rejoin); wait for it to release
		if not player.Parent then
			return nil
		end
		task.wait(6 * attempt)
	end
	return nil
end

function DataService:Get(player: Player): { [string]: any }?
	return profiles[player]
end

local function prepare(player: Player, data: { [string]: any })
	local stats = data.stats
	if stats and loadedAt[player] then
		local t = now()
		stats.playTime += t - loadedAt[player]
		loadedAt[player] = t
	end
end

local function saveData(player: Player, data: { [string]: any }, release: boolean): boolean
	if saving[player] and not release then
		return false
	end
	saving[player] = true
	prepare(player, data)
	local key = keyFor(player.UserId)
	local success = false
	if memoryMode then
		memory[key] = table.clone(data)
		success = true
	else
		local jobId = game.JobId
		local ok = retry(function()
			return (store :: DataStore):UpdateAsync(key, function(old: any)
				if typeof(old) == "table" and typeof(old._lock) == "table" and old._lock.job ~= jobId then
					-- someone else took over this session; never overwrite their data
					return nil
				end
				local out = table.clone(data)
				out._lock = if release then nil else { job = jobId, t = now() }
				return out
			end)
		end, "Save " .. player.Name)
		success = ok
	end
	saving[player] = nil
	return success
end

-- Saves the profile while keeping the session lock.
function DataService:Save(player: Player): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	return saveData(player, data, false)
end

-- Final save + lock release (player left / server shutdown). Safe to call twice.
function DataService:Release(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	profiles[player] = nil
	saveData(player, data, true)
	loadedAt[player] = nil
end

function DataService:IsMemoryMode(): boolean
	return memoryMode
end

function DataService:Start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player in pairs(profiles) do
				task.spawn(function()
					self:Save(player)
				end)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in pairs(profiles) do
			pending += 1
			task.spawn(function()
				self:Release(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.25)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		-- StateService releases after its own cleanup; this is a safety net.
		task.defer(function()
			if profiles[player] then
				self:Release(player)
			end
		end)
	end)
end

return DataService
