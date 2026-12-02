-- Social panel: players in the server (visit / partner / trade / invite),
-- partners, trading, companies, car meets & yacht parties, and the inbox.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Social = require(Shared.Config.Social)
local Events = require(Shared.Config.Events)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Window = require(UI.Window)
local Requests = require(UI.Requests)
local State = require(UI.Parent.State)

local tradeTarget = nil -- userId selected for trading

local function others()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= Players.LocalPlayer then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("NetWorth") or 0) > (b:GetAttribute("NetWorth") or 0)
	end)
	return list
end

local function input(parent, placeholder: string, order: number, size: UDim2?)
	local box = Kit.new("TextBox", {
		PlaceholderText = placeholder,
		Text = "",
		ClearTextOnFocus = false,
		BackgroundColor3 = Color3.fromRGB(10, 12, 18),
		TextColor3 = Theme.text,
		PlaceholderColor3 = Theme.dim,
		Font = Theme.bold,
		TextSize = 16,
		Size = size or UDim2.new(1, 0, 0, 36),
		LayoutOrder = order,
		Parent = parent,
	})
	Kit.corner(box, 8)
	Kit.stroke(box, Theme.stroke, 1)
	Kit.pad(box, 10, 0)
	return box
end

local function parseAmount(text: string): number
	text = string.lower(string.gsub(text, "[%s,$]", ""))
	local num, suffix = string.match(text, "^([%d%.]+)([kmbt]?)$")
	local n = tonumber(num or "")
	if not n then
		return 0
	end
	local mult = ({ k = 1e3, m = 1e6, b = 1e9, t = 1e12 })[suffix] or 1
	return math.floor(n * mult)
end

-- Players ----------------------------------------------------------------------------------
local function buildPlayers(container)
	local scroll = Kit.scroll(container)
	local note = Kit.text(scroll, "", 14, Theme.muted, Theme.bold, { LayoutOrder = 0 })
	local listFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	Kit.list(listFrame, 8)
	local sig = nil
	local cards = {}
	return function()
		local list = others()
		local ids = {}
		for _, p in ipairs(list) do
			table.insert(ids, tostring(p.UserId))
		end
		local newSig = table.concat(ids, ",")
		if newSig ~= sig then
			sig = newSig
			for _, c in ipairs(cards) do
				c.frame:Destroy()
			end
			cards = {}
			for i, p in ipairs(list) do
				local userId = p.UserId
				local card = Kit.item(listFrame, {
					order = i,
					icon = "👤",
					title = p.DisplayName,
					button = "🏰 Visit Mansion",
					button2 = "🤝 Partner",
					height = 128,
					onClick = function()
						State.act("VisitPlayer", { userId = userId, kind = "mansion" })
					end,
					onClick2 = function()
						State.act("PartnerRequest", { userId = userId })
					end,
				})
				card.info.Visible = false
				local row = Kit.frame(card.frame, {
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 50, 1, 0),
					Size = UDim2.new(1, -210, 0, 30),
				})
				Kit.list(row, 6, true)
				local function small(text: string, order: number, fn)
					Kit.button(row, text, { size = UDim2.fromOffset(88, 28), textSize = 12, color = Theme.cardHover, layoutOrder = order, onClick = fn })
				end
				small("🛢️ Oil field", 1, function()
					State.act("VisitPlayer", { userId = userId, kind = "plot" })
				end)
				small("🏝️ Island", 2, function()
					State.act("VisitPlayer", { userId = userId, kind = "island" })
				end)
				small("🌆 Penthouse", 3, function()
					State.act("VisitPlayer", { userId = userId, kind = "penthouse" })
				end)
				small("💱 Trade", 4, function()
					tradeTarget = userId
					Window.open("social", "trade")
				end)
				small("🏢 Invite", 5, function()
					State.act("CompanyInvite", { userId = userId })
				end)
				card.player = p
				cards[i] = card
			end
		end
		note.Text = #list == 0 and "You're the only tycoon here right now. Invite friends to compete, trade and party!" or ("👥 " .. #list .. " other tycoon(s) in this server")
		for _, card in ipairs(cards) do
			local p = card.player
			if p.Parent then
				local rank = Ranks.get(p:GetAttribute("RankIndex") or 1)
				local tag = p:GetAttribute("CompanyTag")
				card.title.Text = rank.icon .. " " .. p.DisplayName .. ((tag and tag ~= "") and (" [" .. tag .. "]") or "")
				card.desc.Text = rank.name .. " · Net worth " .. Format.money(p:GetAttribute("NetWorth") or 0) .. (p:GetAttribute("VIP") and " · 🕶️ VIP" or "")
				card.title.TextColor3 = rank.color
			end
		end
	end
end

