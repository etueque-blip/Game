--!strict
-- Number / time formatting helpers shared by server and client.

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc" }

local function trimZeros(s: string): string
	if string.find(s, "%.") then
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
	end
	return s
end

-- 1234 -> "1.23K", 1500000 -> "1.5M"
function Format.short(n: number): string
	if n ~= n then
		return "0"
	end
	local negative = n < 0
	n = math.abs(n)
	if n < 1000 then
		local s: string
		if n == math.floor(n) then
			s = tostring(math.floor(n))
		else
			s = trimZeros(string.format("%.1f", n))
		end
		return (negative and "-" or "") .. s
	end
	local index = 1
	while n >= 1000 and index < #SUFFIXES do
		n = n / 1000
		index += 1
	end
	local s: string
	if n >= 100 then
		s = string.format("%.0f", n)
	elseif n >= 10 then
		s = trimZeros(string.format("%.1f", n))
	else
		s = trimZeros(string.format("%.2f", n))
	end
	return (negative and "-" or "") .. s .. SUFFIXES[index]
end

function Format.money(n: number): string
	if n < 0 then
		return "-$" .. Format.short(-n)
	end
	return "$" .. Format.short(n)
end

-- Comma separated whole number: 1234567 -> "1,234,567"
function Format.comma(n: number): string
	local negative = n < 0
	local s = tostring(math.floor(math.abs(n) + 0.5))
	if #s > 15 then
		return (negative and "-" or "") .. Format.short(math.abs(n))
	end
	local formatted = s
	local count: number
	repeat
		formatted, count = string.gsub(formatted, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return (negative and "-" or "") .. formatted
end

function Format.barrels(n: number): string
	return Format.short(n) .. " bbl"
end

function Format.price(n: number): string
	return string.format("$%.2f", n)
end

function Format.percent(n: number, decimals: number?): string
	local d = decimals or 0
	return string.format("%." .. tostring(d) .. "f%%", n * 100)
end

-- seconds -> "1h 05m", "4m 20s", "35s"
function Format.time(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d = math.floor(seconds / 86400)
	local h = math.floor((seconds % 86400) / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if d > 0 then
		return string.format("%dd %02dh", d, h)
	elseif h > 0 then
		return string.format("%dh %02dm", h, m)
	elseif m > 0 then
		return string.format("%dm %02ds", m, s)
	end
	return string.format("%ds", s)
end

function Format.rate(perSecond: number): string
	return Format.money(perSecond) .. "/s"
end

return Format
