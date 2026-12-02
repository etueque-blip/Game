-- Seasonal Dubai events, weekend events, day/night cycle, limited-time shop
-- rotation and rare vehicle drops in the city.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Events = require(Shared.Config.Events)
local Vehicles = require(Shared.Config.Vehicles)
local Locations = require(Shared.Locations)
local Format = require(Shared.Format)

local Registry = require(script.Parent.Parent.Registry)

local EventService = {}

local season = nil
local weekend = false
local rng = Random.new()
local rare = nil -- { id, model, endsAt, pos }
local moneyRush = nil -- { endsAt }
local nextRushAt = os.time() + rng:NextInteger(480, 900)
local nextRareAt = os.time() + rng:NextInteger(300, 600)

-- Possible rare vehicle drop spots (in the city & around)
local RARE_SPOTS = {
	Vector3.new(-380, Locations.LAND_Y, 40),
	Vector3.new(-560, Locations.LAND_Y, -150),
	Vector3.new(-250, Locations.LAND_Y, -330),
	Vector3.new(-720, Locations.LAND_Y, 330),
	Vector3.new(-940, Locations.LAND_Y, 40),
	Vector3.new(80, Locations.LAND_Y, 40),
	Vector3.new(-500, Locations.LAND_Y, -560),
	Vector3.new(150, Locations.LAND_Y, 650),
}

function EventService.season()
	return season
end

function EventService.isWeekend(): boolean
	return weekend
end

function EventService.moneyRushActive(): boolean
	return moneyRush ~= nil and moneyRush.endsAt > os.time()
end

function EventService.applyMods(mods)
	local function add(bonus)
		if not bonus then
			return
		end
		mods.production += bonus.production or 0
		mods.oilPrice += bonus.oilPrice or 0
		mods.business += bonus.business or 0
		mods.contract += bonus.contract or 0
		if bonus.missionMult then
			mods.missionMult *= bonus.missionMult
		end
		if bonus.discount then
			for cat, d in pairs(bonus.discount) do
				mods.discount[cat] = math.max(mods.discount[cat] or 0, d)
			end
		end
	end
	if season then
		add(season.bonus)
	end
	if weekend then
		add(Events.Weekend.bonus)
	end
	local Market = Registry.MarketService
	if Market then
		mods.productionMult *= Market.productionMult()
		mods.discovery = Market.discoveryActive()
	end
end

-- Seasonal exclusives currently for sale
function EventService.seasonalItems()
	return season and season.exclusives or {}
end

function EventService.limitedItems()
	return Events.limitedAt(os.time())
end

local function publish()
	local limited, endsAt = Events.limitedAt(os.time())
	Registry.GlobalState.set("events", {
		season = season and {
			id = season.id,
			name = season.name,
			icon = season.icon,
			desc = season.desc,
			fireworks = season.fireworks == true,
			exclusives = season.exclusives,
		} or false,
		weekend = weekend and {
			name = Events.Weekend.name,
			icon = Events.Weekend.icon,
			desc = Events.Weekend.desc,
		} or false,
		limited = { items = limited, endsAt = endsAt },
		rare = rare and { id = rare.id, pos = rare.pos, endsAt = rare.endsAt } or false,
		nextRareAt = nextRareAt,
		moneyRush = moneyRush and { endsAt = moneyRush.endsAt } or false,
		nextRushAt = nextRushAt,
	})
end

local function refreshSeason()
	local now = os.time()
	local newSeason = Events.seasonAt(now)
	local newWeekend = Events.isWeekend(now)
	local changed = newSeason ~= season or newWeekend ~= weekend
	if newSeason ~= season and newSeason then
		Registry.PlayerState.notifyAll(newSeason.icon .. " " .. newSeason.name .. " has begun! " .. newSeason.desc, "event")
	end
	if newWeekend and not weekend then
		Registry.PlayerState.notifyAll(Events.Weekend.icon .. " " .. Events.Weekend.name .. "! " .. Events.Weekend.desc, "event")
	end
	season = newSeason
	weekend = newWeekend
	if changed then
		for _, profile in ipairs(Registry.PlayerState.all()) do
			Registry.PlayerState.invalidateMods(profile)
		end
	end
	publish()
end

-- Rare vehicle drops ---------------------------------------------------------
local function clearRare(message: string?)
	if rare and rare.model then
		rare.model:Destroy()
	end
	rare = nil
	nextRareAt = os.time() + rng:NextInteger(Events.RARE_VEHICLE_GAP[1], Events.RARE_VEHICLE_GAP[2])
	if message then
		Registry.PlayerState.notifyAll(message, "event")
	end
	publish()