-- Partners ---------------------------------------------------------------------------------
local function buildPartners(container)
	local scroll = Kit.scroll(container)
	local summary = Kit.text(scroll, "", 15, Theme.text, Theme.bold, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 44) })
	local listFrame = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	Kit.list(listFrame, 8)
	local sig = nil
	local cards = {}
	return function()
		local calc = State.calc
		if not calc then
			return
		end
		local partners = calc.partners or {}
		local ids = {}
		for _, p in ipairs(partners) do
			table.insert(ids, tostring(p.userId))
		end
		local newSig = table.concat(ids, ",")
		if newSig ~= sig then
			sig = newSig
			for _, c in ipairs(cards) do
				c.frame:Destroy()
			end
			cards = {}
			for i, p in ipairs(partners) do
				local userId = p.userId
				cards[i] = Kit.item(listFrame, {
					order = i,
					icon = "🤝",
					title = p.name,
					button = "End partnership",
					buttonColor = Theme.red,
					onClick = function()
						State.act("PartnerRemove", { userId = userId })
					end,
				})
			end
		end
		for i, p in ipairs(partners) do
			local card = cards[i]
			if card then
				card.title.Text = p.name
				card.desc.Text = p.online and (p.active and "🟢 Online here - bonus active" or "🟡 Online, partnership not mutual") or "⚫ Not in this server"
				card.info.Text = "+" .. math.floor(Social.PARTNER_BONUS * 100) .. "% income for both of you while you play together"
			end
		end
		summary.Text = string.format(
			"🤝 Partners: %d / %d · current partner bonus +%d%% income\nPropose partnerships from the Players tab (Oil Company Owner rank).",
			#partners,
			Social.MAX_PARTNERS,
			math.floor((calc.partnerBonus or 0) * 100)
		)
	end
end

-- Trade -------------------------------------------------------------------------------------------
local function buildTrade(container)
	local scroll = Kit.scroll(container)
	local picker = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 0 })
	local targetLabel = Kit.text(picker, "", 18, Theme.gold, Theme.black, {
		Position = UDim2.fromOffset(60, 0),
		Size = UDim2.new(1, -120, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local function cycle(dir: number)
		local list = others()
		if #list == 0 then
			tradeTarget = nil
			return
		end
		local index = 0
		for i, p in ipairs(list) do
			if p.UserId == tradeTarget then
				index = i
			end
		end
		index = ((index - 1 + dir) % #list) + 1
		tradeTarget = list[index].UserId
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

	local cols = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 190), LayoutOrder = 1 })
	local function column(title: string, x: number)
		local col = Kit.card(cols, 190, { Size = UDim2.new(0.5, -5, 1, 0), Position = UDim2.fromScale(x, 0) })
		Kit.pad(col, 10)
		Kit.list(col, 6)
		Kit.text(col, title, 16, Theme.gold, Theme.black, { LayoutOrder = 0 })
		return {
			cash = input(col, "Cash (e.g. 250k, 1.5m)", 1),
			crude = input(col, "Crude barrels", 2),
			refined = input(col, "Refined barrels", 3),
		}
	end
	local give = column("📤 You give", 0)
	local want = column("📥 You receive", 0.5)
	local send = Kit.button(scroll, "Send trade offer", {
		layoutOrder = 2,
		size = UDim2.new(1, 0, 0, 40),
		onClick = function()
			if not tradeTarget then
				State.Notify:Fire("Pick a player to trade with first.", "error")
				return
			end
			local function bundle(t)
				return { cash = parseAmount(t.cash.Text), crude = parseAmount(t.crude.Text), refined = parseAmount(t.refined.Text) }
			end
			local result = State.call("TradeOffer", { userId = tradeTarget, give = bundle(give), want = bundle(want) })
			if result.ok then
				for _, t in ipairs({ give, want }) do
					t.cash.Text, t.crude.Text, t.refined.Text = "", "", ""
				end
			end
		end,
	})
	Kit.text(scroll, "Trades swap cash, crude and refined fuel instantly once accepted. Both players need Oil Company Owner rank and free storage for incoming oil.", 13, Theme.muted, Theme.font, {
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 36),
	})
	return function()
		local list = others()
		local target = tradeTarget and Players:GetPlayerByUserId(tradeTarget)
		if not target and #list > 0 then
			tradeTarget = list[1].UserId
			target = list[1]
		end
		targetLabel.Text = target and ("Trading with " .. target.DisplayName) or "No other players online"
		Kit.setButton(send, nil, target ~= nil)
	end
end

