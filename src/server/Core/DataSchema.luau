--!strict
-- Persistent player profile schema. Every field the game saves lives here.
local Schema = {}

Schema.VERSION = 1

function Schema.default(): { [string]: any }
	return {
		version = Schema.VERSION,
		cash = 0,
		bank = 0,
		xp = 0,
		level = 1,
		rank = 1,
		upgrades = { clickValue = 0, clickPower = 0, passive = 0, xpMult = 0 },
		stash = { stored = 0, t = 0 }, -- passive income piles up here (Hideout)
		jobPending = { worker = 0, delivery = 0, security = 0, mafia = 0 }, -- uncollected job pay
		businesses = {}, -- [businessId] = { level, employees, stored, t }
		glimmer = 0, -- carried Glimmer crates
		vehicles = {}, -- [vehicleId] = true
		contacts = {}, -- [contactId] = { rel = number, unlocked = boolean }
		orgId = "",
		heat = 0,
		jailUntil = 0,
		messages = {}, -- array of { id, from, text, t }
		stats = {
			clicks = 0,
			earned = 0,
			jobs = 0,
			collected = 0,
			arrests = 0,
			bribes = 0,
			stops = 0,
			playTime = 0,
			taxis = 0,
		},
		settings = { outfit = true, music = true },
		daily = { last = 0, streak = 0 },
		firstJoin = 0,
	}
end

-- Keys whose value is a free-form map (do not inject default sub-keys).
local MAPS = { businesses = true, vehicles = true, contacts = true, messages = true }

local function fill(target: { [string]: any }, defaults: { [string]: any }, depth: number)
	for k, v in pairs(defaults) do
		local cur = target[k]
		if cur == nil or typeof(cur) ~= typeof(v) then
			target[k] = if typeof(v) == "table" then table.clone(v) else v
		elseif typeof(v) == "table" and depth == 0 and not MAPS[k] then
			fill(cur, v, depth + 1)
		end
	end
end

function Schema.reconcile(data: any): { [string]: any }
	if typeof(data) ~= "table" then
		return Schema.default()
	end
	fill(data, Schema.default(), 0)
	-- sanitise numbers
	for _, key in ipairs({ "cash", "bank", "xp" }) do
		local n = data[key]
		if n ~= n or n < 0 then
			data[key] = 0
		end
	end
	data.level = math.max(1, math.floor(data.level))
	data.rank = math.clamp(math.floor(data.rank), 1, 12)
	data.version = Schema.VERSION
	return data
end

return Schema
