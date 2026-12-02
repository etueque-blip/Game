--!strict
-- Client mirror of the player's server state + event bus.
-- Values are display-only; every decision is made on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local Store = {}
Store.data = {} :: { [string]: any }
Store.world = {} :: { [string]: any }
Store.Changed = Signal.new() -- (key, value)
Store.WorldChanged = Signal.new() -- (key, value)
Store.Ready = Signal.new()
Store.isReady = false

local eventHandlers: { [string]: { (any) -> () } } = {}
local clockOffset = 0

function Store.get(key: string): any
	local v = Store.data[key]
	if v == false then
		return nil
	end
	return v
end

-- Server unix time estimate (seconds)
function Store.now(): number
	return Workspace:GetServerTimeNow() + clockOffset
end

function Store.on(kind: string, fn: (any) -> ())
	local list = eventHandlers[kind]
	if not list then
		list = {}
		eventHandlers[kind] = list
	end
	table.insert(list, fn)
end

-- Fires fn(value) now (if ready) and on every change of `key`.
function Store.watch(key: string, fn: (any) -> ())
	if Store.isReady then
		task.spawn(fn, Store.get(key))
	end
	Store.Changed:Connect(function(k, v)
		if k == key then
			fn(if v == false then nil else v)
		end
	end)
end

local function apply(snapshot: { [string]: any })
	for k, v in pairs(snapshot) do
		Store.data[k] = v
	end
	if typeof(snapshot.serverTime) == "number" then
		clockOffset = 0
	end
	if not Store.isReady then
		Store.isReady = true
		Store.Ready:Fire()
	end
	for k, v in pairs(snapshot) do
		Store.Changed:Fire(k, v)
	end
end

local request: RemoteFunction

-- Calls a server action. Returns ok, message, data.
function Store.request(action: string, payload: any?): (boolean, string?, any?)
	local ok, a, b, c = pcall(function()
		return request:InvokeServer(action, payload)
	end)
	if not ok then
		return false, "Connection problem, try again", nil
	end
	return a == true, b, c
end

function Store.init()
	request = Net.func("Request")
	Net.event("Sync").OnClientEvent:Connect(function(patch: { [string]: any })
		for k, v in pairs(patch) do
			Store.data[k] = v
			Store.Changed:Fire(k, v)
		end
	end)
	Net.event("World").OnClientEvent:Connect(function(patch: { [string]: any })
		for k, v in pairs(patch) do
			Store.world[k] = v
			Store.WorldChanged:Fire(k, v)
		end
	end)
	Net.event("Event").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "ready" and typeof(data) == "table" then
			apply(data)
			return
		end
		local list = eventHandlers[kind]
		if list then
			for _, fn in ipairs(list) do
				task.spawn(fn, data)
			end
		end
	end)
	-- ask for a snapshot until the server has our profile loaded
	task.spawn(function()
		while not Store.isReady do
			local ok, _, snap = Store.request("Hello")
			if ok and typeof(snap) == "table" then
				apply(snap)
				break
			end
			task.wait(1)
		end
	end)
end

return Store
