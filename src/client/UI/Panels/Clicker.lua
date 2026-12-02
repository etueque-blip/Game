-- Oil Rush panel: click power upgrades, automatic extractors, money
-- boosts & VIP, and achievements.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Clicker = require(Shared.Config.Clicker)
local Achievements = require(Shared.Config.Achievements)
local Ranks = require(Shared.Config.Ranks)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Window = require(UI.Window)
local State = require(UI.Parent.State)

local function buildPower(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)
	local upgrade = Kit.item(scroll, {
		order = 1,
		icon = "⛏️",
		title = "Click Power",
		button = "Upgrade",
		height = 96,
		onClick = function()
			State.act("ClickUpgrade")
		end,
	})
	Kit.header(scroll, "📈 Click levels", 2)
	local rows = {}
	for i, level in ipairs(Clicker.Levels) do
		rows[i] = Kit.item(scroll, {
			order = 2 + i,
			icon = i <= 3 and "🛢️" or (i <= 5 and "💰" or "💎"),
			title = "Level " .. i .. " · " .. Format.money(level.value) .. " per click",
			desc = level.cost > 0 and ("Upgrade price " .. Format.money(level.cost)) or "Starting level",
			buttons = 0,
			height = 80, -- title + one desc line + status line without overlap
		})
	end
	Kit.header(scroll, "✖️ Multiplier rules", 20)
	Kit.text(scroll, table.concat({
		"• Money boosts (2x / 5x / 10x): only one runs at a time - the strongest wins, the same boost extends its timer (max 1 hour).",
		string.format("• VIP: x%g click & pump income and +%d%% on ALL income. Unlocked by owning Personal Security (Luxury Shop → Services).", Clicker.VIP_MULT, Clicker.VIP_INCOME_BONUS * 100),
		string.format("• 💸 Double Money Rush events: x%d for everyone on the server.", Clicker.EVENT_MULT),
		string.format("• Total click & pump multiplier is capped at x%d.", Clicker.MAX_MULT),
		string.format("• The server counts up to %d clicks per second - auto-clickers gain nothing extra.", Clicker.MAX_CPS),
	}, "\n"), 14, Theme.text, Theme.font, { LayoutOrder = 21, AutomaticSize = Enum.AutomaticSize.Y })
	return function()
		local data, calc = State.data, State.calc
		if not data or not calc.clicker then
			return
		end
		local c = calc.clicker
		stats[1].caption.Text = "PER CLICK"
		stats[1].value.Text = Format.money(c.value)
		stats[2].caption.Text = "MULTIPLIER"
		stats[2].value.Text = string.format("x%g", math.floor(c.mult * 10) / 10)
		stats[3].caption.Text = "TOTAL CLICKS"
		stats[3].value.Text = Format.comma(data.clicker.clicks)
		local level = data.clicker.level
		upgrade.title.Text = "Click Power · Level " .. level .. "/" .. #Clicker.Levels
		if c.nextCost then
			upgrade.desc.Text = string.format("Next level: %s per click (now %s before multipliers)", Format.money(c.nextValue), Format.money(c.baseValue))
			upgrade.info.Text = "Upgrade price " .. Format.money(c.nextCost)
			Kit.setButton(upgrade.button, "Upgrade " .. Format.money(c.nextCost), data.cash >= c.nextCost)
		else
			upgrade.desc.Text = "Maximum click power reached!"
			upgrade.info.Text = Format.money(c.baseValue) .. " per click"
			Kit.setButton(upgrade.button, "MAX", false)
		end
		for i, row in ipairs(rows) do
			row.info.Text = i < level and "✅ Unlocked" or (i == level and "⭐ Current" or "🔒")
			row.info.TextColor3 = i <= level and Theme.green or Theme.muted
		end
	end
end

local function buildExtractors(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)
	local cards = {}
	for i, e in ipairs(Clicker.Extractors) do
		cards[e.id] = Kit.item(scroll, {
			order = i,
			icon = e.icon,
			title = e.name,
			desc = string.format("Earns %s every %d seconds automatically, wherever you are.", Format.money(e.income), Clicker.PAYOUT_INTERVAL),
			button = "Buy",
			onClick = function()
				State.act("BuyExtractor", { id = e.id })
			end,
		})
	end
	Kit.text(scroll, "💤 Extractors keep pumping while you drive, fly or sail. They only earn offline after you hire a Manager (Oil Empire → Staff).", 13, Theme.muted, Theme.font, {
		LayoutOrder = 20,
		Size = UDim2.new(1, 0, 0, 36),
	})
	return function()
		local data, calc = State.data, State.calc
		if not data or not calc.clicker then
			return
		end
		local total = 0
		for _, e in ipairs(Clicker.Extractors) do
			total += data.clicker.extractors[e.id] or 0
		end
		stats[1].caption.Text = "EVERY 5 SECONDS"
		stats[1].value.Text = Format.money(calc.clicker.extractorIncome)
		stats[2].caption.Text = "PER MINUTE"
		stats[2].value.Text = Format.money(calc.clicker.extractorIncome * 12)
		stats[3].caption.Text = "EXTRACTORS"
		stats[3].value.Text = tostring(total)
		for _, e in ipairs(Clicker.Extractors) do
			local card = cards[e.id]
			local owned = data.clicker.extractors[e.id] or 0
			card.info.Text = string.format("Owned %d/%d · %s every 5s", owned, e.max, Format.money(owned * e.income * calc.clicker.mult))
			if data.rank < e.rank then
				Kit.setButton(card.button, "Rank: " .. Ranks.get(e.rank).name, false)
			elseif owned >= e.max then
				Kit.setButton(card.button, "Maxed", false)
			else
				local cost = Clicker.extractorCost(e.id, owned)
				Kit.setButton(card.button, "Buy " .. Format.money(cost), data.cash >= cost)
			end
		end
	end
