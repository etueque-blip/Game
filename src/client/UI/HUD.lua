-- Always-on HUD: cash & rank, oil price ticker, storage gauge, menu grid,
-- toast notifications and live widgets (guide, challenge, events).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Format = require(Shared.Format)

local Theme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local Scale = require(script.Parent.Scale)
local Window = require(script.Parent.Window)
local ClickButton = require(script.Parent.ClickButton)
local State = require(script.Parent.Parent.State)

local HUD = {}

local gui
local refs = {}
local menuButtons = {}
local toastList

local MENU = {
	{ id = "oil", icon = "🛢️", label = "Oil", key = Enum.KeyCode.One },
	{ id = "market", icon = "📈", label = "Market", key = Enum.KeyCode.Two },
	{ id = "business", icon = "🏢", label = "Business", key = Enum.KeyCode.Three },
	{ id = "shop", icon = "💎", label = "Shop", key = Enum.KeyCode.Four },
	{ id = "assets", icon = "🚗", label = "Garage", key = Enum.KeyCode.Five },
	{ id = "social", icon = "🤝", label = "Social", key = Enum.KeyCode.Six },
	{ id = "goals", icon = "🎯", label = "Goals", key = Enum.KeyCode.Seven },
	{ id = "leaderboard", icon = "🏆", label = "Leaders", key = Enum.KeyCode.Eight },
	{ id = "travel", icon = "🗺️", label = "Travel", key = Enum.KeyCode.Nine },
	{ id = "clicker", icon = "⛏️", label = "Oil Rush", key = Enum.KeyCode.Zero },
	{ id = "dashboard", icon = "📊", label = "Dashboard", key = Enum.KeyCode.Minus },
	{ id = "settings", icon = "⚙️", label = "Settings", key = Enum.KeyCode.Equals },
}

local function panel(name: string, size: Vector2, anchor: Vector2, position: UDim2)
	local f = Kit.frame(gui, {
		Name = name,
		Size = UDim2.fromOffset(size.X, size.Y),
		AnchorPoint = anchor,
		Position = position,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.08,
	})
	Kit.corner(f, 12)
	Kit.new("UIGradient", { Color = Theme.panelSequence, Rotation = 90, Parent = f })
	local edge = Kit.stroke(f, Theme.gold, 1.2, 0.35)
	Kit.new("UIGradient", { Color = Theme.goldSequence, Rotation = 45, Parent = edge })
	Scale.attach(f)
	return f
end

