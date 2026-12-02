-- Empire Dashboard: one screen with net worth, income mix, oil production
-- pipeline, assets and rank progress.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)

local SOURCE_COLORS = {
	["crude sales"] = Color3.fromRGB(160, 120, 80),
	["refined sales"] = Color3.fromRGB(240, 190, 90),
	["contracts"] = Color3.fromRGB(110, 180, 255),
	["weekly contracts"] = Color3.fromRGB(90, 140, 230),
	["businesses"] = Color3.fromRGB(180, 125, 255),
	["clicking"] = Color3.fromRGB(80, 215, 130),
	["auto extractors"] = Color3.fromRGB(60, 190, 160),
}

local function buildOverview(container)
	local scroll = Kit.scroll(container)
	local top = Kit.stats(scroll, 4, 0)
	local mid = Kit.stats(scroll, 4, 1)

	-- rank progress
	local rankCard = Kit.card(scroll, 70, { LayoutOrder = 2 })
	Kit.pad(rankCard, 12, 8)
	local rankText = Kit.text(rankCard, "", 16, Theme.gold, Theme.black, { Size = UDim2.new(1, 0, 0, 22) })
	local rankBar, setRank = Kit.bar(rankCard, UDim2.new(1, 0, 0, 14), Theme.gold)
	rankBar.Position = UDim2.fromOffset(0, 30)

	-- income mix bars
	Kit.header(scroll, "💰 Revenue mix this session", 3)
	local mix = Kit.frame(scroll, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4 })
	Kit.list(mix, 6)
	local rows = {}

	-- production pipeline
	Kit.header(scroll, "🛢️ Oil pipeline", 5)
	local pipe = Kit.stats(scroll, 4, 6)

	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		top[1].caption.Text = "NET WORTH"
		top[1].value.Text = Format.money(calc.netWorth)
		top[2].caption.Text = "CASH"
		top[2].value.Text = Format.money(data.cash)
		top[3].caption.Text = "INCOME / SEC"
		top[3].value.Text = Format.money(calc.income)
		top[4].caption.Text = "CASH FLOW / MIN" -- income minus spending (purchases included)
		local l = calc.ledger
		local perMin = (l.recentIncome - l.recentExpense) / l.recentMinutes
		top[4].value.Text = Format.money(perMin)
		top[4].value.TextColor3 = perMin >= 0 and Theme.green or Theme.red

		local vehicles, properties, businesses = 0, 0, 0
		for _ in pairs(data.vehicles) do
			vehicles += 1
		end
		for _ in pairs(data.properties) do
			properties += 1
		end
		for _, lv in pairs(data.businesses) do
			if lv > 0 then
				businesses += 1
			end
		end
		mid[1].caption.Text = "BUSINESSES"
		mid[1].value.Text = businesses .. " · " .. Format.money(calc.businessIncome) .. "/s"
		mid[2].caption.Text = "VEHICLES"
		mid[2].value.Text = tostring(vehicles)
		mid[3].caption.Text = "PROPERTIES"
		mid[3].value.Text = tostring(properties)
		mid[4].caption.Text = "CLICK / PUMPS"
		mid[4].value.Text = calc.clicker and (Format.money(calc.clicker.value) .. " · " .. Format.money(calc.clicker.extractorIncome / 5) .. "/s") or "-"

		local rank = Ranks.get(data.rank)
		local nextRank = Ranks.List[data.rank + 1]
		if nextRank then
			rankText.Text = string.format("%s %s → %s %s  (%s / %s)", rank.icon, rank.name, nextRank.icon, nextRank.name, Format.money(calc.netWorth), Format.money(nextRank.netWorth))
			setRank((calc.netWorth - rank.netWorth) / (nextRank.netWorth - rank.netWorth), rank.color)
		else
			rankText.Text = "👑 Dubai Royalty - the very top!"
			setRank(1, rank.color)
		end

		-- revenue mix
		local list, total = {}, 0
		for source, amount in pairs(l.income) do
			if source ~= "deposit refunds" then
				table.insert(list, { source, amount })
				total += amount
			end
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		for i, entry in ipairs(list) do
			local row = rows[i]
			if not row then
				local f = Kit.frame(mix, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = i })
				local label = Kit.text(f, "", 14, Theme.text, Theme.bold, { Size = UDim2.new(0.34, 0, 1, 0) })
				local bar, set = Kit.bar(f, UDim2.new(0.66, 0, 0, 12), Theme.gold)
				bar.Position = UDim2.new(0.34, 0, 0.5, -6)
				row = { frame = f, label = label, set = set }
				rows[i] = row
			end
			row.frame.Visible = true
			row.label.Text = string.format("%s  %s", entry[1], Format.money(entry[2]))
			row.set(entry[2] / math.max(1, total), SOURCE_COLORS[entry[1]] or Theme.gold)
		end
		for i = #list + 1, #rows do
			rows[i].frame.Visible = false
		end

		pipe[1].caption.Text = "EXTRACTION"
		pipe[1].value.Text = Format.short(calc.production) .. " bbl/s"
		pipe[2].caption.Text = "REFINING"
		pipe[2].value.Text = Format.short(calc.refineryRate) .. " bbl/s"
		pipe[3].caption.Text = "FLEET"
		pipe[3].value.Text = Format.short(calc.fleetThroughput) .. " bbl/s"
		pipe[4].caption.Text = "STORAGE"
		pipe[4].value.Text = string.format("%d%%", math.floor((data.crude + data.refined) / math.max(1, calc.capacity) * 100))
	end
end

return {
	id = "dashboard",
	title = "Empire Dashboard",
	icon = "📊",
	tabs = {
		{ id = "overview", label = "Overview", build = buildOverview },
	},
}