end

local function buildBoosts(container)
	local scroll = Kit.scroll(container)
	local active = Kit.item(scroll, { order = 0, icon = "⚡", title = "", buttons = 0, height = 74 })
	local cards = {}
	for i, b in ipairs(Clicker.Boosts) do
		local card = Kit.item(scroll, {
			order = i,
			icon = "⚡",
			title = b.name .. " · " .. Format.time(b.duration),
			desc = string.format("Multiplies click & extractor income by %d for %s.", b.mult, Format.time(b.duration)),
			button = "Activate",
			button2 = "Buy",
			onClick = function()
				State.act("ActivateBoost", { id = b.id })
			end,
			onClick2 = function()
				State.act("BuyBoost", { id = b.id })
			end,
		})
		card.title.TextColor3 = b.color
		cards[b.id] = card
	end
	Kit.header(scroll, "👑 VIP", 10)
	local vip = Kit.item(scroll, {
		order = 11,
		icon = "👑",
		title = "VIP Earnings Boost",
		desc = string.format("x%g click & pump income and +%d%% on all income.", Clicker.VIP_MULT, Clicker.VIP_INCOME_BONUS * 100),
		button = "Get VIP",
		onClick = function()
			if Clicker.VIP_GAMEPASS_ID > 0 then
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, Clicker.VIP_GAMEPASS_ID)
			else
				Window.open("shop", "services")
			end
		end,
	})
	Kit.text(scroll, "Boosts also come from achievements, the daily login streak (days 3, 5 and 7) and missions. Buying a boost costs a few minutes of your click & pump income.", 13, Theme.muted, Theme.font, {
		LayoutOrder = 20,
		Size = UDim2.new(1, 0, 0, 36),
	})
	return function()
		local data, calc = State.data, State.calc
		if not data or not calc.clicker then
			return
		end
		local a = data.clicker.active
		local now = State.now()
		if a.id ~= "" and a.endsAt > now then
			local def = Clicker.BoostById[a.id]
			active.title.Text = "⚡ " .. def.name .. " is running!"
			active.desc.Text = "Time left: " .. Format.time(a.endsAt - now)
		else
			active.title.Text = "No boost running"
			active.desc.Text = "Activate one below to multiply your click & pump income."
		end
		active.info.Text = string.format("Current total multiplier: x%g", math.floor(calc.clicker.mult * 10) / 10)
		for _, b in ipairs(Clicker.Boosts) do
			local card = cards[b.id]
			local count = data.clicker.boosts[b.id] or 0
			local price = calc.clicker.boostPrices[b.id] or 0
			card.info.Text = "In inventory: " .. count .. " · price " .. Format.money(price)
			Kit.setButton(card.button, "Activate (" .. count .. ")", count > 0)
			Kit.setButton(card.button2, "Buy " .. Format.money(price), data.cash >= price, Theme.cardHover)
		end
		if calc.clicker.vip then
			vip.info.Text = "✅ VIP active"
			Kit.setButton(vip.button, "VIP ✓", false)
		else
			vip.info.Text = Clicker.VIP_GAMEPASS_ID > 0 and "Buy the VIP pass or own Personal Security" or "Own Personal Security to become VIP"
			Kit.setButton(vip.button, Clicker.VIP_GAMEPASS_ID > 0 and "Get VIP Pass" or "Shop Security", true)
		end
	end
end

local function buildAchievements(container)
	local scroll = Kit.scroll(container)
	local header = Kit.header(scroll, "", 0)
	local cards = {}
	for i, a in ipairs(Achievements.List) do
		local parts = {}
		local r = a.reward
		if r.cash then
			table.insert(parts, Format.money(r.cash))
		end
		if r.minutes then
			table.insert(parts, r.minutes .. " min of income")
		end
		for id, n in pairs(r.boosts or {}) do
			table.insert(parts, n .. "x " .. Clicker.BoostById[id].name)
		end
		cards[a.id] = Kit.item(scroll, {
			order = i,
			icon = a.icon,
			title = a.name,
			desc = a.desc,
			info = "Reward: " .. table.concat(parts, " + "),
			buttons = 0,
			height = 80,
		})
	end
	return function()
		local data = State.data
		if not data then
			return
		end
		local done = 0
		for _, a in ipairs(Achievements.List) do
			local unlocked = data.achievements[a.id] == true
			if unlocked then
				done += 1
			end
			local card = cards[a.id]
			card.title.Text = (unlocked and "✅ " or "🔒 ") .. a.name
			card.title.TextColor3 = unlocked and Theme.gold or Theme.text
		end
		header.Text = string.format("🏆 Achievements · %d / %d unlocked", done, #Achievements.List)
	end
end

return {
	id = "clicker",
	title = "Oil Rush",
	icon = "⛏️",
	tabs = {
		{ id = "power", label = "Click Power", build = buildPower },
		{ id = "extractors", label = "Auto Extractors", build = buildExtractors },
		{ id = "boosts", label = "Boosts & VIP", build = buildBoosts },
		{ id = "achievements", label = "Achievements", build = buildAchievements },
	},
}
