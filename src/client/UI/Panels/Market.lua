-- Market panel: live oil prices & chart, selling, contracts and finances.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Contracts = require(Shared.Config.Contracts)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)

-- Trade tab --------------------------------------------------------------------------------
local function buildTrade(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)

	-- price chart
	local chartCard = Kit.card(scroll, 170, { LayoutOrder = 1 })
	Kit.pad(chartCard, 10)
	local chartTitle = Kit.text(chartCard, "Crude oil - last 10 minutes", 14, Theme.muted, Theme.bold, { Size = UDim2.new(1, 0, 0, 18) })
	local chart = Kit.frame(chartCard, {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 1, -22),
		ClipsDescendants = true,
	})
	local BARS = Economy.PRICE_HISTORY
	local bars = {}
	for i = 1, BARS do
		bars[i] = Kit.frame(chart, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale((i - 1) / BARS, 1),
			Size = UDim2.new(1 / BARS, 1, 0, 0),
			BackgroundColor3 = Theme.gold,
			BackgroundTransparency = 0.2,
		})
	end
	local hiLabel = Kit.text(chart, "", 12, Theme.muted, Theme.bold, { Size = UDim2.fromOffset(80, 14) })
	local loLabel = Kit.text(chart, "", 12, Theme.muted, Theme.bold, { Size = UDim2.fromOffset(80, 14), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1) })

	local eventCard = Kit.item(scroll, { order = 2, icon = "📰", title = "Market news", buttons = 0, height = 74 })

	local function sellCard(product: string, order: number)
		local isCrude = product == "crude"
		local card = Kit.item(scroll, {
			order = order,
			icon = isCrude and "🛢️" or "⛽",
			title = isCrude and "Crude Oil" or "Refined Fuel",
			button = "Sell All",
			button2 = "Sell 25%",
			height = 116,
			onClick = function()
				State.act("SellNow", { product = product, fraction = 1 })
			end,
			onClick2 = function()
				State.act("SellNow", { product = product, fraction = 0.25 })
			end,
		})
		local toggle = Kit.button(card.right, "Auto-sell: ON", {
			size = UDim2.new(1, 0, 0, 24),
			textSize = 12,
			color = Theme.green,
			layoutOrder = 0,
			onClick = function()
				local data = State.data
				State.act("SetAutoSell", { product = product, value = not data.autoSell[product] }, true)
			end,
		})
		card.toggle = toggle
		card.button.Size = UDim2.new(1, 0, 0, 30)
		card.button2.Size = UDim2.new(1, 0, 0, 26)
		return card
	end
	local crudeCard = sellCard("crude", 3)
	local refinedCard = sellCard("refined", 4)
	Kit.text(scroll, "💡 Your trucks & tankers sell automatically at market price (3% fuel cost). \"Sell now\" is instant but brokers take 20%. Contracts pay premium prices!", 13, Theme.muted, Theme.font, {
		LayoutOrder = 10,
		Size = UDim2.new(1, 0, 0, 40),
	})

	return function()
		local data, calc = State.data, State.calc
		local market = State.global.market
		if not data or not market then
			return
		end
		local hist = market.history or {}
		local hi, lo = -math.huge, math.huge
		for _, v in ipairs(hist) do
			hi = math.max(hi, v)
			lo = math.min(lo, v)
		end
		if hi - lo < 4 then
			hi += 2
			lo -= 2
		end
		local offset = BARS - #hist
		for i = 1, BARS do
			local v = hist[i - offset]
			local bar = bars[i]
			if v then
				bar.Visible = true
				bar.Size = UDim2.new(1 / BARS, 1, 0.08 + 0.92 * (v - lo) / (hi - lo), 0)
				local prev = hist[i - offset - 1] or v
				bar.BackgroundColor3 = v >= prev and Theme.green or Theme.red
			else
				bar.Visible = false
			end
		end
		hiLabel.Text = Format.price(hi)
		loLabel.Text = Format.price(lo)
		chartTitle.Text = string.format("Crude oil - last 10 minutes · now %s · refined %s", Format.price(market.crude), Format.price(market.refined))

		local mult = (1 + (calc.mods.oilPrice or 0)) * (1 + (calc.mods.income or 0))
		stats[1].caption.Text = "CRUDE PRICE"
		stats[1].value.Text = Format.price(market.crude)
		stats[2].caption.Text = "REFINED PRICE"
		stats[2].value.Text = Format.price(market.refined)
		stats[3].caption.Text = "YOUR PRICE BONUS"
		stats[3].value.Text = string.format("+%.0f%%", (mult - 1) * 100)

		if market.event then
			eventCard.title.Text = "📰 " .. market.event.name
			eventCard.desc.Text = market.event.desc
			eventCard.info.Text = "Ends in " .. Format.time(market.event.endsAt - State.now())
		else
			eventCard.title.Text = "Markets are calm"
			eventCard.desc.Text = "Prices drift around $" .. Economy.BASE_CRUDE_PRICE .. "/bbl. Watch for breaking news!"
			eventCard.info.Text = market.nextEventAt and ("Next news in ~" .. Format.time(market.nextEventAt - State.now())) or ""
		end

		for _, pair in ipairs({ { crudeCard, "crude" }, { refinedCard, "refined" } }) do
			local card, product = pair[1], pair[2]
			local amount = data[product]
			local price = (product == "crude" and market.crude or market.refined) * mult
			card.desc.Text = string.format("In storage: %s · market value %s", Format.barrels(amount), Format.money(amount * price))
			card.info.Text = string.format("Sell now: %s after broker fee", Format.money(amount * price * (1 - Economy.INSTANT_SELL_FEE)))
			Kit.setButton(card.button, "Sell All Now", amount >= 1)
			Kit.setButton(card.button2, "Sell 25%", amount >= 4)
			local on = data.autoSell[product]
			Kit.setButton(card.toggle, on and "Auto-sell: ON" or "Auto-sell: OFF", true, on and Theme.green or Theme.dim)
		end
	end
