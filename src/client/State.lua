-- Client-side store for the latest player snapshot and global state, plus a
-- helper for calling server actions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local State = {
	data = nil,
	calc = nil,
	global = {},
	timeOffset = 0, -- server unix time - client unix time
	Changed = Util.Signal.new(),
	GlobalChanged = Util.Signal.new(),
	Notify = Util.Signal.new(), -- (text, kind)
}

local ActionFunction = Remotes.func("Action")

function State.now(): number
	return os.time() + State.timeOffset
end

function State.serverClock(): number
	return workspace:GetServerTimeNow()
end

function State.ready(): boolean
	return State.data ~= nil
end

-- Calls a server action. Shows the result message as a toast unless quiet.
-- Returns the result table { ok, msg, extra }.
function State.call(action: string, payload, quiet: boolean?)
	local ok, result = pcall(function()
		return ActionFunction:InvokeServer(action, payload or {})
	end)
	if not ok or type(result) ~= "table" then
		State.Notify:Fire("Connection problem - try again.", "error")
		return { ok = false }
	end
	if result.msg and not quiet then
		State.Notify:Fire(result.msg, result.ok and "success" or "error")
	end
	return result
end

-- Fire-and-forget version for button handlers
function State.act(action: string, payload, quiet: boolean?)
	task.spawn(State.call, action, payload, quiet)
end

function State.init()
	Remotes.event("State").OnClientEvent:Connect(function(snap)
		State.data = snap.data
		State.calc = snap.calc
		if snap.time then
			State.timeOffset = snap.time - os.time()
		end
		State.Changed:Fire()
	end)
	Remotes.event("Global").OnClientEvent:Connect(function(partial, full)
		if full then
			State.global = partial
		else
			for k, v in pairs(partial) do
				State.global[k] = v
			end
		end
		State.GlobalChanged:Fire(partial)
	end)
	Remotes.event("Notify").OnClientEvent:Connect(function(text, kind)
		State.Notify:Fire(text, kind)
	end)
end

return State
