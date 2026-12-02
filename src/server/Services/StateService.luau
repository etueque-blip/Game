--!strict
-- Owns every player's live state:
--   data    = persistent profile (DataService)
--   session = non-persistent runtime state (job, objective, police stop, boosts, ...)
-- Any service that changes a top-level key calls StateService:Mark(player, key);
-- dirty keys are flushed to that client ~10x per second as a { key = value } patch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Remote = require(script.Parent.Parent.Core.Remote)

local StateService = {}
StateService.PlayerReady = Signal.new() -- (player, data, session)
StateService.PlayerLeaving = Signal.new() -- (player, data, session)

export type State = { data: { [string]: any }, session: { [string]: any }, dirty: { [string]: boolean } }

local states: { [Player]: State } = {}
local DataService: any

-- Keys never sent to the client
local PRIVATE = { _lock = true }

function StateService:Init(services: any)
	DataService = services.DataService
end

function StateService:Get(player: Player): State?
	return states[player]
end

function StateService:Data(player: Player): { [string]: any }?
	local s = states[player]
	return s and s.data
end

function StateService:Session(player: Player): { [string]: any }?
	local s = states[player]
	return s and s.session
end

function StateService:Each(): { [Player]: State }
	return states
end

function StateService:Mark(player: Player, key: string)
	local s = states[player]
	if s then
		s.dirty[key] = true
	end
end

local function valueOf(s: State, key: string): any
	local v = s.data[key]
	if v == nil then
		v = s.session[key]
	end
	return v
end

function StateService:Snapshot(player: Player): { [string]: any }?
	local s = states[player]
	if not s then
		return nil
	end
	local out = {}
	for k, v in pairs(s.data) do
		if not PRIVATE[k] then
			out[k] = v
		end
	end
	for k, v in pairs(s.session) do
		if out[k] == nil then
			out[k] = v
		end
	end
	out.serverTime = os.time()
	out.userId = player.UserId
	return out
end

local function onPlayerAdded(player: Player)
	local data = DataService:Load(player)
	if not player.Parent then
		if data then
			DataService:Release(player)
		end
		return
	end
	if not data then
		player:Kick("Mafia Empire could not load your save safely. Please rejoin in a minute.")
		return
	end
	if data.firstJoin == 0 then
		data.firstJoin = os.time()
	end
	local state: State = { data = data, session = {}, dirty = {} }
	states[player] = state
	StateService.PlayerReady:Fire(player, data, state.session)
	-- full snapshot push in case the client asked before we were ready
	Remote.event(player, "ready", StateService:Snapshot(player))
end

function StateService:Start()
	local sync = Net.event("Sync")

	Remote.on("Hello", function(player)
		local snap = StateService:Snapshot(player)
		if not snap then
			return false, "loading"
		end
		return true, nil, snap
	end, { rate = 1, burst = 5 })

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end

	Players.PlayerRemoving:Connect(function(player)
		local s = states[player]
		if not s then
			return
		end
		StateService.PlayerLeaving:Fire(player, s.data, s.session)
		states[player] = nil
		DataService:Release(player)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		for player, s in pairs(states) do
			if next(s.dirty) then
				local patch = {}
				for key in pairs(s.dirty) do
					local v = valueOf(s, key)
					patch[key] = if v == nil then false else v
				end
				table.clear(s.dirty)
				sync:FireClient(player, patch)
			end
		end
	end)
end

return StateService