-- Toasts ---------------------------------------------------------------------------------
function HUD.toast(text: string, kind: string?)
	if not toastList then
		return
	end
	local color = Theme.kindColors[kind or "info"] or Theme.blue
	local t = Kit.frame(toastList, {
		Size = UDim2.fromOffset(460, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.04,
		LayoutOrder = -math.floor(os.clock() * 100),
	})
	local slide = Kit.new("UIScale", { Scale = 0.85, Parent = t })
	TweenService:Create(slide, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	Kit.corner(t, 10)
	Kit.stroke(t, color, 2, 0.1)
	Kit.pad(t, 12, 8)
	Kit.text(t, text, 16, Theme.text, Theme.bold, {
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
	})
	local children = {}
	for _, c in ipairs(toastList:GetChildren()) do
		if c:IsA("Frame") then
			table.insert(children, c)
		end
	end
	if #children > 4 then
		table.sort(children, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		for i = 5, #children do
			children[i]:Destroy()
		end
	end
	local duration = (kind == "event" or kind == "rare" or kind == "rank") and 7 or 4.5
	task.delay(duration, function()
		if t.Parent then
			TweenService:Create(t, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			task.wait(0.3)
			t:Destroy()
		end
	end)
	if HUD.notifySound then
		HUD.notifySound(kind)
	end
end

-- Widgets ----------------------------------------------------------------------------------
local function widget(name: string, order: number)
	local w = Kit.frame(refs.widgets, {
		Name = name,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.1,
		LayoutOrder = order,
		Visible = false,
	})
	Kit.corner(w, 10)
	Kit.new("UIGradient", { Color = Theme.panelSequence, Rotation = 90, Parent = w })
	Kit.stroke(w, Theme.gold, 1, 0.5)
	Kit.pad(w, 10, 8)
	Kit.list(w, 4)
	local title = Kit.text(w, "", 15, Theme.gold, Theme.black, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 20) })
	local body = Kit.text(w, "", 14, Theme.text, Theme.font, {
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
	})
	return { frame = w, title = title, body = body }
end

-- Build -------------------------------------------------------------------------------------
function HUD.init()
	local player = Players.LocalPlayer
	gui = Kit.new("ScreenGui", {
		Name = "DSTHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	HUD.gui = gui

	-- Money & rank (top-left)
	local money = panel("Money", Vector2.new(300, 104), Vector2.new(0, 0), UDim2.fromOffset(10, 8))
	Kit.pad(money, 12, 8)
	refs.cash = Kit.text(money, "$0", 28, Theme.gold, Theme.numbers, { Size = UDim2.new(1, 0, 0, 32), TextScaled = true })
	Kit.new("UITextSizeConstraint", { MaxTextSize = 28, Parent = refs.cash })
	Kit.new("UIGradient", { Color = Theme.goldSequence, Rotation = 90, Parent = refs.cash })
	refs.cashScale = Kit.new("UIScale", { Parent = refs.cash })
	refs.income = Kit.text(money, "", 14, Theme.green, Theme.bold, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 18) })
	refs.rank = Kit.text(money, "", 14, Theme.text, Theme.bold, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 18) })
	local bar, setBar = Kit.bar(money, UDim2.new(1, 0, 0, 10), Theme.gold)
	bar.Position = UDim2.fromOffset(0, 74)
	refs.rankBar = setBar

	-- Oil ticker (top-center)
	local ticker = panel("Ticker", Vector2.new(380, 64), Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 8))
	Kit.pad(ticker, 10, 6)
	refs.crude = Kit.text(ticker, "🛢️ Crude --", 18, Theme.text, Theme.black, { Size = UDim2.new(0.5, 0, 0, 24) })
	refs.refined = Kit.text(ticker, "⛽ Refined --", 18, Theme.text, Theme.black, {
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0.5, 0, 0, 24),
	})
	refs.events = Kit.text(ticker, "", 13, Theme.muted, Theme.bold, {
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 0, 26),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	-- Storage (top-right)
	local storage = panel("Storage", Vector2.new(270, 84), Vector2.new(1, 0), UDim2.new(1, -10, 0, 8))
	Kit.pad(storage, 10, 6)
	refs.storageTitle = Kit.text(storage, "🛢️ Storage", 15, Theme.text, Theme.bold, { Size = UDim2.new(1, 0, 0, 18) })
	local sback = Kit.frame(storage, {
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = Color3.fromRGB(10, 12, 18),
	})
	Kit.corner(sback, 6)
	refs.crudeFill = Kit.frame(sback, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 90, 60) })
	refs.refinedFill = Kit.frame(sback, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.gold })
	refs.storageText = Kit.text(storage, "", 13, Theme.muted, Theme.bold, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 16) })
	refs.flowText = Kit.text(storage, "", 13, Theme.green, Theme.bold, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 16) })

	-- Menu grid (left)
	local menu = Kit.frame(gui, {
		Name = "Menu",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 10),
		Size = UDim2.fromOffset(4 * 70 + 3 * 6, 3 * 66 + 2 * 6),
	})
	Scale.attach(menu)
	Kit.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(70, 66),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = menu,
	})
	for i, item in ipairs(MENU) do
		local b = Kit.new("TextButton", {
			Name = item.id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.08,
			LayoutOrder = i,
			Parent = menu,
		})
		Kit.corner(b, 12)
		local grad = Kit.new("UIGradient", { Color = Theme.panelSequence, Rotation = 90, Parent = b })
		local edge = Kit.stroke(b, Theme.gold, 1.2, 0.45)
		Kit.new("UIGradient", { Color = Theme.goldSequence, Rotation = 45, Parent = edge })
		local bScale = Kit.new("UIScale", { Parent = b })
		Kit.text(b, item.icon, 28, Theme.text, Theme.bold, {
			Size = UDim2.new(1, 0, 0, 36),
			Position = UDim2.fromOffset(0, 4),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Kit.text(b, item.label, 13, Theme.text, Theme.bold, {
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.new(0, 0, 1, -22),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local badge = Kit.frame(b, {
			Name = "Badge",
			Size = UDim2.fromOffset(14, 14),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 4),
			BackgroundColor3 = Theme.red,
			Visible = false,
		})
		Kit.corner(badge, 7)
		b.MouseEnter:Connect(function()
			grad.Color = ColorSequence.new(Color3.fromRGB(70, 60, 40), Color3.fromRGB(24, 22, 18))
			TweenService:Create(bScale, TweenInfo.new(0.12), { Scale = 1.06 }):Play()
		end)
		b.MouseLeave:Connect(function()
			grad.Color = Theme.panelSequence
			TweenService:Create(bScale, TweenInfo.new(0.12), { Scale = 1 }):Play()
		end)
		b.Activated:Connect(function()
			bScale.Scale = 0.9
			TweenService:Create(bScale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			Window.open(item.id)
		end)
		menuButtons[item.id] = { button = b, badge = badge }
	end

	-- Right-side widgets
	refs.widgets = Kit.frame(gui, {
		Name = "Widgets",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 104),
		Size = UDim2.fromOffset(270, 400),
	})
	Scale.attach(refs.widgets)
	Kit.list(refs.widgets, 6)
	refs.guide = widget("Guide", 1)
	refs.challenge = widget("Challenge", 2)
	refs.social = widget("SocialEvent", 3)
	refs.rare = widget("RareVehicle", 4)
	refs.socialJoin = Kit.button(refs.social.frame, "Go to event", {
		size = UDim2.new(1, 0, 0, 30),
		layoutOrder = 3,
		textSize = 14,
		onClick = function()
			local social = State.global.social
			if social and social.type == "carmeet" then
				State.act("Travel", { id = "carmeet" })
			elseif social then
				State.act("Travel", { id = "marina" }, true)
				HUD.toast("Spawn a boat from your Garage or swim to the host's yacht!", "info")
			end
		end,
	})

	-- Toasts
	toastList = Kit.frame(gui, {
		Name = "Toasts",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		Size = UDim2.fromOffset(460, 300),
	})
	Scale.attach(toastList)
	Kit.list(toastList, 6, false, Enum.HorizontalAlignment.Center)

	-- keep stacked elements below the (scaled) top panels on every screen size
	local function place()
		local s = Scale.value
		menu.AnchorPoint = Vector2.new(0, 0)
		menu.Position = UDim2.fromOffset(10, math.floor((8 + 104 + 12) * s))
		refs.widgets.Position = UDim2.new(1, -10, 0, math.floor((8 + 84 + 10) * s))
		toastList.Position = UDim2.new(0.5, 0, 0, math.floor((8 + 64 + 8) * s))
	end
	Scale.Changed:Connect(place)
	place()

	ClickButton.init(gui)

	-- Shortcuts: number keys (keyboard), ButtonY focuses the menu (gamepad)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or UserInputService:GetFocusedTextBox() then
			return
		end
		for _, item in ipairs(MENU) do
			if input.KeyCode == item.key then
				Window.open(item.id)
			end
		end
	end)
	ContextActionService:BindAction("DSTMenuFocus", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			if Window.isOpen() then
				Window.close()
			end
			GuiService.SelectedObject = menuButtons.oil.button
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonY)

	-- rolling money counter
	local shown = 0
	local lastTarget = 0
	game:GetService("RunService").RenderStepped:Connect(function(dt)
		local target = HUD.targetCash
		if not target then
			return
		end
		if math.abs(target - shown) < 0.5 or math.abs(target - shown) > math.max(1e6, target * 10) then
			shown = target
		else
			shown += (target - shown) * math.min(1, dt * 9)
		end
		refs.cash.Text = Format.money(shown)
		if target > lastTarget * 1.0005 + 1 and lastTarget > 0 then
			refs.cashScale.Scale = 1.08
			TweenService:Create(refs.cashScale, TweenInfo.new(0.25), { Scale = 1 }):Play()
		end
		lastTarget = target
	end)

	State.Notify:Connect(HUD.toast)
	State.Changed:Connect(HUD.update)
	State.GlobalChanged:Connect(HUD.updateGlobal)
	task.spawn(function()
		while true do
			task.wait(1)
			HUD.updateGlobal()
		end
	end)
end

-- Updates -------------------------------------------------------------------------------------
function HUD.update()
	local data, calc = State.data, State.calc
	if not data then
		return
	end
	HUD.targetCash = data.cash
	refs.income.Text = string.format("+%s/s  ·  Net worth %s", Format.short(calc.income), Format.money(calc.netWorth))
	local rank = Ranks.get(data.rank)
	local nextRank = Ranks.List[data.rank + 1]
	if nextRank then
		local frac = (calc.netWorth - rank.netWorth) / math.max(1, nextRank.netWorth - rank.netWorth)
		refs.rank.Text = string.format("%s %s  →  %s (%s)", rank.icon, rank.name, nextRank.name, Format.money(nextRank.netWorth))
		refs.rankBar(frac, rank.color)
	else
		refs.rank.Text = rank.icon .. " " .. rank.name .. " - the highest rank!"
		refs.rankBar(1, rank.color)
	end
	refs.rank.TextColor3 = rank.color

	local used = data.crude + data.refined
	local cap = math.max(1, calc.capacity)
	refs.crudeFill.Size = UDim2.fromScale(math.clamp(data.crude / cap, 0, 1), 1)
	refs.refinedFill.Position = UDim2.fromScale(math.clamp(data.crude / cap, 0, 1), 0)
	refs.refinedFill.Size = UDim2.fromScale(math.clamp(data.refined / cap, 0, 1 - data.crude / cap), 1)
	refs.storageTitle.Text = used >= cap * 0.98 and "🛢️ Storage FULL!" or "🛢️ Storage"
	refs.storageTitle.TextColor3 = used >= cap * 0.98 and Theme.red or Theme.text
	refs.storageText.Text = string.format("%s / %s  ·  crude %s · refined %s", Format.short(used), Format.short(cap), Format.short(data.crude), Format.short(data.refined))
	refs.flowText.Text = string.format("⛏️ %s/s   🏭 %s/s   🚚 %s/s", Format.short(calc.production), Format.short(calc.refineryRate), Format.short(calc.fleetThroughput))

	-- badges
	local goals = calc.daily and calc.daily.canClaim
	for _, m in ipairs(calc.missions or {}) do
		if not m.claimed and m.progress >= m.target then
			goals = true
		end
	end
	menuButtons.goals.badge.Visible = goals == true
	menuButtons.social.badge.Visible = (HUD.pendingRequests or 0) > 0
	local repairs = false
	local now = State.now()
	for _, rig in ipairs(data.rigs) do
		if (rig.brokenUntil or 0) > now or (rig.leakUntil or 0) > now then
			repairs = true
		end
	end
	menuButtons.oil.badge.Visible = repairs or calc.unpaid

	if HUD.guideUpdate then
		HUD.guideUpdate(refs.guide)
	end
end

function HUD.updateGlobal()
	local g = State.global
	local market = g.market
	if market then
		local hist = market.history or {}
		local prev = hist[#hist - 12] or hist[1] or market.crude
		local change = prev > 0 and (market.crude - prev) / prev or 0
		local up = change >= 0
		refs.crude.Text = string.format("🛢️ %s <font color=\"#%s\">%s%.1f%%</font>", Format.price(market.crude), up and "46CD78" or "E85252", up and "▲" or "▼", math.abs(change * 100))
		refs.refined.Text = "⛽ " .. Format.price(market.refined)
	end
	local chips = {}
	local events = g.events
	if events and events.season then
		table.insert(chips, events.season.icon .. " " .. events.season.name)
	end
	if events and events.weekend then
		table.insert(chips, events.weekend.icon .. " " .. events.weekend.name)
	end
	if market and market.event then
		table.insert(chips, "📰 " .. market.event.name)
	end
	refs.events.Text = table.concat(chips, "  ·  ")

	local now = State.now()
	-- Challenge widget
	local c = g.challenge
	if c and c.active then
		refs.challenge.frame.Visible = true
		refs.challenge.title.Text = "🏆 " .. c.name .. "  ·  " .. Format.time(c.endsAt - now)
		local lines = { c.desc }
		local me = Players.LocalPlayer.UserId
		for i, entry in ipairs(c.top or {}) do
			local score = c.unit == "$" and Format.money(entry.score) or (Format.short(entry.score) .. " " .. c.unit)
			local line = string.format("%d. %s - %s", i, entry.name, score)
			if entry.userId == me then
				line = "<b><font color=\"#EEC454\">" .. line .. "</font></b>"
			end
			table.insert(lines, line)
		end
		if not c.top or #c.top == 0 then
			table.insert(lines, "No scores yet - get going!")
		end
		refs.challenge.body.Text = table.concat(lines, "\n")
	elseif c and c.nextAt then
		refs.challenge.frame.Visible = true
		refs.challenge.title.Text = "🏆 Next business challenge"
		refs.challenge.body.Text = "Starts in " .. Format.time(c.nextAt - now)
	else
		refs.challenge.frame.Visible = false
	end
	-- Social event widget
	local s = g.social
	if s then
		refs.social.frame.Visible = true
		refs.social.title.Text = (s.type == "carmeet" and "🚘 Car Meet" or "🛥️ Yacht Party") .. "  ·  " .. Format.time(s.endsAt - now)
		refs.social.body.Text = string.format(
			"Hosted by %s · %d attending\n%s",
			s.host,
			s.attendees or 0,
			s.type == "carmeet" and "Bring your own car to Car Meet Plaza." or "Get near the host's yacht."
		)
	else
		refs.social.frame.Visible = false
	end
	-- Rare vehicle widget
	local rare = events and events.rare
	if rare then
		refs.rare.frame.Visible = true
		refs.rare.title.Text = "🚨 Rare vehicle in the city!  ·  " .. Format.time(rare.endsAt - now)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local dist = root and math.floor((root.Position - rare.pos).Magnitude) or 0
		refs.rare.body.Text = "Follow the golden beam and hold E to claim it first! (" .. dist .. " studs away)"
	else
		refs.rare.frame.Visible = false
	end
end

return HUD
