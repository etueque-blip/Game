-- Goals panel: daily login rewards, daily missions, rank ladder, live
-- events calendar and settings.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Missions = require(Shared.Config.Missions)
local Events = require(Shared.Config.Events)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)

local function buildDaily(container)
	local scroll = Kit.scroll(container)
	local strip = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 110), LayoutOrder = 0 })
	Kit.new("UIGridLayout", {
		CellSize = UDim2.new(1 / 7, -6, 1, 0),
		CellPadding = UDim2.fromOffset(6, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = strip,
	})
	local days = {}
	for i, r in ipairs(Missions.DailyRewards) do
		local cell = Kit.frame(strip, { LayoutOrder = i, BackgroundColor3 = Theme.card })
		Kit.corner(cell, 10)
		local stroke = Kit.stroke(cell, Theme.stroke, 2)
		Kit.text(cell, "Day " .. r.day, 15, Theme.gold, Theme.black, { Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center })
		Kit.text(cell, r.crate and "👑" or (r.crudeMinutes and "🛢️" or "💰"), 30, Theme.text, Theme.bold, {
			Position = UDim2.fromOffset(0, 26),
			Size = UDim2.new(1, 0, 0, 38),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Kit.text(cell, r.label, 12, Theme.muted, Theme.bold, {
			Position = UDim2.new(0, 0, 1, -34),
			Size = UDim2.new(1, 0, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		days[i] = { cell = cell, stroke = stroke }
	end
	local claim = Kit.item(scroll, {
		order = 1,
		icon = "🎁",
		title = "Daily reward",
		button = "Claim",
		onClick = function()
			State.act("ClaimDaily")
		end,
	})
	Kit.text(scroll, "Log in every day to grow your streak. Day 7 gives a Royal Crate with a rare vehicle! Missing a day resets the streak.", 13, Theme.muted, Theme.font, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 36) })
	return function()
		local calc = State.calc
		if not calc or not calc.daily then
			return
		end
		local d = calc.daily
		for i, cell in ipairs(days) do
			local isNext = i == d.nextDay
			cell.stroke.Color = isNext and Theme.gold or Theme.stroke
			cell.cell.BackgroundColor3 = (i < d.nextDay and d.canClaim) and Theme.cardHover or Theme.card
		end
		if d.canClaim then
			claim.title.Text = "Day " .. d.nextDay .. " reward is ready!"
			claim.desc.Text = "Streak: " .. (d.nextDay - 1) .. " day(s) in a row"
			claim.info.Text = "≈ " .. Format.money(d.preview) .. (Missions.DailyRewards[d.nextDay].crate and " + Royal Crate" or "")
			Kit.setButton(claim.button, "Claim", true)
		else
			claim.title.Text = "Reward claimed today ✅"
			claim.desc.Text = "Current streak: " .. d.streak .. " day(s)"
			claim.info.Text = "Next reward in " .. Format.time(d.nextResetAt - State.now())
			Kit.setButton(claim.button, "Come back tomorrow", false)
		end
	end
end

local function buildMissions(container)
	local scroll = Kit.scroll(container)
	local header = Kit.header(scroll, "", 0)
	local cards = {}
	for i = 1, Missions.DAILY_COUNT do
		cards[i] = Kit.item(scroll, {
			order = i,
			icon = "🎯",
			title = "",
			button = "Claim",
			onClick = function()
				State.act("ClaimMission", { index = i })
			end,
		})
		local bar, set = Kit.bar(cards[i].frame, UDim2.new(1, -220, 0, 8), Theme.green)
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.new(0, 50, 1, -24)
		cards[i].setBar = set
	end
	local bonus = Kit.item(scroll, {
		order = 10,
		icon = "🏅",
		title = "Complete all daily missions",
		button = "Claim bonus",
		onClick = function()
			State.act("ClaimMissionBonus")
		end,
	})
	local weekend = Kit.text(scroll, "", 13, Theme.purple, Theme.bold, { LayoutOrder = 11 })
	return function()
		local data, calc = State.data, State.calc
		if not data or not calc.missions then
			return
		end
		header.Text = "🎯 Daily Business Missions · new missions in " .. Format.time(calc.daily.nextResetAt - State.now())
		local allClaimed = true
		for i, card in ipairs(cards) do
			local m = calc.missions[i]
			card.frame.Visible = m ~= nil
			if m then
				card.title.Text = m.text
				local done = m.progress >= m.target
				local progress = m.money and (Format.money(m.progress) .. " / " .. Format.money(m.target)) or (Format.short(m.progress) .. " / " .. Format.short(m.target))
				card.desc.Text = progress
				card.info.Text = "Reward " .. Format.money(m.reward)
				card.setBar(m.progress / math.max(1, m.target), done and Theme.gold or Theme.green)
				if m.claimed then
					Kit.setButton(card.button, "✅ Claimed", false)
				else
					allClaimed = false
					Kit.setButton(card.button, done and "Claim" or "In progress", done)
				end
			end
		end
		bonus.info.Text = "Bonus " .. Format.money(calc.missionBonus or 0)
		bonus.desc.Text = "Claim all three missions to unlock the daily bonus."
		Kit.setButton(bonus.button, data.missions.bonus and "✅ Claimed" or "Claim bonus", allClaimed and not data.missions.bonus)
		local mult = calc.mods and calc.mods.missionMult or 1
		weekend.Text = mult > 1 and ("🎉 Weekend bonus: mission rewards x" .. mult .. "!") or ""
	end
end

local function buildRanks(container)
	local scroll = Kit.scroll(container)
	local cards = {}
	for i, rank in ipairs(Ranks.List) do
		cards[i] = Kit.item(scroll, {
			order = i,
			icon = rank.icon,
			title = rank.name,
			desc = table.concat(rank.perks, " · "),
			buttons = 0,
			height = 96,
		})
		cards[i].title.TextColor3 = rank.color
	end
	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		for i, rank in ipairs(Ranks.List) do
			local c = cards[i]
			local reward = rank.reward and rank.reward.cash or 0
			if data.rank >= i then
				c.info.Text = "✅ Achieved" .. (reward > 0 and (" · reward " .. Format.money(reward)) or "")
				c.info.TextColor3 = Theme.green
			else
				local need = rank.netWorth - calc.netWorth
				c.info.Text = string.format("Net worth %s · %s to go%s", Format.money(rank.netWorth), Format.money(math.max(0, need)), reward > 0 and (" · reward " .. Format.money(reward)) or "")
				c.info.TextColor3 = Theme.gold
			end
		end
	end
end

local function buildCalendar(container)
	local scroll = Kit.scroll(container)
	local now = Kit.item(scroll, { order = 0, icon = "📅", title = "", buttons = 0, height = 100 })
	local weekend = Kit.item(scroll, { order = 1, icon = Events.Weekend.icon, title = Events.Weekend.name, desc = Events.Weekend.desc, buttons = 0 })
	Kit.header(scroll, "🗓️ Dubai seasonal events", 2)
	local cards = {}
	for i, s in ipairs(Events.Seasons) do
		cards[s.id] = Kit.item(scroll, {
			order = 2 + i,
			icon = s.icon,
			title = s.name,
			desc = s.desc,
			buttons = 0,
			info = string.format("%02d/%02d - %02d/%02d (UTC)", s.startDay, s.startMonth, s.endDay, s.endMonth),
		})
	end
	return function()
		local g = State.global
		local events = g.events
		local market = g.market
		local lines = {}
		if events and events.season then
			table.insert(lines, events.season.icon .. " " .. events.season.name .. " is live!")
		end
		if events and events.weekend then
			table.insert(lines, "🎉 Weekend Oil Boom is live!")
		end
		if market and market.event then
			table.insert(lines, "📰 " .. market.event.name)
		end
		now.title.Text = "Happening now"
		now.desc.Text = #lines > 0 and table.concat(lines, "\n") or "No special events right now."
		local nextRare = events and events.nextRareAt
		now.info.Text = (events and events.rare) and "🚨 A rare vehicle is waiting in the city!" or (nextRare and ("Next rare vehicle sighting in ~" .. Format.time(nextRare - State.now())) or "")
		weekend.info.Text = (events and events.weekend) and "✅ Active now" or "Every Saturday & Sunday (UTC)"
		for id, card in pairs(cards) do
			local active = events and events.season and events.season.id == id
			card.title.TextColor3 = active and Theme.gold or Theme.text
		end
	end
end

local function buildSettings(container)
	local scroll = Kit.scroll(container)
	local sfx = Kit.item(scroll, {
		order = 1,
		icon = "🔊",
		title = "Sound effects",
		desc = "UI clicks, cash and notification sounds.",
		button = "Toggle",
		onClick = function()
			State.act("SetSetting", { key = "sfx", value = not State.data.settings.sfx }, true)
		end,
	})
	local spawn = Kit.item(scroll, {
		order = 2,
		icon = "📍",
		title = "Spawn location",
		desc = "Where you appear when you join or respawn.",
		button = "Change",
		onClick = function()
			local order = { "plot", "mansion", "city" }
			local current = State.data.settings.spawnAt
			local i = table.find(order, current) or 1
			State.act("SetSetting", { key = "spawnAt", value = order[(i % #order) + 1] }, true)
		end,
	})
	Kit.header(scroll, "🎮 Controls", 3)
	Kit.text(scroll, table.concat({
		"<b>PC</b>: WASD to walk/drive · E interact · 1-9 open menus · E/Q climb & descend in aircraft · Space to exit vehicles",
		"<b>Mobile & tablet</b>: thumbstick to move/drive · tap prompts · on-screen ▲▼ buttons for aircraft",
		"<b>Console</b>: left stick to move · RT/LT throttle · Y focus the menu · B close windows · R1/L1 climb/descend",
	}, "\n"), 14, Theme.text, Theme.font, { LayoutOrder = 4, AutomaticSize = Enum.AutomaticSize.Y })
	return function()
		local data = State.data
		if not data then
			return
		end
		sfx.info.Text = data.settings.sfx and "On" or "Off"
		Kit.setButton(sfx.button, data.settings.sfx and "Turn off" or "Turn on", true)
		local names = { plot = "My oil field", mansion = "My mansion (if owned)", city = "Downtown Dubai" }
		spawn.info.Text = names[data.settings.spawnAt] or data.settings.spawnAt
	end
end

return {
	id = "goals",
	title = "Goals & Rewards",
	icon = "🎯",
	tabs = {
		{ id = "daily", label = "Daily Reward", build = buildDaily },
		{ id = "missions", label = "Missions", build = buildMissions },
		{ id = "ranks", label = "Ranks", build = buildRanks },
		{ id = "events", label = "Events", build = buildCalendar },
		{ id = "settings", label = "Settings", build = buildSettings },
	},
}
