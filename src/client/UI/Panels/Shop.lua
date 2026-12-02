-- Luxury Shop: cars, helicopters, jets, yachts, properties, services,
-- seasonal exclusives and the limited-time rotation.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Vehicles = require(Shared.Config.Vehicles)
local Properties = require(Shared.Config.Properties)
local Ranks = require(Shared.Config.Ranks)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local VehicleModels = require(Shared.Models.VehicleModels)
local PropertyModels = require(Shared.Models.PropertyModels)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)

local CLASS_ICON = { car = "🏎️", heli = "🚁", jet = "🛩️", yacht = "🛥️" }

local function priceText(base: number, final: number): string
	if final < base then
		return string.format("<s>%s</s> %s", Format.money(base), Format.money(final))
	end
	return Format.money(final)
end

local function vehicleCard(parent, def, order: number)
	local card = Kit.item(parent, {
		order = order,
		icon = CLASS_ICON[def.class],
		preview = function()
			return VehicleModels.build(def.id, nil, true, "lite")
		end,
		height = 110,
		title = def.name,
		desc = def.desc,
		button = "Buy",
		onClick = function()
			State.act("BuyVehicle", { id = def.id })
		end,
	})
	card.title.TextColor3 = def.source == "limited" and Theme.purple or (def.source == "seasonal" and Theme.orange or Theme.text)
	return function()
		local data, calc = State.data, State.calc
		local owned = data.vehicles[def.id]
		local price = Formulas.discountedPrice(def.price, def.class, calc.mods)
		local stats = string.format("Top speed %d · %s", def.speed, priceText(def.price, price))
		card.info.Text = stats
		if owned then
			Kit.setButton(card.button, "✅ Owned", false)
		elseif data.rank < def.rank then
			Kit.setButton(card.button, "Rank: " .. Ranks.get(def.rank).name, false)
		elseif def.class == "car" and calc.carCount >= calc.garageCapacity then
			Kit.setButton(card.button, "Garage full", false)
		else
			Kit.setButton(card.button, "Buy " .. Format.money(price), data.cash >= price)
		end
	end
end

local function buildClass(class: string)
	return function(container)
		local scroll = Kit.scroll(container)
		local note = Kit.text(scroll, "", 14, Theme.muted, Theme.bold, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 22) })
		local updaters = {}
		local order = 1
		for _, def in ipairs(Vehicles.List) do
			if def.class == class and (def.source == "shop" or def.source == "reward") then
				if def.source == "shop" then
					table.insert(updaters, vehicleCard(scroll, def, order))
				else
					-- reward vehicles are shown as goals
					local card = Kit.item(scroll, {
						order = order,
						icon = "🎁",
						title = def.name,
						desc = def.desc,
						button = "Reward",
					})
					card.title.TextColor3 = Theme.gold
					table.insert(updaters, function()
						local data = State.data
						card.info.Text = "Free reward at " .. Ranks.get(def.rank).name .. " rank"
						Kit.setButton(card.button, data.vehicles[def.id] and "✅ Owned" or "Rank reward", false)
					end)
				end
				order += 1
			end
		end
		return function()
			if not State.data then
				return
			end
			local calc = State.calc
			if class == "car" then
				note.Text = string.format("🅿️ Garage: %d / %d cars · upgrade under Services", calc.carCount, calc.garageCapacity)
			elseif class == "yacht" then
				note.Text = "⚓ Yachts launch at the Marina, the port or the Palm."
			elseif class == "jet" then
				note.Text = "🛫 Jets take off from Dubai International. Climb with E/Q (R1/L1)."
			else
				note.Text = "🚁 Helicopters take off anywhere with open sky. Climb with E/Q (R1/L1)."
			end
			for _, u in ipairs(updaters) do
				u()
			end
		end
	end
end

