--!strict
-- Taxi stand menu: fast travel to every landmark.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Root = require(script.Parent.Parent.UI.Root)
local Store = require(script.Parent.Parent.Store)
local Panels = require(script.Parent.Parent.Controllers.Panels)
local Notify = require(script.Parent.Parent.Controllers.Notify)
local Sound = require(script.Parent.Parent.Controllers.Sound)

local C = Theme.Colors
local F = Theme.Fonts

local CATEGORY_ICON: { [string]: string } = {
	home = "⌂",
	business = "$",
	police = "★",
	government = "♜",
	bank = "₿",
	job = "⚒",
	crime = "☠",
	trade = "◆",
	vehicles = "◉",
	mafia = "♛",
}

local function fadeRide(destName: string)
	local overlay = Lib.new("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 60,
		Parent = Root.layers.effects,
	})
	local label = Lib.label({
		Text = "TAXI TO " .. string.upper(destName) .. "...",
		Font = F.title,
		TextSize = 40,
		TextColor3 = C.goldLight,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 61,
		Parent = overlay,
	})
	Lib.tween(overlay, 0.5, { BackgroundTransparency = 0 })
	Lib.tween(label, 0.5, { TextTransparency = 0 })
	task.delay(1.6, function()
		Lib.tween(overlay, 0.6, { BackgroundTransparency = 1 })
		Lib.tween(label, 0.6, { TextTransparency = 1 })
		task.wait(0.65)
		overlay:Destroy()
	end)
end

local function build(body: ScrollingFrame, api: Panels.Api)
	local standId = api.context
	local here: Vector3? = nil
	for _, s in ipairs(Layout.TaxiStands) do
		if s.id == standId then
			here = s.pos
		end
	end
	if not here then
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		here = if root then root.Position else Vector3.zero
	end
	for i, loc in ipairs(Layout.MapLocations) do
		local fare = 25 + math.floor(((here :: Vector3) - loc.pos).Magnitude * 0.06)
		local card = Lib.card({ Size = UDim2.new(1, -4, 0, 52), LayoutOrder = i, Parent = body })
		Lib.padding(12, 6).Parent = card
		Lib.label({ Text = CATEGORY_ICON[loc.category] or "•", Font = F.heading, TextSize = 22, TextColor3 = C.gold, Size = UDim2.fromOffset(30, 40), TextXAlignment = Enum.TextXAlignment.Center, Parent = card })
		Lib.label({ Text = loc.name, Font = F.bold, TextSize = 15, Position = UDim2.fromOffset(38, 2), Size = UDim2.new(1, -200, 0, 20), Parent = card })
		Lib.label({ Text = Layout.Districts[Layout.districtAt(loc.pos)].name, TextSize = 12, TextColor3 = C.muted, Position = UDim2.fromOffset(38, 22), Size = UDim2.new(1, -200, 0, 16), Parent = card })
		Lib.button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(140, 36), Text = "GO  " .. Format.money(fare), Parent = card }, "gold", function()
			local ok, msg = Store.request("Taxi", { dest = loc.id })
			if ok then
				Sound.play("CallAccept")
				Panels.close()
				fadeRide(loc.name)
			else
				Notify.show(msg or "No ride", "error")
			end
		end)
	end
end

return {
	title = "Taxi",
	subtitle = "Ride anywhere in the city. Pay with cash or bank.",
	width = 600,
	height = 520,
	build = build,
}
