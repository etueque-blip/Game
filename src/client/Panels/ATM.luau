--!strict
-- ATM: deposit / withdraw (server checks you are standing at an ATM).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Store = require(script.Parent.Parent.Store)
local Panels = require(script.Parent.Parent.Controllers.Panels)
local Notify = require(script.Parent.Parent.Controllers.Notify)
local Sound = require(script.Parent.Parent.Controllers.Sound)

local C = Theme.Colors
local F = Theme.Fonts

local function build(body: ScrollingFrame, api: Panels.Api)
	local info = Lib.card({ Size = UDim2.new(1, -4, 0, 80), Parent = body })
	Lib.padding(16, 10).Parent = info
	local cashL = Lib.label({ Font = F.number, TextSize = 22, TextColor3 = C.green, Size = UDim2.new(0.5, 0, 0, 28), Parent = info })
	local bankL = Lib.label({ Font = F.number, TextSize = 22, TextColor3 = C.goldLight, Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, 0, 0, 28), Parent = info })
	Lib.label({ Text = "Cash in hand can be confiscated if you are arrested. Money in the bank is safe.", TextSize = 13, TextColor3 = C.muted, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 32), Parent = info })
	local function refresh()
		cashL.Text = "CASH " .. Format.money(Store.get("cash") or 0)
		bankL.Text = "BANK " .. Format.money(Store.get("bank") or 0)
	end
	refresh()
	api.track(Store.Changed:Connect(function(k)
		if k == "cash" or k == "bank" then
			refresh()
		end
	end))

	local box = Lib.new("TextBox", {
		Size = UDim2.new(1, -4, 0, 44),
		BackgroundColor3 = C.panel3,
		Font = F.number,
		TextSize = 20,
		TextColor3 = C.text,
		PlaceholderText = "Amount (e.g. 5000)",
		PlaceholderColor3 = C.muted,
		Text = "",
		ClearTextOnFocus = false,
		Parent = body,
	}, { Lib.corner(8), Lib.stroke(C.line, 1) })

	local function send(op: string, amount: number)
		if amount <= 0 then
			Notify.show("Enter an amount", "error")
			return
		end
		local ok, msg = Store.request("Bank", { op = op, amount = math.floor(amount) })
		if ok then
			Sound.play("Cash")
		end
		Notify.show(msg or "", if ok then "money" else "error")
	end
	local function typed(): number
		local n = tonumber((box.Text:gsub("[^%d]", "")))
		return n or 0
	end

	local row = Lib.new("Frame", { Size = UDim2.new(1, -4, 0, 46), BackgroundTransparency = 1, Parent = body }, { Lib.list(Enum.FillDirection.Horizontal, 8) })
	Lib.button({ Size = UDim2.fromOffset(180, 44), Text = "DEPOSIT", Font = F.heading, Parent = row }, "gold", function()
		send("deposit", typed())
	end)
	Lib.button({ Size = UDim2.fromOffset(180, 44), Text = "WITHDRAW", Font = F.heading, Parent = row }, "dark", function()
		send("withdraw", typed())
	end)
	local row2 = Lib.new("Frame", { Size = UDim2.new(1, -4, 0, 46), BackgroundTransparency = 1, Parent = body }, { Lib.list(Enum.FillDirection.Horizontal, 8) })
	Lib.button({ Size = UDim2.fromOffset(180, 40), Text = "DEPOSIT ALL", Parent = row2 }, "green", function()
		send("deposit", Store.get("cash") or 0)
	end)
	Lib.button({ Size = UDim2.fromOffset(180, 40), Text = "WITHDRAW ALL", Parent = row2 }, "dark", function()
		send("withdraw", Store.get("bank") or 0)
	end)
end

return {
	title = "Empire Bank ATM",
	subtitle = "Keep your money safe from the police.",
	width = 560,
	height = 400,
	build = build,
}