local function propertyCard(parent, def, order: number)
	local icon = Properties.KindInfo[def.kind].icon
	local builder = nil
	if def.kind == "mansion" then
		builder = function()
			local m = PropertyModels.mansion(nil, CFrame.new(), def.tier, true)
			PropertyModels.pendingPools = {}
			return m
		end
	elseif def.kind == "island" then
		builder = function()
			local m = PropertyModels.islandEstate(nil, CFrame.new(), def.tier)
			PropertyModels.pendingPools = {}
			return m
		end
	end
	local card = Kit.item(parent, {
		order = order,
		icon = icon,
		preview = builder,
		height = builder and 110 or nil,
		title = def.name,
		desc = def.desc,
		button = "Buy",
		onClick = function()
			State.act("BuyProperty", { id = def.id })
		end,
	})
	return function()
		local data, calc = State.data, State.calc
		local price = Formulas.discountedPrice(def.price, "property", calc.mods)
		card.info.Text = priceText(def.price, price) .. "  ·  " .. Ranks.get(def.rank).name
		if data.properties[def.id] then
			Kit.setButton(card.button, "✅ Owned", false)
		elseif data.rank < def.rank then
			Kit.setButton(card.button, "Rank: " .. Ranks.get(def.rank).name, false)
		else
			local enabled = data.cash >= price
			if def.kind == "garage" or def.kind == "security" then
				local best = Properties.best(data.properties, def.kind)
				if def.tier ~= (best and best.tier or 0) + 1 then
					Kit.setButton(card.button, "Buy previous tier", false)
					return
				end
			end
			Kit.setButton(card.button, "Buy " .. Format.money(price), enabled)
		end
	end
end

local function buildProperties(kinds)
	return function(container)
		local scroll = Kit.scroll(container)
		local updaters = {}
		local order = 1
		for _, kind in ipairs(kinds) do
			Kit.header(scroll, Properties.KindInfo[kind].icon .. " " .. Properties.KindInfo[kind].label, order)
			order += 1
			for _, def in ipairs(Properties.List) do
				if def.kind == kind then
					table.insert(updaters, propertyCard(scroll, def, order))
					order += 1
				end
			end
		end
		return function()
			if not State.data then
				return
			end
			for _, u in ipairs(updaters) do
				u()
			end
		end
	end
end

local function buildLimited(container)
	local scroll = Kit.scroll(container)
	local limitedHeader = Kit.header(scroll, "", 0)
	local limitedFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	Kit.list(limitedFrame, 8)
	local seasonHeader = Kit.header(scroll, "", 2)
	local seasonFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3 })
	Kit.list(seasonFrame, 8)
	Kit.header(scroll, "🚨 Rare vehicles", 4)
	Kit.text(scroll, "Rare vehicles can't be bought: they appear around Dubai during Rare Vehicle Events (first to claim keeps it) and in Day-7 Royal Crates.", 14, Theme.muted, Theme.font, {
		LayoutOrder = 5,
		Size = UDim2.new(1, 0, 0, 40),
	})
	local updaters = {}
	local sig = nil
	return function()
		local calc = State.calc
		if not State.data then
			return
		end
		local shop = calc.shop or { limited = {}, seasonal = {} }
		local newSig = table.concat(shop.limited, ",") .. "|" .. table.concat(shop.seasonal, ",")
		if newSig ~= sig then
			sig = newSig
			updaters = {}
			for _, child in ipairs(limitedFrame:GetChildren()) do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			for _, child in ipairs(seasonFrame:GetChildren()) do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			for i, id in ipairs(shop.limited) do
				local def = Vehicles.ById[id]
				if def then
					table.insert(updaters, vehicleCard(limitedFrame, def, i))
				end
			end
			for i, id in ipairs(shop.seasonal) do
				local def = Vehicles.ById[id]
				if def then
					table.insert(updaters, vehicleCard(seasonFrame, def, i))
				end
			end
		end
		limitedHeader.Text = "💎 Limited-Time Luxury · rotates in " .. Format.time((shop.limitedEndsAt or State.now()) - State.now())
		local events = State.global.events
		if events and events.season then
			seasonHeader.Text = events.season.icon .. " " .. events.season.name .. " exclusives"
		else
			seasonHeader.Text = "🗓️ No seasonal event right now - check back soon!"
		end
		for _, u in ipairs(updaters) do
			u()
		end
	end
end

return {
	id = "shop",
	title = "Luxury Shop",
	icon = "💎",
	tabs = {
		{ id = "car", label = "🏎️ Supercars", build = buildClass("car") },
		{ id = "heli", label = "🚁 Helicopters", build = buildClass("heli") },
		{ id = "jet", label = "🛩️ Jets", build = buildClass("jet") },
		{ id = "yacht", label = "🛥️ Yachts", build = buildClass("yacht") },
		{ id = "properties", label = "🏰 Properties", build = buildProperties({ "mansion", "penthouse", "island" }) },
		{ id = "services", label = "🕶️ Services", build = buildProperties({ "garage", "security" }) },
		{ id = "limited", label = "💎 Limited", build = buildLimited },
	},
}
