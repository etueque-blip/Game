-- Single entry point for every client action. Handlers are registered by
-- services; this module validates, rate-limits and runs them safely.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Registry = require(script.Parent.Parent.Registry)

local Actions = {}

local handlers = {}
local buckets = {} -- [Player] = { tokens, last }

local RATE = 12 -- actions per second sustained
local BURST = 25

function Actions.register(name: string, handler)
	assert(handlers[name] == nil, "duplicate action " .. name)
	handlers[name] = handler
end

local function allow(player: Player): boolean
	local now = os.clock()
	local b = buckets[player]
	if not b then
		b = { tokens = BURST, last = now }
		buckets[player] = b
	end
	b.tokens = math.min(BURST, b.tokens + (now - b.last) * RATE)
	b.last = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function handle(player: Player, name: any, payload: any)
	if type(name) ~= "string" then
		return { ok = false, msg = "Invalid action" }
	end
	local handler = handlers[name]
	if not handler then
		return { ok = false, msg = "Unknown action" }
	end
	if not allow(player) then
		return { ok = false, msg = "Slow down!" }
	end
	local profile = Registry.PlayerState.get(player)
	if not profile then
		return { ok = false, msg = "Your data is still loading..." }
	end
	if type(payload) ~= "table" then
		payload = {}
	end
	local ok, success, msg, extra = pcall(handler, player, profile, payload)
	if not ok then
		warn("[Actions] " .. name .. " failed:", success)
		return { ok = false, msg = "Something went wrong. Try again." }
	end
	if success then
		-- push fresh state right away so the UI feels instant
		Registry.PlayerState.flush(profile)
	end
	return { ok = success == true, msg = msg, extra = extra }
end

-- Runs an action on behalf of a player from the server (e.g. a world
-- ProximityPrompt) and shows the result message as a notification.
function Actions.run(player: Player, name: string, payload)
	local result = handle(player, name, payload or {})
	if result.msg then
		Registry.PlayerState.notify(player, result.msg, result.ok and "success" or "error")
	end
	return result
end

function Actions.Start()
	Remotes.func("Action").OnServerInvoke = handle
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

-- Validation helpers ------------------------------------------------------------
function Actions.int(v: any, min: number, max: number): number?
	if type(v) ~= "number" or v ~= v then
		return nil
	end
	v = math.floor(v)
	if v < min or v > max then
		return nil
	end
	return v
end

function Actions.str(v: any, maxLen: number): string?
	if type(v) ~= "string" or #v == 0 or #v > maxLen then
		return nil
	end
	return v
end

function Actions.num(v: any, min: number, max: number): number?
	if type(v) ~= "number" or v ~= v or v < min or v > max then
		return nil
	end
	return v
end

return Actions
