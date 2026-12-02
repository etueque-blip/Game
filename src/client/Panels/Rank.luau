--!strict
-- Rank ladder + promotion + outfit setting.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Store = require(script.Parent.Parent.Store)
local Panels = require(script.Parent.Parent.Controllers.Panels)
local Notify = require(script.Parent.Parent.Controllers.Notify)

local C = Theme.Colors
local F = Theme.Fonts

local function build(body: ScrollingFrame, api: Panels.Api)
	local rankId = Store.get("rank") or 1
	local level = Store.get("level") or 1
	local nextRank = Ranks[rankId + 1]

	local head = Lib.card({ Size = UDim2.new(1, -4, 0, 120), LayoutOrder = 0, Parent = body })
	Lib.padding(16, 12).Parent = head
	local title = Lib.label({ Text = string.upper(Ranks[rankId].name), Font = F.title, TextSize = 40, TextColor3 = C.goldLight, Size = UDim2.new(1, 0, 0, 44), Parent = head })
	Lib.goldGradient().Parent = title
	if nextRank then
		local cash = (Store.get("cash") or 0) + (Store.get("bank") or 0)
		local ready = level >= nextRank.level and cash >= nextRank.fee
		Lib.label({
			Text = string.format("Next: %s  •  needs Level %d (you: %d)  •  fee %s (cash + bank)", nextRank.name, nextRank.level, level, Format.money(nextRank.fee)),
			TextSize = 14,
			TextColor3 = C.muted,
			Position = UDim2.fromOffset(0, 46),
			Size = UDim2.new(1, -170, 0, 40),
			Parent = head,
		})
		local b = Lib.button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(150, 42), Text = "PROMOTE", Font = F.heading, Parent = head }, "gold", function()
			local ok, msg = Store.request("Promote")
			if not ok then
				Notify.show(msg or "Not yet", "error")
			end
			api.rebuild()
		end)
		Lib.setEnabled(b, ready)
	else
		Lib.label({ Text = "You rule the city. There is no one above you.", TextSize = 15, TextColor3 = C.text, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 20), Parent = head })
	end

	for i, r in ipairs(Ranks) do
		local owned = i <= rankId
		local row = Lib.card({ Size = UDim2.new(1, -4, 0, 58), LayoutOrder = i, BackgroundColor3 = if i == rankId then C.panel3 else C.panel2, Parent = body })
		Lib.padding(14, 6).Parent = row
		Lib.label({ Text = string.format("%d. %s", i, string.upper(r.name)), Font = F.heading, TextSize = 16, TextColor3 = if owned then r.color:Lerp(C.goldLight, 0.3) else C.muted, Size = UDim2.new(0.5, 0, 0, 20), Parent = row })
		Lib.label({ Text = string.format("Lv %d  •  %s", r.level, Format.money(r.fee)), Font = F.bold, TextSize = 13, TextColor3 = C.muted, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.5, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
		Lib.label({ Text = table.concat(r.perks, "  •  "), TextSize = 12, TextColor3 = if owned then C.text else C.muted, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 24), Parent = row })
	end

	local settings = Store.get("settings") or { outfit = true }
	local opt = Lib.card({ Size = UDim2.new(1, -4, 0, 56), LayoutOrder = 100, Parent = body })
	Lib.padding(14, 8).Parent = opt
	Lib.label({ Text = "Wear rank outfit (turn off to keep your own avatar clothes)", TextSize = 14, Size = UDim2.new(1, -120, 1, 0), Parent = opt })
	Lib.button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(100, 36), Text = if settings.outfit then "ON" else "OFF", Parent = opt }, if settings.outfit then "green" else "dark", function()
		local ok, msg = Store.request("SetOutfit", not settings.outfit)
		Notify.show(msg or "", if ok then "success" else "error")
		task.wait(0.3)
		api.rebuild()
	end)

	api.track(Store.Changed:Connect(function(k)
		if k == "rank" or k == "level" then
			api.rebuild()
		end
	end))
end

return {
	title = "Rank",
	subtitle = "Earn XP for levels, pay tribute to rise through the family.",
	width = 640,
	height = 560,
	build = build,
}
