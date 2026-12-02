-- My Garage & Estates: spawn owned vehicles, paint them, sell them, and
-- manage owned properties and bodyguards.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Vehicles = require(Shared.Config.Vehicles)
local Properties = require(Shared.Config.Properties)
local Paints = require(Shared.Config.Paints)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Window = require(UI.Window)
local State = require(UI.Parent.State)

local CLASS_ICON = { car = "🏎️", heli = "🚁", jet = "🛩️", yacht = "🛥️" }
local selectedVehicle = nil

local function ownedVehicles(data)
	local list = {}
	for _, def in ipairs(Vehicles.List) do
		if data.vehicles[def.id] then
			table.insert(list, def)
		end
	end
	return list
end

local function buildVehicles(container)
	local scroll = Kit.scroll(container)
	local top = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 0 })
	local summary = Kit.text(top, "", 15, Theme.muted, Theme.bold, { Size = UDim2.new(1, -170, 1, 0) })
	local despawn = Kit.button(top, "Return vehicle", {
		size = UDim2.fromOffset(160, 34),
		color = Theme.cardHover,
		onClick = function()
			State.act("DespawnVehicle")
		end,
	})
	despawn.AnchorPoint = Vector2.new(1, 0.5)
	despawn.Position = UDim2.new(1, 0, 0.5, 0)
	local listFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	Kit.list(listFrame, 8)
	local sig = nil
	local cards = {}
	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		local owned = ownedVehicles(data)
		local ids = {}
		for _, def in ipairs(owned) do
			table.insert(ids, def.id)
		end
		local newSig = table.concat(ids, ",")
		if newSig ~= sig then
			sig = newSig
			for _, c in ipairs(cards) do
				c.frame:Destroy()
			end
			cards = {}
			for i, def in ipairs(owned) do
				local id = def.id
				local card = Kit.item(listFrame, {
					order = i,
					icon = CLASS_ICON[def.class],
					title = def.name,
					desc = def.desc,
					button = "🔑 Spawn",
					button2 = "🎨 Paint",
					onClick = function()
						State.act("SpawnVehicle", { id = id })
						Window.close()
					end,
					onClick2 = function()
						selectedVehicle = id
						Window.open("assets", "paint")
					end,
				})
				card.def = def
				local canSell = def.source ~= "starter" and def.source ~= "reward"
				if canSell then
					card.sell = Kit.button(card.right, "Sell " .. Format.money(def.price * Vehicles.RESALE_RATE), {
						size = UDim2.new(1, 0, 0, 22),
						textSize = 12,
						color = Theme.red,
						layoutOrder = 3,
						onClick = function()
							State.act("SellVehicle", { id = id })
						end,
					})
					card.button.Size = UDim2.new(1, 0, 0, 30)
					card.button2.Size = UDim2.new(1, 0, 0, 24)
				end
				cards[i] = card
			end
		end
		summary.Text = string.format("🚗 %d vehicles · 🅿️ cars %d/%d garage spaces", #owned, calc.carCount, calc.garageCapacity)
		for _, card in ipairs(cards) do
			local paintId = data.paints[card.def.id]
			local paint = paintId and Paints.ById[paintId]
			card.info.Text = string.format("Top speed %d · paint: %s", card.def.speed, paint and paint.name or "Factory")
		end
	end
end

local function buildPaint(container)
	local scroll = Kit.scroll(container)
	local picker = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 0 })
	local label = Kit.text(picker, "", 18, Theme.gold, Theme.black, {
		Size = UDim2.new(1, -120, 1, 0),
		Position = UDim2.fromOffset(60, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local function cycle(dir: number)
		local owned = ownedVehicles(State.data)
		if #owned == 0 then
			return
		end
		local index = 1
		for i, def in ipairs(owned) do
			if def.id == selectedVehicle then
				index = i
			end
		end
		index = ((index - 1 + dir) % #owned) + 1
		selectedVehicle = owned[index].id
		Window.refresh()
	end
	Kit.button(picker, "◀", { size = UDim2.fromOffset(50, 40), color = Theme.cardHover, onClick = function()
		cycle(-1)
	end })
	local nextBtn = Kit.button(picker, "▶", { size = UDim2.fromOffset(50, 40), color = Theme.cardHover, onClick = function()
		cycle(1)
	end })
	nextBtn.AnchorPoint = Vector2.new(1, 0)
	nextBtn.Position = UDim2.fromScale(1, 0)

	local grid = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	Kit.new("UIGridLayout", { CellSize = UDim2.fromOffset(190, 70), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local swatches = {}
	for i, paint in ipairs(Paints.List) do
		local b = Kit.button(grid, paint.name, {
			layoutOrder = i,
			color = paint.color or Theme.card,
			textSize = 14,
			onClick = function()
				if selectedVehicle then
					State.act("SetPaint", { vehicle = selectedVehicle, paint = paint.id })
				end
			end,
		})
		b.TextStrokeTransparency = 0.3
		b.TextColor3 = Color3.new(1, 1, 1)
		swatches[paint.id] = b
	end
	Kit.text(scroll, "🔒 Gold, Chrome, Diamond and Royal finishes unlock as rank rewards.", 13, Theme.muted, Theme.font, { LayoutOrder = 2 })
	return function()
		local data = State.data
		if not data then
			return
		end
		local owned = ownedVehicles(data)
		if not selectedVehicle or not data.vehicles[selectedVehicle] then
			selectedVehicle = owned[1] and owned[1].id or nil
		end
		local def = selectedVehicle and Vehicles.ById[selectedVehicle]
		label.Text = def and (CLASS_ICON[def.class] .. " " .. def.name) or "No vehicles"
		local current = selectedVehicle and data.paints[selectedVehicle] or "factory"
		for _, paint in ipairs(Paints.List) do
			local b = swatches[paint.id]
			local unlocked = paint.free or data.unlockedPaints[paint.id]
			local text = paint.name
			if not unlocked then
				text = "🔒 " .. text
			elseif paint.id == current then
				text = "✅ " .. text
			end
			Kit.setButton(b, text, unlocked == true, paint.color or Theme.card)
			b.TextColor3 = Color3.new(1, 1, 1)
		end
	end
end

local function buildEstates(container)
	local scroll = Kit.scroll(container)
	local updaters = {}
	local order = 1
	for _, kind in ipairs({ "mansion", "penthouse", "island" }) do
		Kit.header(scroll, Properties.KindInfo[kind].icon .. " " .. Properties.KindInfo[kind].label, order)
		order += 1
		for _, def in ipairs(Properties.List) do
			if def.kind == kind then
				local card = Kit.item(scroll, {
					order = order,
					icon = Properties.KindInfo[kind].icon,
					title = def.name,
					desc = def.desc,
					button = "Travel",
					button2 = "Display",
					onClick = function()
						State.act("Travel", { id = kind })
						Window.close()
					end,
					onClick2 = function()
						State.act("SetActiveProperty", { id = def.id })
					end,
				})
				order += 1
				table.insert(updaters, function()
					local data = State.data
					local owns = data.properties[def.id] == true
					card.frame.Visible = owns
					local active = data.active[kind]
					local isActive = active == def.id or (active == "" and Properties.best(data.properties, kind) == def)
					card.info.Text = isActive and "⭐ On display" or "Owned"
					Kit.setButton(card.button2, isActive and "Displayed" or "Display", not isActive)
				end)
			end
		end
	end
	Kit.header(scroll, "🕶️ Personal Security", order)
	local guards = Kit.item(scroll, {
		order = order + 1,
		icon = "🕶️",
		title = "Bodyguards",
		button = "Toggle",
		onClick = function()
			State.act("ToggleBodyguards")
		end,
	})
	local empty = Kit.text(scroll, "You don't own any properties yet. Visit the Luxury Shop or the Palm Real Estate office!", 14, Theme.muted, Theme.font, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 36) })
	return function()
		local data = State.data
		if not data then
			return
		end
		local any = false
		for _, def in ipairs(Properties.List) do
			if data.properties[def.id] and (def.kind == "mansion" or def.kind == "penthouse" or def.kind == "island") then
				any = true
			end
		end
		empty.Visible = not any
		for _, u in ipairs(updaters) do
			u()
		end
		local sec = Properties.best(data.properties, "security")
		local garage = Properties.best(data.properties, "garage")
		guards.desc.Text = sec and (sec.name .. " · " .. sec.guards .. " guard(s) · -" .. math.floor(sec.protection * 100) .. "% oil theft") or "Hire personal security in the Luxury Shop (Services)."
		guards.info.Text = (garage and ("🅿️ " .. garage.name .. " · ") or "") .. (data.bodyguards and "Guards on duty" or "Guards off duty")
		Kit.setButton(guards.button, data.bodyguards and "Dismiss guards" or "Call guards", sec ~= nil)
	end
end

return {
	id = "assets",
	title = "My Garage & Estates",
	icon = "🚗",
	tabs = {
		{ id = "vehicles", label = "Vehicles", build = buildVehicles },
		{ id = "paint", label = "Paint Shop", build = buildPaint },
		{ id = "estates", label = "Estates", build = buildEstates },
	},
}