end

local function spawnRare()
	local id = Vehicles.RarePool[rng:NextInteger(1, #Vehicles.RarePool)]
	local def = Vehicles.ById[id]
	local pos = RARE_SPOTS[rng:NextInteger(1, #RARE_SPOTS)]
	local model = Registry.VehicleService.buildDisplay(id, nil)
	model.Name = "RareVehicleDrop"
	model:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	model.Parent = Workspace

	-- light beam marker
	local beacon = Instance.new("Part")
	beacon.Name = "Beacon"
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CanQuery = false
	beacon.Material = Enum.Material.Neon
	beacon.Color = Color3.fromRGB(255, 215, 80)
	beacon.Transparency = 0.55
	beacon.Shape = Enum.PartType.Cylinder
	beacon.Size = Vector3.new(300, 6, 6)
	beacon.CFrame = CFrame.new(pos + Vector3.new(0, 150, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	beacon.Parent = model

	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Claim " .. def.name
	prompt.ObjectText = "RARE VEHICLE"
	prompt.HoldDuration = 3
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	rare = { id = id, model = model, endsAt = os.time() + Events.RARE_VEHICLE_LIFETIME, pos = pos }
	Registry.PlayerState.notifyAll(
		"🚨 RARE VEHICLE SPOTTED! A " .. def.name .. " worth " .. Format.money(def.price) .. " appeared in Dubai. First to claim it keeps it!",
		"rare"
	)
	publish()

	prompt.Triggered:Connect(function(player)
		if not rare or rare.model ~= model then
			return
		end
		local profile = Registry.PlayerState.get(player)
		if not profile then
			return
		end
		local granted, result = Registry.ShopService.grantVehicle(profile, id, true)
		if granted then
			Registry.PlayerState.notify(player, "🔑 You claimed the " .. def.name .. "! Find it in your Garage.", "success")
		else
			local cash = math.floor(def.price * 0.25)
			Registry.PlayerState.addCash(profile, cash, "rewards")
			Registry.PlayerState.notify(player, (result or "") .. " You received " .. Format.money(cash) .. " instead.", "success")
		end
		clearRare("🏁 " .. player.DisplayName .. " claimed the rare " .. def.name .. "!")
	end)
end

-- Day / night cycle: daytime (6-18h) lasts 14 min, night 6 min.
local function dayNightLoop()
	local DAY_SECONDS = 14 * 60
	local NIGHT_SECONDS = 6 * 60
	local last = os.clock()
	while true do
		task.wait(0.25)
		local now = os.clock()
		local dt = now - last
		last = now
		local t = Lighting.ClockTime
		local isDay = t >= 6 and t < 18
		local speed = 12 / (isDay and DAY_SECONDS or NIGHT_SECONDS)
		Lighting.ClockTime = (t + speed * dt) % 24
	end
end

function EventService.Start()
	refreshSeason()
	task.spawn(dayNightLoop)
	task.spawn(function()
		local lastLimitedWindow = -1
		while true do
			task.wait(15)
			refreshSeason()
			local window = math.floor(os.time() / Events.LIMITED_WINDOW)
			if window ~= lastLimitedWindow then
				if lastLimitedWindow ~= -1 then
					Registry.PlayerState.notifyAll("💎 New limited-time luxury items are in the shop!", "event")
				end
				lastLimitedWindow = window
				publish()
			end
			local now = os.time()
			if moneyRush and now >= moneyRush.endsAt then
				moneyRush = nil
				nextRushAt = now + rng:NextInteger(Events.MONEY_RUSH_GAP[1], Events.MONEY_RUSH_GAP[2])
				Registry.PlayerState.notifyAll("💸 The Double Money Rush is over.", "event")
				publish()
			elseif not moneyRush and now >= nextRushAt then
				moneyRush = { endsAt = now + Events.MONEY_RUSH_DURATION }
				Registry.PlayerState.notifyAll("💸 DOUBLE MONEY RUSH! x2 click & pump income for " .. Format.time(Events.MONEY_RUSH_DURATION) .. " - start clicking!", "rare")
				publish()
			end
			if rare and now >= rare.endsAt then
				clearRare("The rare vehicle drove away unclaimed...")
			elseif not rare and now >= nextRareAt then
				local ok, err = pcall(spawnRare)
				if not ok then
					warn("[EventService] rare spawn failed:", err)
					nextRareAt = now + 300
				end
			end
		end
	end)
end

return EventService
