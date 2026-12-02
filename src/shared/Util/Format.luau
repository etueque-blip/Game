--!strict
local Format = {}

local function commas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-" else "") .. out
end
Format.commas = commas

local SUFFIXES = { { 1e15, "Q" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } }

-- $1,234 below a million, then $1.23M / $4.5B ...
function Format.money(n: number): string
	local a = math.abs(n)
	for _, s in ipairs(SUFFIXES) do
		local v, suffix = s[1] :: number, s[2] :: string
		if a >= v then
			local x = a / v
			local str = if x >= 100 then string.format("%.0f", x) elseif x >= 10 then string.format("%.1f", x) else string.format("%.2f", x)
			return (if n < 0 then "-$" else "$") .. str .. suffix
		end
	end
	return (if n < 0 then "-$" else "$") .. commas(a)
end

function Format.short(n: number): string
	return (Format.money(n):gsub("%$", ""))
end

function Format.time(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local m = math.floor(seconds / 60)
	local s = seconds % 60
	if m >= 60 then
		return string.format("%dh %02dm", math.floor(m / 60), m % 60)
	end
	return string.format("%d:%02d", m, s)
end

function Format.percent(x: number): string
	return string.format("%d%%", math.floor(x * 100 + 0.5))
end

function Format.distance(studs: number): string
	-- 1 stud ~= 0.28 m
	local m = studs * 0.28
	if m >= 1000 then
		return string.format("%.1f km", m / 1000)
	end
	return string.format("%d m", math.floor(m))
end

return Format
