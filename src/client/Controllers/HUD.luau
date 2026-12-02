--!strict
-- Always-visible HUD: cash, bank, level + rank, XP bar, district, navigation bar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Root = require(script.Parent.Parent.UI.Root)
local Store = require(script.Parent.Parent.Store)
local Effects = require(script.Parent.Effects)

local HUD = {}
local C = Theme.Colors
local F = Theme.Fonts

HUD.navButtons = {} :: { [string]: TextButton }
local navBar: Frame
local onNav: ((string) -> ())? = nil

local displayedCash = 0
local targetCash = 0
local cashLabel: TextLabel
local bankLabel: TextLabel

local function moneyPanel(parent: Frame)
	local panel = Lib.new("Frame", {
		Name = "Money",
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.fromOffset(300, 132),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.1,
		Parent = parent,
	}, { Lib.corner(14), Lib.stroke(C.gold, 1.2, 0.35), Lib.padding(14, 10) })
	Lib.new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(34, 32, 28), Color3.fromRGB(12, 12, 14)),
		Rotation = 90,
		Parent = panel,
	})
	-- level badge
	local badge = Lib.new("Frame", {
		Size = UDim2.fromOffset(54, 54),
		BackgroundColor3 = C.gold,
		Parent = panel,
	}, { Lib.corner(27), Lib.goldGradient(), Lib.stroke(C.goldLight, 2, 0.2) })
	local levelLabel = Lib.label({
		Text = "1",
		Font = F.number,
		TextSize = 24,
		TextColor3 = Color3.fromRGB(25, 18, 6),
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = badge,
	})
	Lib.label({
		Text = "LVL",
		Font = F.heading,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(60, 45, 10),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 12),
		Parent = badge,
	})
	local rankLabel = Lib.label({
		Text = "NOBODY",
		Font = F.title,
		TextSize = 24,
		TextColor3 = C.goldLight,
		Position = UDim2.fromOffset(64, 0),
		Size = UDim2.new(1, -64, 0, 28),
		Parent = panel,
	})
	local xpText = Lib.label({
		Text = "0 / 100 XP",
		Font = F.body,
		TextSize = 13,
		TextColor3 = C.muted,
		Position = UDim2.fromOffset(64, 26),
		Size = UDim2.new(1, -64, 0, 16),
		Parent = panel,
	})
	local _, setXp = Lib.bar({ Position = UDim2.fromOffset(64, 44), Size = UDim2.new(1, -64, 0, 9), Parent = panel })

	cashLabel = Lib.label({
		Text = "$0",
		Font = F.number,
		TextSize = 30,
		TextColor3 = C.green,
		Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 0, 34),
		Parent = panel,
	})
	bankLabel = Lib.label({
		Text = "BANK  $0",
		Font = F.bold,
		TextSize = 15,
		TextColor3 = C.muted,
		Position = UDim2.fromOffset(0, 94),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = panel,
	})
	local cashScale = Lib.new("UIScale", { Parent = cashLabel })

	local function refreshLevel()
		local level = Store.get("level") or 1
		local xp = Store.get("xp") or 0
		local need = Formulas.xpToNext(level)
		levelLabel.Text = tostring(level)
		xpText.Text = string.format("%s / %s XP", Format.commas(xp), Format.commas(need))
		setXp(xp / need)
		local rank = Ranks[Store.get("rank") or 1]
		rankLabel.Text = string.upper(rank.name)
		rankLabel.TextColor3 = rank.color:Lerp(C.goldLight, 0.4)
		local nextRank = Ranks[(Store.get("rank") or 1) + 1]
		if nextRank and level >= nextRank.level then
			xpText.Text ..= "   •   PROMOTION READY"
			xpText.TextColor3 = C.goldLight
		else
			xpText.TextColor3 = C.muted
		end
	end
	Store.watch("xp", refreshLevel)
	Store.watch("level", refreshLevel)
	Store.watch("rank", refreshLevel)
	Store.watch("cash", function(v)
		targetCash = v or 0
	end)
	Store.watch("bank", function(v)
		bankLabel.Text = "BANK  " .. Format.money(v or 0)
	end)
	Effects.MoneyPulse:Connect(function()
		cashScale.Scale = 1.25
		Lib.tween(cashScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	-- smooth counting cash display
	RunService.RenderStepped:Connect(function(dt)
		if displayedCash ~= targetCash then
			local diff = targetCash - displayedCash
			local step = diff * math.min(1, dt * 10)
			if math.abs(diff) < 1 then
				displayedCash = targetCash
			else
				displayedCash += step
			end
			cashLabel.Text = Format.money(math.floor(displayedCash + 0.5))
		end
	end)
end

local function districtLabel(parent: Frame)
	local label = Lib.label({
		Name = "District",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(420, 26),
		Font = F.title,
		TextSize = 24,
		TextColor3 = C.goldLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		Parent = parent,
	})
	local sub = Lib.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 36),
		Size = UDim2.fromOffset(420, 16),
		Font = F.bold,
		TextSize = 13,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.6,
		Parent = parent,
	})
	HUD.districtSub = sub
	local current = ""
	task.spawn(function()
		while true do
			local char = Players.LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local id = Layout.districtAt(root.Position)
				if id ~= current then
					current = id
					local d = Layout.Districts[id]
					label.Text = string.upper(d.name)
					label.TextTransparency = 1
					Lib.tween(label, 0.6, { TextTransparency = 0 })
				end
				HUD.currentDistrict = id
			end
			task.wait(0.5)
		end
	end)
end

export type NavItem = { id: string, label: string, icon: string }

function HUD.setNavHandler(fn: (string) -> ())
	onNav = fn
end

function HUD.addNav(item: NavItem, order: number)
	local b = Lib.button({
		Name = item.id,
		Size = UDim2.fromOffset(74, 64),
		LayoutOrder = order,
		Text = "",
		Parent = navBar,
	}, "dark", function()
		if onNav then
			onNav(item.id)
		end
	end)
	Lib.label({
		Text = item.icon,
		Font = F.heading,
		TextSize = 24,
		TextColor3 = C.gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, 30),
		Parent = b,
	})
	Lib.label({
		Text = string.upper(item.label),
		Font = F.bold,
		TextSize = 11,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 0, 14),
		Parent = b,
	})
	local dot = Lib.new("Frame", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = C.red,
		Visible = false,
		Parent = b,
	}, { Lib.corner(5) })
	local _ = dot
	HUD.navButtons[item.id] = b
	return b
end

function HUD.setBadge(id: string, on: boolean)
	local b = HUD.navButtons[id]
	local dot = b and b:FindFirstChild("Badge") :: Frame?
	if dot then
		dot.Visible = on
	end
end

function HUD.init()
	local hud = Root.layers.hud
	moneyPanel(hud)
	districtLabel(hud)
	navBar = Lib.new("Frame", {
		Name = "Nav",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(0, 72),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.15,
		Parent = hud,
	}, {
		Lib.corner(16),
		Lib.stroke(C.gold, 1, 0.5),
		Lib.padding(6, 4),
		Lib.list(Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center),
	})
	HUD.navBar = navBar
end

return HUD
