--!strict
-- Clicker upgrades menu.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Store = require(script.Parent.Parent.Store)
local Panels = require(script.Parent.Parent.Controllers.Panels)
local Notify = require(script.Parent.Parent.Controllers.Notify)
local Sound = require(script.Parent.Parent.Controllers.Sound)

local C = Theme.Colors
local F = Theme.Fonts

local function effectText(id: string, levels: { [string]: number }, rank: number): string
	if id == "clickValue" then
		return "+" .. Format.money(Formulas.clickValue(levels :: any, rank)) .. " per click"
	elseif id == "clickPower" then
		return string.format("x%.2f click multiplier • %s Big Score chance", 1 + 0.12 * levels.clickPower, Format.percent(Formulas.critChance(levels :: any)))
	elseif id == "passive" then
		return Format.money(Formulas.passivePerMinute(levels :: any, rank)) .. "/min into your Stash (cap " .. Format.money(Formulas.stashCap(levels :: any, rank)) .. ")"
	end
	return string.format("x%.1f XP from everything", Formulas.xpMultiplier(levels :: any))
end

local function build(body: ScrollingFrame, api: Panels.Api)
	local ids = {}
	for id in pairs(Upgrades) do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Upgrades[a].order < Upgrades[b].order
	end)
	local refreshers: { () -> () } = {}
	for i, id in ipairs(ids) do
		local def = Upgrades[id]
		local card = Lib.card({ Size = UDim2.new(1, -4, 0, 108), LayoutOrder = i, Parent = body })
		Lib.padding(14, 10).Parent = card
		Lib.label({ Text = def.icon, Font = F.heading, TextSize = 34, TextColor3 = C.gold, Size = UDim2.fromOffset(44, 44), TextXAlignment = Enum.TextXAlignment.Center, Parent = card })
		local name = Lib.label({ Font = F.heading, TextSize = 18, Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -230, 0, 22), Parent = card })
		Lib.label({ Text = def.description, TextSize = 13, TextColor3 = C.muted, Position = UDim2.fromOffset(54, 22), Size = UDim2.new(1, -230, 0, 34), Parent = card })
		local now = Lib.label({ Font = F.bold, TextSize = 13, TextColor3 = C.green, Position = UDim2.fromOffset(54, 58), Size = UDim2.new(1, -230, 0, 30), Parent = card })
		local cost = Lib.label({ Font = F.number, TextSize = 16, TextColor3 = C.goldLight, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(160, 22), TextXAlignment = Enum.TextXAlignment.Right, Parent = card })
		local function buy(count: number)
			local ok, msg = Store.request("BuyUpgrade", { id = id, count = count })
			if ok then
				Sound.play("Purchase")
				Notify.show(msg or "Upgraded", "success")
			else
				Notify.show(msg or "Cannot buy", "error")
			end
		end
		local b1 = Lib.button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -78, 1, 0), Size = UDim2.fromOffset(70, 36), Text = "BUY", Parent = card }, "gold", function()
			buy(1)
		end)
		local b10 = Lib.button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(70, 36), Text = "x10", Parent = card }, "dark", function()
			buy(10)
		end)
		table.insert(refreshers, function()
			local levels = Store.get("upgrades") or { clickValue = 0, clickPower = 0, passive = 0, xpMult = 0 }
			local rank = Store.get("rank") or 1
			local lvl = levels[id] or 0
			name.Text = string.format("%s  •  Lv %d / %d", string.upper(def.name), lvl, def.maxLevel)
			now.Text = "Now: " .. effectText(id, levels, rank)
			if lvl >= def.maxLevel then
				cost.Text = "MAXED"
				Lib.setEnabled(b1, false)
				Lib.setEnabled(b10, false)
			else
				local price = Formulas.upgradeCost(def.baseCost, def.growth, lvl)
				cost.Text = Format.money(price)
				local affordable = (Store.get("cash") or 0) >= price
				Lib.setEnabled(b1, affordable)
				Lib.setEnabled(b10, affordable)
				cost.TextColor3 = if affordable then C.goldLight else C.red
			end
		end)
	end
	local function refreshAll()
		for _, fn in ipairs(refreshers) do
			fn()
		end
	end
	refreshAll()
	api.track(Store.Changed:Connect(function(k)
		if k == "cash" or k == "upgrades" or k == "rank" then
			refreshAll()
		end
	end))
end

return {
	title = "Upgrades",
	subtitle = "Spend your hustle money. Prices rise with every level.",
	width = 640,
	height = 540,
	build = build,
}
