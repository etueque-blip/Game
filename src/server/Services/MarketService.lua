-- Dynamic global oil prices with random market events.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Events = require(Shared.Config.Events)
local Util = require(Shared.Util)
local Format = require(Shared.Format)

local Registry = require(script.Parent.Parent.Registry)

local MarketService = {}

local rng = Random.new()
local crude = Economy.BASE_CRUDE_PRICE * rng:NextNumber(0.9, 1.1)
local refinedSpread = 1
local history = {}
local refinedHistory = {}
local currentEvent = nil -- { def, endsAt }
local nextEventAt = os.time() + rng:NextInteger(90, 180)

function MarketService.crude(): number
	return crude
end

function MarketService.refined(): number
	return crude * Economy.REFINED_RATIO * refinedSpread
end

function MarketService.price(product: string): number
	if product == "refined" then
		return MarketService.refined()
	end
	return crude
end

function MarketService.event()
	return currentEvent and currentEvent.def or nil
end

function MarketService.productionMult(): number
	local e = currentEvent and currentEvent.def
	return (e and e.productionMult) or 1
end

function MarketService.discoveryActive(): boolean
	local e = currentEvent and currentEvent.def
	return e ~= nil and e.discovery == true
end

local function publish()
	local GlobalState = Registry.GlobalState
	GlobalState.set("market", {
		crude = crude,
		refined = MarketService.refined(),
		history = history,
		refinedHistory = refinedHistory,
		event = currentEvent and {
			id = currentEvent.def.id,
			name = currentEvent.def.name,
			desc = currentEvent.def.desc,
			endsAt = currentEvent.endsAt,
			priceMult = currentEvent.def.priceMult,
		} or false,
		nextEventAt = nextEventAt,
	})
end

local function startEvent()
	local weights = {}
	for i, e in ipairs(Events.MarketEvents) do
		weights[i] = e.weight
	end
	local def = Events.MarketEvents[Util.weightedIndex(weights, rng)]
	local duration = rng:NextInteger(Events.MARKET_EVENT_DURATION[1], Events.MARKET_EVENT_DURATION[2])
	currentEvent = { def = def, endsAt = os.time() + duration }
	Registry.PlayerState.notifyAll("📰 MARKET NEWS: " .. def.name .. " - " .. def.desc, "market")
	for _, profile in ipairs(Registry.PlayerState.all()) do
		Registry.PlayerState.invalidateMods(profile)
	end
end

local function endEvent()
	if currentEvent then
		Registry.PlayerState.notifyAll(
			"📰 " .. currentEvent.def.name .. " is over. Markets are normalising.",
			"market"
		)
	end
	currentEvent = nil
	nextEventAt = os.time() + rng:NextInteger(Events.MARKET_EVENT_GAP[1], Events.MARKET_EVENT_GAP[2])
	for _, profile in ipairs(Registry.PlayerState.all()) do
		Registry.PlayerState.invalidateMods(profile)
	end
end

local function tick()
	local now = os.time()
	if currentEvent and now >= currentEvent.endsAt then
		endEvent()
	elseif not currentEvent and now >= nextEventAt then
		startEvent()
	end

	-- Mean-reverting random walk toward the (event-adjusted) target price
	local target = Economy.BASE_CRUDE_PRICE * (currentEvent and currentEvent.def.priceMult or 1)
	local noise = rng:NextNumber(-1, 1) + rng:NextNumber(-1, 1) -- triangular noise
	crude += (target - crude) * 0.06 + noise * 1.1
	crude = math.clamp(crude, Economy.PRICE_MIN, Economy.PRICE_MAX)
	refinedSpread = math.clamp(refinedSpread + rng:NextNumber(-0.012, 0.012), 0.94, 1.06)

	table.insert(history, math.floor(crude * 100) / 100)
	table.insert(refinedHistory, math.floor(MarketService.refined() * 100) / 100)
	while #history > Economy.PRICE_HISTORY do
		table.remove(history, 1)
	end
	while #refinedHistory > Economy.PRICE_HISTORY do
		table.remove(refinedHistory, 1)
	end
	publish()
end

function MarketService.Start()
	-- pre-fill some history so the chart is not empty on server start
	for _ = 1, 40 do
		crude += (Economy.BASE_CRUDE_PRICE - crude) * 0.06 + rng:NextNumber(-1.5, 1.5)
		table.insert(history, math.floor(crude * 100) / 100)
		table.insert(refinedHistory, math.floor(MarketService.refined() * 100) / 100)
	end
	publish()
	task.spawn(function()
		while true do
			task.wait(Economy.PRICE_TICK)
			local ok, err = pcall(tick)
			if not ok then
				warn("[MarketService] tick error:", err)
			end
		end
	end)
end

MarketService.formatPrice = Format.price

return MarketService
