-- Luxury Shop: vehicles, properties, garages, personal security, seasonal
-- and limited-time items, paint jobs and resale.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Vehicles = require(Shared.Config.Vehicles)
local Properties = require(Shared.Config.Properties)
local Paints = require(Shared.Config.Paints)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local VehicleModels = require(script.Parent.Parent.World.VehicleModels)
local Registry = require(script.Parent.Parent.Registry)

local ShopService = {}

local BIG_PURCHASE = 1_000_000_000

local function ps()
	return Registry.PlayerState
end

-- Is a vehicle currently purchasable, and at what price?
function ShopService.vehicleOffer(profile, id: string)
	local def = Vehicles.ById[id]
	if not def then
		return nil, "Unknown vehicle"
	end
	local mods = ps().mods(profile)
	local available = false
	if def.source == "shop" then
		available = true
	elseif def.source == "seasonal" then
		available = table.find(Registry.EventService.seasonalItems(), id) ~= nil
	elseif def.source == "limited" then
		local items = Registry.EventService.limitedItems()
		available = table.find(items, id) ~= nil
	end
	if not available then
		return nil, "This vehicle is not for sale right now"
	end
	return Formulas.discountedPrice(def.price, def.class, mods), nil
end

-- Gives a vehicle for free (rewards, rare drops, crates).
-- Returns ok, message.
function ShopService.grantVehicle(profile, id: string, respectGarage: boolean?)
	local def = Vehicles.ById[id]
	local data = profile.data
	if not def then
		return false, "Unknown vehicle."
	end
	if data.vehicles[id] then
		return false, "You already own the " .. def.name .. "."
	end
	if respectGarage and def.class == "car" and Formulas.ownedCarCount(data) >= Formulas.garageCapacity(data) then
		return false, "Your garage is full."
	end
	data.vehicles[id] = true
	data.assetValue += def.price
	ps().markDirty(profile)
	Registry.PropertyService.refresh(profile)
	return true, nil
end

local function registerActions()
	local Actions = Registry.Actions

	Actions.register("BuyVehicle", function(player, profile, payload)
		local id = Actions.str(payload.id, 30)
		local def = id and Vehicles.ById[id]
		if not def then
			return false, "Unknown vehicle"
		end
		local data = profile.data
		if data.vehicles[id] then
			return false, "You already own this"
		end
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		local price, err = ShopService.vehicleOffer(profile, id)
		if not price then
			return false, err
		end
		if def.class == "car" and Formulas.ownedCarCount(data) >= Formulas.garageCapacity(data) then
			return false, "Garage full! Buy a bigger private garage or sell a car."
		end
		if not ps().spend(profile, price, "luxury vehicles", true) then
			return false, "Not enough cash (" .. Format.money(price) .. ")"
		end
		data.vehicles[id] = true
		ps().progress(profile, "upgrades", 1)
		Registry.PropertyService.refresh(profile)
		if price >= BIG_PURCHASE then
			ps().notifyAll("💎 " .. player.DisplayName .. " just bought the " .. def.name .. "!", "event")
		end
		return true, "You bought the " .. def.name .. "! Spawn it from My Garage."
	end)

	Actions.register("BuyProperty", function(player, profile, payload)
		local id = Actions.str(payload.id, 30)
		local def = id and Properties.ById[id]
		if not def then
			return false, "Unknown property"
		end
		local data = profile.data
		if data.properties[id] then
			return false, "You already own this"
		end
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		-- garages & security must be bought in order
		if def.kind == "garage" or def.kind == "security" then
			local best = Properties.best(data.properties, def.kind)
			local currentTier = best and best.tier or 0
			if def.tier ~= currentTier + 1 then
				return false, "Upgrade to the previous tier first"
			end
		end
		local price = Formulas.discountedPrice(def.price, "property", ps().mods(profile))
		if not ps().spend(profile, price, "properties", true) then
			return false, "Not enough cash (" .. Format.money(price) .. ")"
		end
		data.properties[id] = true
		ps().progress(profile, "upgrades", 1)
		Registry.PropertyService.refresh(profile)
		Registry.BodyguardService.refresh(profile)
		if price >= BIG_PURCHASE then
			ps().notifyAll("🏰 " .. player.DisplayName .. " just bought the " .. def.name .. "!", "event")
		end
		local hint = ""
		if def.kind == "mansion" or def.kind == "island" or def.kind == "penthouse" then
			hint = " Travel there from the Travel menu."
		end
		return true, "You now own the " .. def.name .. "!" .. hint
	end)

	Actions.register("SellVehicle", function(_player, profile, payload)
		local id = Actions.str(payload.id, 30)
		local def = id and Vehicles.ById[id]
		local data = profile.data
		if not def or not data.vehicles[id] then
			return false, "You don't own this vehicle"
		end
		if def.source == "starter" or def.source == "reward" then
			return false, "Gifted vehicles can't be sold"
		end
		local active = Registry.VehicleService.active(profile.player)
		if active and active.id == id then
			Registry.VehicleService.despawn(profile.player)
		end
		data.vehicles[id] = nil
		data.paints[id] = nil
		local value = math.floor(def.price * Vehicles.RESALE_RATE)
		ps().removeAsset(profile, def.price)
		ps().addCash(profile, value, "asset sales", false)
		Registry.PropertyService.refresh(profile)
		return true, "Sold the " .. def.name .. " for " .. Format.money(value)
	end)

	Actions.register("SetPaint", function(player, profile, payload)
		local id = Actions.str(payload.vehicle, 30)
		local paintId = Actions.str(payload.paint, 20)
		local def = id and Vehicles.ById[id]
		local paint = paintId and Paints.ById[paintId]
		local data = profile.data
		if not def or not paint or not data.vehicles[id] then
			return false, "Invalid paint job"
		end
		if not paint.free and not data.unlockedPaints[paintId] then
			return false, "Unlock " .. paint.name .. " by ranking up"
		end
		data.paints[id] = paintId ~= "factory" and paintId or nil
		local active = Registry.VehicleService.active(player)
		if active and active.id == id then
			VehicleModels.applyPaint(active.model, def, data.paints[id])
		end
		Registry.PropertyService.refresh(profile)
		return true, def.name .. " painted " .. paint.name
	end)

	Actions.register("SetActiveProperty", function(_player, profile, payload)
		local id = Actions.str(payload.id, 30)
		local def = id and Properties.ById[id]
		local data = profile.data
		if not def or not data.properties[id] then
			return false, "You don't own this property"
		end
		if def.kind ~= "mansion" and def.kind ~= "penthouse" and def.kind ~= "island" then
			return false, "Nothing to display"
		end
		data.active[def.kind] = id
		Registry.PropertyService.refresh(profile)
		return true, def.name .. " is now on display"
	end)

	Actions.register("ToggleBodyguards", function(_player, profile)
		profile.data.bodyguards = not profile.data.bodyguards
		Registry.BodyguardService.refresh(profile)
		return true, profile.data.bodyguards and "Bodyguards on duty" or "Bodyguards dismissed for now"
	end)
end

local function snapshotHook(_profile, snap)
	local limited, endsAt = Registry.EventService.limitedItems()
	snap.calc.shop = {
		limited = limited,
		limitedEndsAt = endsAt,
		seasonal = Registry.EventService.seasonalItems(),
	}
end

function ShopService.Start()
	registerActions()
	Registry.PlayerState.addSnapshotHook(snapshotHook)
end

return ShopService