end

-- Contracts tab ----------------------------------------------------------------------------
local function contractTypeName(id: string): string
	local t = Contracts.TypeById[id]
	return t and t.name or id
end

local function buildContracts(container)
	local scroll = Kit.scroll(container)
	local header = Kit.header(scroll, "", 0)
	local listFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	Kit.list(listFrame, 8)
	local offersHeader = Kit.header(scroll, "", 2)
	local refresh = Kit.button(scroll, "Refresh offers", {
		layoutOrder = 3,
		size = UDim2.new(1, 0, 0, 34),
		color = Theme.blue,
		onClick = function()
			State.act("RefreshContracts")
		end,
	})
	local offersFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4 })
	Kit.list(offersFrame, 8)
	local weeklyHeader = Kit.header(scroll, "📦 Weekly Oil Contracts", 5)
	local weeklyFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 6 })
	Kit.list(weeklyFrame, 8)

	local activeCards, offerCards, weeklyCards = {}, {}, {}
	local activeSig, offerSig, weeklySig = nil, nil, nil

	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		local now = State.now()
		-- active contracts
		local sigParts = {}
		for _, c in ipairs(data.contracts.active) do
			table.insert(sigParts, c.id)
		end
		local sig = table.concat(sigParts, ",")
		if sig ~= activeSig then
			activeSig = sig
			for _, c in ipairs(activeCards) do
				c.frame:Destroy()
			end
			activeCards = {}
			for i, c in ipairs(data.contracts.active) do
				local id = c.id
				activeCards[i] = Kit.item(listFrame, {
					order = i,
					icon = c.shipsOnly and "🚢" or "📜",
					title = c.buyer,
					button = "Cancel",
					buttonColor = Theme.red,
					onClick = function()
						State.act("AbandonContract", { id = id })
					end,
				})
			end
		end
		header.Text = string.format("📜 Active Contracts (%d/%d)", #data.contracts.active, calc.maxContracts or 1)
		for i, c in ipairs(data.contracts.active) do
			local card = activeCards[i]
			if card then
				card.desc.Text = string.format(
					"%s · %s %s @ %s/bbl\nDelivered %s / %s%s",
					contractTypeName(c.type),
					Format.barrels(c.amount),
					c.product,
					Format.price(c.price),
					Format.short(c.delivered),
					Format.short(c.amount),
					c.inTransit > 0 and (" · " .. Format.short(c.inTransit) .. " in transit") or ""
				)
				card.info.Text = "⏱ " .. Format.time(c.expiresAt - now) .. " left · deposit " .. Format.money(c.deposit)
				card.info.TextColor3 = (c.expiresAt - now) < 90 and Theme.red or Theme.gold
			end
		end

		-- offers
		local oParts = {}
		for _, o in ipairs(data.contracts.offers) do
			table.insert(oParts, o.id)
		end
		local oSig = table.concat(oParts, ",")
		if oSig ~= offerSig then
			offerSig = oSig
			for _, c in ipairs(offerCards) do
				c.frame:Destroy()
			end
			offerCards = {}
			for i, o in ipairs(data.contracts.offers) do
				local id = o.id
				offerCards[i] = Kit.item(offersFrame, {
					order = i,
					icon = o.shipsOnly and "🌍" or (o.type == "regional" and "🏜️" or "🏙️"),
					title = o.buyer,
					button = "Accept",
					onClick = function()
						State.act("AcceptContract", { id = id })
					end,
				})
			end
		end
		offersHeader.Text = "🤝 Contract Offers · new offers in " .. Format.time(data.contracts.nextRefresh - now)
		Kit.setButton(refresh, "Refresh offers now (" .. Format.money(calc.contractRefreshCost or 0) .. ")", data.cash >= (calc.contractRefreshCost or 0))
		local market = State.global.market
		for i, o in ipairs(data.contracts.offers) do
			local card = offerCards[i]
			if card then
				local marketPrice = market and (o.product == "refined" and market.refined or market.crude) or 0
				local deposit = math.floor(o.value * Contracts.DEPOSIT_RATE)
				card.desc.Text = string.format(
					"%s · %s %s @ %s/bbl (market %s)\nDeadline %s%s",
					contractTypeName(o.type),
					Format.barrels(o.amount),
					o.product,
					Format.price(o.price),
					Format.price(marketPrice),
					Format.time(o.deadline),
					o.shipsOnly and " · TANKER SHIPS ONLY" or ""
				)
				card.info.Text = string.format("Worth %s + %d%% bonus · deposit %s", Format.money(o.value), math.floor(Contracts.COMPLETION_BONUS * 100), Format.money(deposit))
				local full = #data.contracts.active >= (calc.maxContracts or 1)
				local blocked = o.shipsOnly and not calc.hasShips
				Kit.setButton(card.button, blocked and "Need ships" or (full and "Slots full" or "Accept"), not full and not blocked and data.cash >= deposit)
			end
		end

		-- weekly
		local wSig = tostring(data.weekly.week)
		if wSig ~= weeklySig then
			weeklySig = wSig
			for _, c in ipairs(weeklyCards) do
				c.frame:Destroy()
			end
			weeklyCards = {}
			for i in ipairs(data.weekly.list) do
				weeklyCards[i] = Kit.item(weeklyFrame, {
					order = i,
					icon = "📦",
					title = "",
					button = "Deliver",
					onClick = function()
						State.act("DeliverWeekly", { index = i })
					end,
				})
			end
		end
		weeklyHeader.Text = "📦 Weekly Oil Contracts · reset in " .. Format.time((calc.weekEndsAt or now) - now)
		for i, w in ipairs(data.weekly.list) do
			local card = weeklyCards[i]
			if card then
				card.title.Text = w.name
				card.desc.Text = string.format("Deliver %s %s straight from storage @ %s/bbl\nDelivered %s / %s", Format.barrels(w.amount), w.product, Format.price(w.price), Format.short(w.delivered), Format.short(w.amount))
				card.info.Text = w.done and "✅ Completed" or ("Completion bonus " .. Format.money(w.bonus))
				Kit.setButton(card.button, w.done and "Done" or "Deliver", not w.done and data[w.product] >= 1)
			end
		end
	end
end

-- Finance tab -------------------------------------------------------------------------------
local function buildFinance(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)
	local incomeHeader = Kit.header(scroll, "💰 Revenue this session", 1)
	local incomeText = Kit.text(scroll, "", 15, Theme.text, Theme.font, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.Y })
	local expenseHeader = Kit.header(scroll, "💸 Expenses this session", 3)
	local expenseText = Kit.text(scroll, "", 15, Theme.text, Theme.font, { LayoutOrder = 4, AutomaticSize = Enum.AutomaticSize.Y })
	Kit.header(scroll, "📊 Lifetime", 5)
	local lifetime = Kit.text(scroll, "", 15, Theme.text, Theme.font, { LayoutOrder = 6, AutomaticSize = Enum.AutomaticSize.Y })

	local function lines(t, color: string)
		local list = {}
		for k, v in pairs(t) do
			table.insert(list, { k, v })
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		local out = {}
		for _, e in ipairs(list) do
			table.insert(out, string.format("<font color=\"%s\">%s</font>  %s", color, Format.money(e[2]), e[1]))
		end
		return #out > 0 and table.concat(out, "\n") or "Nothing yet"
	end

	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		local l = calc.ledger
		local perMin = (l.recentIncome - l.recentExpense) / l.recentMinutes
		stats[1].caption.Text = "PROFIT / MIN (10 min avg)"
		stats[1].value.Text = Format.money(perMin)
		stats[1].value.TextColor3 = perMin >= 0 and Theme.green or Theme.red
		stats[2].caption.Text = "REVENUE / MIN"
		stats[2].value.Text = Format.money(l.recentIncome / l.recentMinutes)
		stats[3].caption.Text = "EXPENSES / MIN"
		stats[3].value.Text = Format.money(l.recentExpense / l.recentMinutes)
		incomeHeader.Text = "💰 Revenue this session"
		incomeText.Text = lines(l.income, "#46CD78")
		expenseHeader.Text = "💸 Expenses & investments this session"
		expenseText.Text = lines(l.expense, "#E85252")
		local s = data.stats
		lifetime.Text = string.format(
			"Total earned: %s\nOil sold: %s · Refined: %s · Extracted: %s\nContracts completed: %s · Surveys: %s · Upgrades: %s\nBusiness income: %s · Distance travelled: %s studs\nPlaytime: %s",
			Format.money(s.earned),
			Format.barrels(s.oilsold),
			Format.barrels(s.refined),
			Format.barrels(s.extracted),
			Format.comma(s.contracts),
			Format.comma(s.surveys),
			Format.comma(s.upgrades),
			Format.money(s.bizincome),
			Format.short(s.distance),
			Format.time(s.playtime)
		)
	end
end

return {
	id = "market",
	title = "Oil Market",
	icon = "📈",
	tabs = {
		{ id = "trade", label = "Market", build = buildTrade },
		{ id = "contracts", label = "Contracts", build = buildContracts },
		{ id = "finance", label = "Finances", build = buildFinance },
	},
}
