--!strict
-- Secure server-side remote router.
--  * Single RemoteFunction "Request": (action: string, payload: any) -> (ok, message, data)
--  * Whitelisted actions only, per-player token-bucket rate limiting per action
--  * Handlers run in pcall; errors never leak to the client
--  * Helpers for typed payload validation and for pushing events / notifications

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Remote = {}

type Handler = (player: Player, payload: any) -> (boolean, string?, any?)
type Route = { fn: Handler, rate: number, burst: number }

local routes: { [string]: Route } = {}
local buckets: { [Player]: { [string]: { tokens: number, t: number } } } = {}
local started = false

function Remote.on(action: string, fn: Handler, opts: { rate: number?, burst: number? }?)
	assert(routes[action] == nil, "Duplicate remote action " .. action)
	local o = opts or {}
	routes[action] = { fn = fn, rate = o.rate or 4, burst = o.burst or 8 }
end

local function allow(player: Player, action: string, route: Route): boolean
	local pb = buckets[player]
	if not pb then
		pb = {}
		buckets[player] = pb
	end
	local now = os.clock()
	local b = pb[action]
	if not b then
		b = { tokens = route.burst, t = now }
		pb[action] = b
	end
	b.tokens = math.min(route.burst, b.tokens + (now - b.t) * route.rate)
	b.t = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

function Remote.start()
	if started then
		return
	end
	started = true
	local request = Net.func("Request")
	request.OnServerInvoke = function(player: Player, action: any, payload: any)
		if typeof(action) ~= "string" or #action > 40 then
			return false, "Invalid request"
		end
		local route = routes[action]
		if not route then
			return false, "Unknown action"
		end
		if not allow(player, action, route) then
			return false, "Slow down!"
		end
		local ok, a, b, c = pcall(route.fn, player, payload)
		if not ok then
			warn(string.format("[Remote] %s failed for %s: %s", action, player.Name, tostring(a)))
			return false, "Something went wrong"
		end
		return a, b, c
	end
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
	end)
end

-- Rate limiter usable by other remotes (e.g. Click)
function Remote.allowCustom(player: Player, key: string, rate: number, burst: number): boolean
	return allow(player, key, { fn = function()
		return false
	end, rate = rate, burst = burst })
end

-- Server -> client ------------------------------------------------------------
local eventRemote: RemoteEvent? = nil
local worldRemote: RemoteEvent? = nil

function Remote.event(player: Player, kind: string, data: any?)
	if not eventRemote then
		eventRemote = Net.event("Event")
	end
	(eventRemote :: RemoteEvent):FireClient(player, kind, data)
end

function Remote.eventAll(kind: string, data: any?)
	if not eventRemote then
		eventRemote = Net.event("Event")
	end
	(eventRemote :: RemoteEvent):FireAllClients(kind, data)
end

function Remote.world(patch: { [string]: any }, player: Player?)
	if not worldRemote then
		worldRemote = Net.event("World")
	end
	if player then
		(worldRemote :: RemoteEvent):FireClient(player, patch)
	else
		(worldRemote :: RemoteEvent):FireAllClients(patch)
	end
end

-- style: "info" | "success" | "error" | "money" | "police" | "gold"
function Remote.notify(player: Player, text: string, style: string?)
	Remote.event(player, "notify", { text = text, style = style or "info" })
end

function Remote.notifyAll(text: string, style: string?)
	Remote.eventAll("notify", { text = text, style = style or "info" })
end

-- Validation -----------------------------------------------------------------
local V = {}
Remote.V = V

function V.table(x: any): { [any]: any }?
	if typeof(x) == "table" then
		return x
	end
	return nil
end

function V.str(x: any, maxLen: number): string?
	if typeof(x) == "string" and #x <= maxLen and utf8.len(x) ~= nil then
		return x
	end
	return nil
end

function V.int(x: any, min: number, max: number): number?
	if typeof(x) == "number" and x == x and x >= min and x <= max and math.floor(x) == x then
		return x
	end
	return nil
end

function V.num(x: any, min: number, max: number): number?
	if typeof(x) == "number" and x == x and x >= min and x <= max then
		return x
	end
	return nil
end

function V.oneOf(x: any, set: { [string]: any }): string?
	if typeof(x) == "string" and set[x] ~= nil then
		return x
	end
	return nil
end

function V.bool(x: any): boolean?
	if typeof(x) == "boolean" then
		return x
	end
	return nil
end

-- Returns the player's root part position if alive.
function Remote.rootPos(player: Player): Vector3?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return nil
	end
	return root.Position
end

function Remote.near(player: Player, pos: Vector3, radius: number): boolean
	local p = Remote.rootPos(player)
	if not p then
		return false
	end
	return (p - pos).Magnitude <= radius
end

return Remote
