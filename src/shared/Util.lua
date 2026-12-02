-- Small generic helpers.

local Util = {}

function Util.deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in pairs(t) do
		out[k] = Util.deepCopy(v)
	end
	return out
end

-- Fill missing keys of `target` from `template` (recursively).
function Util.reconcile(target, template)
	for k, v in pairs(template) do
		if target[k] == nil then
			target[k] = Util.deepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" then
			Util.reconcile(target[k], v)
		end
	end
	return target
end

-- weights: array of numbers. Returns index.
function Util.weightedIndex(weights: { number }, rng: Random?): number
	local total = 0
	for _, w in ipairs(weights) do
		total += w
	end
	local r = (rng and rng:NextNumber() or math.random()) * total
	for i, w in ipairs(weights) do
		r -= w
		if r <= 0 then
			return i
		end
	end
	return #weights
end

function Util.count(t): number
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

-- Minimal signal implementation
local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal:Connect(fn)
	local handlers = self._handlers
	table.insert(handlers, fn)
	return {
		Disconnect = function()
			local i = table.find(handlers, fn)
			if i then
				table.remove(handlers, i)
			end
		end,
	}
end

function Signal:Fire(...)
	for _, fn in ipairs(table.clone(self._handlers)) do
		task.spawn(fn, ...)
	end
end

Util.Signal = Signal

-- Day / week numbers (UTC)
function Util.dayNumber(unixTime: number): number
	return math.floor(unixTime / 86400)
end

function Util.weekNumber(unixTime: number): number
	-- Weeks start on Monday 00:00 UTC (unix epoch was a Thursday)
	return math.floor((unixTime - 4 * 86400) / (7 * 86400))
end

function Util.weekEnds(week: number): number
	return (week + 1) * 7 * 86400 + 4 * 86400
end

return Util
