-- Business Empire panel: buy and upgrade businesses.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Businesses = require(Shared.Config.Businesses)
local Ranks = require(Shared.Config.Ranks)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)

local function nextMilestone(level: number)
	for i, m in ipairs(Businesses.MILESTONES) do
		if level < m then
			return m, i
		end
	end
	return nil, nil
end

local function buildList(container)
	local scroll = Kit.scroll(container)
	local stats = Kit.stats(scroll, 3, 0)
	local cards = {}
	for i, b in ipairs(Businesses.List) do
		local card = Kit.item(scroll, {
			order = i,
			icon = b.icon,
			title = b.name,
			desc = b.desc,
			button = "Buy",
			button2 = "x10",
			height = 112,
			onClick = function()
				local level = State.data.businesses[b.id] or 0
				if level <= 0 then
					State.act("BuyBusiness", { id = b.id })
				else
					State.act("UpgradeBusiness", { id = b.id, count = 1 })
				end
			end,
			onClick2 = function()
				State.act("UpgradeBusiness", { id = b.id, count = 10 })
			end,
		})
		card.button3 = Kit.button(card.right, "MAX", {
			size = UDim2.new(1, 0, 0, 24),
			textSize = 12,
			color = Theme.purple,
			layoutOrder = 3,
			onClick = function()
				State.act("UpgradeBusiness", { id = b.id, count = -1 })
			end,
		})
		card.button.Size = UDim2.new(1, 0, 0, 30)
		card.button2.Size = UDim2.new(1, 0, 0, 24)
		cards[b.id] = card
	end
	Kit.text(scroll, "💡 Businesses pay out every second, even while you sail or fly. Milestone levels (10, 25, 40, 50) double income. Managers boost business income.", 13, Theme.muted, Theme.font, {
		LayoutOrder = 50,
		Size = UDim2.new(1, 0, 0, 40),
	})

	return function()
		local data, calc = State.data, State.calc
		if not data then
			return
		end
		local owned = 0
		for _, level in pairs(data.businesses) do
			if level > 0 then
				owned += 1
			end
		end
		stats[1].caption.Text = "BUSINESS INCOME"
		stats[1].value.Text = Format.money(calc.businessIncome) .. "/s"
		stats[2].caption.Text = "BUSINESSES OWNED"
		stats[2].value.Text = owned .. " / " .. #Businesses.List
		stats[3].caption.Text = "INCOME BONUS"
		stats[3].value.Text = string.format("+%.0f%%", (Formulas.businessMult(data, calc.mods) - 1) * 100)
		for _, b in ipairs(Businesses.List) do
			local c = cards[b.id]
			local level = data.businesses[b.id] or 0
			if level <= 0 then
				c.title.Text = b.name
				c.info.Text = string.format("Earns %s/s at level 1", Format.short(Formulas.businessBaseIncome(b.id, 1) * Formulas.businessMult(data, calc.mods)))
				c.button2.Visible = false
				c.button3.Visible = false
				if data.rank < b.rank then
					Kit.setButton(c.button, "Rank: " .. Ranks.get(b.rank).name, false)
				else
					Kit.setButton(c.button, "Buy " .. Format.money(b.cost), data.cash >= b.cost)
				end
			else
				c.title.Text = string.format("%s  ·  Lv %d", b.name, level)
				local income = Formulas.businessIncome(data, b.id, calc.mods)
				local milestone, mIndex = nextMilestone(level)
				local text = Format.money(income) .. "/s"
				if milestone then
					text ..= string.format("  ·  Lv %d: %s (x2)", milestone, b.milestoneNames[mIndex])
				end
				c.info.Text = text
				c.button2.Visible = level < Businesses.MAX_LEVEL
				c.button3.Visible = level < Businesses.MAX_LEVEL
				if level >= Businesses.MAX_LEVEL then
					Kit.setButton(c.button, "MAX LEVEL", false)
				else
					local cost = Formulas.businessUpgradeCost(b.id, level)
					Kit.setButton(c.button, "Upgrade " .. Format.money(cost), data.cash >= cost)
					local cost10 = 0
					for l = level, math.min(level + 9, Businesses.MAX_LEVEL - 1) do
						cost10 += Formulas.businessUpgradeCost(b.id, l)
					end
					Kit.setButton(c.button2, "x10 " .. Format.money(cost10), data.cash >= cost)
					Kit.setButton(c.button3, "MAX", data.cash >= cost)
				end
			end
		end
	end
end

return {
	id = "business",
	title = "Business Empire",
	icon = "🏢",
	tabs = {
		{ id = "list", label = "Businesses", build = buildList },
	},
}