-- Company -------------------------------------------------------------------------------------------
local function buildCompany(container)
	local scroll = Kit.scroll(container)
	-- create form
	local createCard = Kit.card(scroll, 190, { LayoutOrder = 0 })
	Kit.pad(createCard, 12)
	Kit.list(createCard, 8)
	Kit.text(createCard, "🏢 Found a company", 18, Theme.gold, Theme.black, { LayoutOrder = 0 })
	Kit.text(createCard, string.format("Team up with up to %d tycoons. Members' oil sales add %d%% extra to a shared treasury that buys company-wide perks. Costs %s.", Social.COMPANY_MAX_MEMBERS, Social.COMPANY_CONTRIBUTION * 100, Format.money(Social.COMPANY_FOUND_COST)), 14, Theme.muted, Theme.font, {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 36),
	})
	local nameBox = input(createCard, "Company name (3-24 letters)", 2)
	local tagRow = Kit.frame(createCard, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 3 })
	local tagBox = input(tagRow, "TAG (2-4)", 0, UDim2.new(0.4, -5, 1, 0))
	local createBtn = Kit.button(tagRow, "Found company", {
		size = UDim2.new(0.6, -5, 1, 0),
		onClick = function()
			State.act("CompanyCreate", { name = nameBox.Text, tag = tagBox.Text })
		end,
	})
	createBtn.Position = UDim2.new(0.4, 5, 0, 0)

	-- company view
	local view = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
	Kit.list(view, 8)
	local info = Kit.item(view, {
		order = 0,
		icon = "🏢",
		title = "",
		button = "Leave company",
		buttonColor = Theme.red,
		onClick = function()
			State.act("CompanyLeave")
		end,
	})
	local depositRow = Kit.frame(view, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 1 })
	local depositBox = input(depositRow, "Deposit amount (e.g. 5m)", 0, UDim2.new(0.6, -5, 1, 0))
	local depositBtn = Kit.button(depositRow, "Deposit to treasury", {
		size = UDim2.new(0.4, -5, 1, 0),
		onClick = function()
			local amount = parseAmount(depositBox.Text)
			if amount > 0 then
				State.act("CompanyDeposit", { amount = amount })
				depositBox.Text = ""
			end
		end,
	})
	depositBtn.Position = UDim2.new(0.6, 5, 0, 0)
	Kit.header(view, "⚡ Company perks", 2)
	local perkCards = {}
	for i, perk in ipairs(Social.CompanyPerks) do
		perkCards[perk.id] = Kit.item(view, {
			order = 2 + i,
			icon = "⚡",
			title = perk.name,
			desc = perk.desc,
			button = "Upgrade",
			onClick = function()
				State.act("CompanyUpgrade", { perk = perk.id })
			end,
		})
	end
	Kit.header(view, "👥 Members", 10)
	local membersFrame = Kit.frame(view, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 11 })
	Kit.list(membersFrame, 6)
	local memberSig = nil
	local memberCards = {}

	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		local company = calc.company
		createCard.Visible = not company
		view.Visible = company ~= nil and company ~= false
		if not company then
			Kit.setButton(createBtn, nil, data.rank >= Social.COMPANY_RANK and data.cash >= Social.COMPANY_FOUND_COST)
			return
		end
		info.title.Text = company.name .. " [" .. company.tag .. "]"
		info.desc.Text = string.format("Your role: %s · %d / %d members", company.role, #company.members, Social.COMPANY_MAX_MEMBERS)
		info.info.Text = "🏦 Treasury: " .. Format.money(company.treasury)
		local canManage = company.role == "owner" or company.role == "executive"
		for _, perk in ipairs(Social.CompanyPerks) do
			local card = perkCards[perk.id]
			local level = company.perks[perk.id] or 0
			card.title.Text = string.format("%s  ·  Lv %d/%d", perk.name, level, perk.max)
			if level >= perk.max then
				card.info.Text = "MAX"
				Kit.setButton(card.button, "Maxed", false)
			else
				local cost = Social.perkCost(perk.id, level)
				card.info.Text = "Costs " .. Format.money(cost) .. " from the treasury"
				Kit.setButton(card.button, canManage and ("Upgrade " .. Format.money(cost)) or "Owner/Exec only", canManage and company.treasury >= cost)
			end
		end
		local parts = {}
		for _, m in ipairs(company.members) do
			table.insert(parts, tostring(m.userId) .. m.role)
		end
		local sig = table.concat(parts, ",") .. company.role
		if sig ~= memberSig then
			memberSig = sig
			for _, c in ipairs(memberCards) do
				c.frame:Destroy()
			end
			memberCards = {}
			for i, m in ipairs(company.members) do
				local userId = m.userId
				local isMe = userId == Players.LocalPlayer.UserId
				local card = Kit.item(membersFrame, {
					order = i,
					icon = m.role == "owner" and "👑" or (m.role == "executive" and "⭐" or "👤"),
					title = m.name .. (isMe and " (you)" or ""),
					button = "Promote / Demote",
					button2 = "Remove",
					height = 84,
					onClick = function()
						State.act("CompanyPromote", { userId = userId })
					end,
					onClick2 = function()
						State.act("CompanyKick", { userId = userId })
					end,
				})
				card.member = m
				local manageable = not isMe and m.role ~= "owner"
				card.button.Visible = company.role == "owner" and manageable
				card.button2.Visible = canManage and manageable and not (company.role == "executive" and m.role == "executive")
				memberCards[i] = card
			end
		end
		for _, card in ipairs(memberCards) do
			local m = card.member
			local online = Players:GetPlayerByUserId(m.userId) ~= nil
			card.desc.Text = m.role .. (online and " · 🟢 online here" or "")
			card.info.Text = ""
		end
	end
end

-- Events --------------------------------------------------------------------------------------------
local function buildEvents(container)
	local scroll = Kit.scroll(container)
	local status = Kit.item(scroll, { order = 0, icon = "🎉", title = "", buttons = 0, height = 80 })
	local meet = Kit.item(scroll, {
		order = 1,
		icon = "🚘",
		title = "Host a Car Meet",
		desc = "Everyone who brings their own car to Car Meet Plaza for at least a minute earns rewards. More attendees = bigger rewards. Requires Millionaire rank and a luxury car.",
		button = "Host Car Meet",
		button2 = "Go to Plaza",
		height = 104,
		onClick = function()
			State.act("HostEvent", { type = "carmeet" })
		end,
		onClick2 = function()
			State.act("Travel", { id = "carmeet" })
			Window.close()
		end,
	})
	local party = Kit.item(scroll, {
		order = 2,
		icon = "🛥️",
		title = "Throw a Yacht Party",
		desc = "Spawn your yacht and throw a party on the water. Guests near your yacht for a minute earn rewards. Requires Business Tycoon rank.",
		button = "Start Yacht Party",
		height = 104,
		onClick = function()
			State.act("HostEvent", { type = "yacht" })
		end,
	})
	Kit.text(scroll, string.format("Events last %s. Hosts can throw a new event every %s.", Format.time(Events.SOCIAL_EVENT_DURATION), Format.time(Events.SOCIAL_EVENT_COOLDOWN)), 13, Theme.muted, Theme.font, { LayoutOrder = 3 })
	Kit.header(scroll, "⭐ Mansion stars", 4)
	local stars = Kit.text(scroll, "", 14, Theme.text, Theme.font, { LayoutOrder = 5, AutomaticSize = Enum.AutomaticSize.Y })
	return function()
		local data = State.data
		if not data then
			return
		end
		local s = State.global.social
		if s then
			status.title.Text = (s.type == "carmeet" and "🚘 Car meet" or "🛥️ Yacht party") .. " by " .. s.host
			status.desc.Text = string.format("%d attending · ends in %s", s.attendees or 0, Format.time(s.endsAt - State.now()))
		else
			status.title.Text = "No event running"
			status.desc.Text = "Host one below - the whole server gets invited!"
		end
		Kit.setButton(meet.button, nil, s == nil and data.rank >= 3)
		Kit.setButton(party.button, nil, s == nil and data.rank >= 4)
		stars.Text = string.format("Your mansion has ⭐ %d stars. Visit other players' mansions and press E on their lot sign to give a star (once per mansion per day).", data.stars or 0)
	end
end

-- Inbox -----------------------------------------------------------------------------------------------
local function buildInbox(container)
	local scroll = Kit.scroll(container)
	local empty = Kit.text(scroll, "No pending requests. Partnership proposals, trades and company invites appear here.", 14, Theme.muted, Theme.font, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 40) })
	local cards = {}
	local sig = nil
	return function()
		local ids = {}
		for _, r in ipairs(Requests.list) do
			table.insert(ids, tostring(r.id))
		end
		local newSig = table.concat(ids, ",")
		if newSig ~= sig then
			sig = newSig
			for _, c in ipairs(cards) do
				c.frame:Destroy()
			end
			cards = {}
			for i, r in ipairs(Requests.list) do
				local title, body = Requests.describe(r)
				cards[i] = Kit.item(scroll, {
					order = i,
					icon = "📨",
					title = title,
					desc = body,
					button = "Accept",
					button2 = "Decline",
					buttonColor = Theme.green,
					button2Color = Theme.red,
					onClick = function()
						Requests.respond(r, true)
					end,
					onClick2 = function()
						Requests.respond(r, false)
					end,
				})
			end
		end
		empty.Visible = #Requests.list == 0
	end
end

Requests.Changed:Connect(function()
	Window.refresh()
end)

return {
	id = "social",
	title = "Social & Companies",
	icon = "🤝",
	tabs = {
		{ id = "players", label = "Players", build = buildPlayers },
		{ id = "partners", label = "Partners", build = buildPartners },
		{ id = "trade", label = "Trade", build = buildTrade },
		{ id = "company", label = "Company", build = buildCompany },
		{ id = "events", label = "Car Meets & Parties", build = buildEvents },
		{ id = "inbox", label = "Inbox", build = buildInbox },
	},
}
