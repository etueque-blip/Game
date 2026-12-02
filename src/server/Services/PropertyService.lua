-- Builds each player's mansion (Palm lot), private island estate and
-- penthouse floor, plus garage showrooms. Handles visiting and stars.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Properties = require(Shared.Config.Properties)
local Vehicles = require(Shared.Config.Vehicles)
local Locations = require(Shared.Locations)

local World = script.Parent.Parent.World
local Kit = require(Shared.Models.ModelKit)
local PropertyModels = require(World.PropertyModels)
local VehicleModels = require(Shared.Models.VehicleModels)

local Registry = require(script.Parent.Parent.Registry)

local PropertyService = {}

local slots = {} -- [index] = { mansionFolder, islandFolder, penthouseFolder, sigs, signLabel, starPrompt }

local function displayed(data, kind: string)
	local chosen = data.active[kind]
	if chosen and chosen ~= "" and data.properties[chosen] then
		return Properties.ById[chosen]
	end
	return Properties.best(data.properties, kind)
end

local function buildSlot(index: number, parent: Instance)
	local lot = Locations.mansionLotCFrame(index)
	local folder = Kit.model("Estate_" .. index, parent)
	local mansion = Kit.model("Mansion", folder)
	local island = Kit.model("Island", folder)
	local penthouse = Kit.model("Penthouse", folder)
	local garage = Kit.model("Garage", folder)
	local post, label = PropertyModels.lotSign(folder, lot, "LOT " .. index .. " · AVAILABLE")
	local starPrompt = Kit.prompt(post, "Give a ⭐", "Mansion", { distance = 14 })
	starPrompt.Enabled = false
	starPrompt.Triggered:Connect(function(player)
		local owner = slots[index].owner
		if owner then
			Registry.Actions.run(player, "StarMansion", { userId = owner.userId })
		end
	end)
	-- island sign
	local islandCF = Locations.islandCFrame(index)
	local _, islandLabel = PropertyModels.lotSign(folder, islandCF * CFrame.new(0, 0, -20), "ISLAND " .. index .. " · FOR SALE")
	slots[index] = {
		lot = lot,
		mansion = mansion,
		island = island,
		penthouse = penthouse,
		garage = garage,
		label = label,
		islandLabel = islandLabel,
		starPrompt = starPrompt,
		sigs = {},
		owner = nil,
	}
end

-- Terrain water pools ------------------------------------------------------------------
local function carvePools(list)
	local terrain = Workspace.Terrain
	for _, p in ipairs(list) do
		local basin = p.cf * CFrame.new(0, -2, 0)
		terrain:FillBlock(basin * CFrame.new(0, 1.5, 0), p.size + Vector3.new(0, 3, 0), Enum.Material.Air)
		terrain:FillBlock(basin, p.size, Enum.Material.Water)
	end
end

local function refillPools(list)
	local terrain = Workspace.Terrain
	for _, p in ipairs(list or {}) do
		terrain:FillBlock(p.cf * CFrame.new(0, -2, 0), p.size + Vector3.new(2, 0, 2), Enum.Material.Sand)
	end
end

local function takePools()
	local list = PropertyModels.pendingPools
	PropertyModels.pendingPools = {}
	return list
end

local function clearSlot(slot)
	refillPools(slot.pools and slot.pools.mansion)
	refillPools(slot.pools and slot.pools.island)
	slot.pools = {}
	slot.mansion:ClearAllChildren()
	slot.island:ClearAllChildren()
	slot.penthouse:ClearAllChildren()
	slot.garage:ClearAllChildren()
	slot.sigs = {}
	slot.owner = nil
	slot.starPrompt.Enabled = false
end

function PropertyService.refresh(profile)
	local index = profile.rt.plotIndex
	local slot = index and slots[index]
	if not slot then
		return
	end
	slot.owner = profile
	local data = profile.data
	local name = profile.player.DisplayName

	-- Mansion
	local mansion = displayed(data, "mansion")
	local mSig = mansion and mansion.id or "none"
	if slot.sigs.mansion ~= mSig then
		slot.sigs.mansion = mSig
		slot.mansion:ClearAllChildren()
		slot.pools = slot.pools or {}
		refillPools(slot.pools.mansion)
		slot.pools.mansion = nil
		if mansion then
			takePools()
			PropertyModels.mansion(slot.mansion, slot.lot, mansion.tier, true)
			slot.pools.mansion = takePools()
			carvePools(slot.pools.mansion)
		end
	end
	slot.starPrompt.Enabled = mansion ~= nil
	if mansion then
		slot.label.Text = string.format("%s'S %s\n⭐ %d", string.upper(name), string.upper(mansion.name), data.stars or 0)
	else
		slot.label.Text = "LOT " .. index .. " · RESERVED FOR " .. string.upper(name)
	end

	-- Garage showroom (cars on display at the mansion)
	local garageDef = Properties.best(data.properties, "garage")
	local cars = {}
	if garageDef and mansion then
		for _, v in ipairs(Vehicles.List) do
			if v.class == "car" and data.vehicles[v.id] then
				table.insert(cars, v.id)
			end
		end
	end
	local shown = {}
	for i = 1, math.min(6, #cars) do
		shown[i] = cars[#cars - i + 1] .. ":" .. tostring(data.paints[cars[#cars - i + 1]])
	end
	local gSig = table.concat(shown, ",")
	if slot.sigs.garage ~= gSig then
		slot.sigs.garage = gSig
		slot.garage:ClearAllChildren()
		if #shown > 0 then
			local _, spots = PropertyModels.garageBays(slot.garage, slot.lot, #shown)
			for i = 1, #shown do
				local id = cars[#cars - i + 1]
				local model = VehicleModels.build(id, data.paints[id], true, "lite")
				VehicleModels.placeOn(model, spots[i])
				model.Parent = slot.garage
			end
		end
	end

	-- Island estate
	local island = displayed(data, "island")
	local iSig = island and island.id or "none"
	if slot.sigs.island ~= iSig then
		slot.sigs.island = iSig
		slot.island:ClearAllChildren()
		slot.pools = slot.pools or {}
		refillPools(slot.pools.island)
		slot.pools.island = nil
		if island then
			takePools()
			PropertyModels.islandEstate(slot.island, Locations.islandCFrame(index), island.tier)
			slot.pools.island = takePools()
			carvePools(slot.pools.island)
		end
	end
	slot.islandLabel.Text = island and (string.upper(name) .. "'S " .. string.upper(island.name)) or ("ISLAND " .. index .. " · FOR SALE")

	-- Penthouse interior
	local penthouse = displayed(data, "penthouse")
	local pSig = penthouse and penthouse.id or "none"
	if slot.sigs.penthouse ~= pSig then
		slot.sigs.penthouse = pSig
		slot.penthouse:ClearAllChildren()
		if penthouse then
			PropertyModels.penthouse(slot.penthouse, Locations.penthouseFloorCFrame(index), penthouse.tier, Locations.PENTHOUSE_SIZE)
		end
	end
end

-- Spawn points ------------------------------------------------------------------------
-- kind: "mansion" | "island" | "penthouse"
function PropertyService.spawnFor(profile, kind: string): CFrame?
	local index = profile.rt.plotIndex
	if not index or not displayed(profile.data, kind) then
		return nil
	end
	if kind == "mansion" then
		local lot = Locations.mansionLotCFrame(index)
		local p = (lot * CFrame.new(0, 3, -26)).Position
		return CFrame.lookAt(p, (lot * CFrame.new(0, 3, 0)).Position)
	elseif kind == "island" then
		local cf = Locations.islandCFrame(index)
		local p = (cf * CFrame.new(0, 3, -30)).Position
		return CFrame.lookAt(p, cf.Position + Vector3.new(0, 3, 0))
	else
		local floor = Locations.penthouseFloorCFrame(index)
		return floor * CFrame.new(0, 3, 8)
	end
end

function PropertyService.hasProperty(profile, kind: string): boolean
	return displayed(profile.data, kind) ~= nil
end

function PropertyService.Start()
	local folder = Kit.folder("Estates", Workspace:WaitForChild("World"))
	for i = 1, Locations.MAX_PLOTS do
		buildSlot(i, folder)
	end
	Registry.PlayerState.ProfileLoaded:Connect(function(_player, profile)
		task.defer(PropertyService.refresh, profile)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		for i, slot in pairs(slots) do
			if slot.owner and slot.owner.player == player then
				clearSlot(slot)
				slot.label.Text = "LOT " .. i .. " · AVAILABLE"
				slot.islandLabel.Text = "ISLAND " .. i .. " · FOR SALE"
			end
		end
	end)
	-- keep star counts on signs fresh
	task.spawn(function()
		while true do
			task.wait(10)
			for _, profile in ipairs(Registry.PlayerState.all()) do
				pcall(PropertyService.refresh, profile)
			end
		end
	end)
end

return PropertyService
