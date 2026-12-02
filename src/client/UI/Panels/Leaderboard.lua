-- Richest players: global (all servers) and this server.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)

local MEDALS = { "🥇", "🥈", "🥉" }

local function buildBoard(kind: string)
	return function(container)
		local scroll = Kit.scroll(container)
		local note = Kit.text(scroll, "", 14, Theme.muted, Theme.bold, { LayoutOrder = 0 })
		local rows = {}
		local me = Players.LocalPlayer.UserId
		local function row(i: number)
			if rows[i] then
				return rows[i]
			end
			local f = Kit.card(scroll, 44, { LayoutOrder = i })
			Kit.pad(f, 12, 0)
			local place = Kit.text(f, "", 18, Theme.gold, Theme.black, { Size = UDim2.new(0, 60, 1, 0) })
			local name = Kit.text(f, "", 17, Theme.text, Theme.bold, { Position = UDim2.fromOffset(60, 0), Size = UDim2.new(0.55, -60, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
			local worth = Kit.text(f, "", 17, Theme.green, Theme.black, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0.45, 0, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
			})
			rows[i] = { frame = f, place = place, name = name, worth = worth }
			return rows[i]
		end
		return function()
			local lb = State.global.leaderboard
			local list = lb and lb[kind] or {}
			if kind == "global" and #list == 0 then
				note.Text = "🌍 The global leaderboard updates every 2 minutes (needs a published game with DataStores)."
			elseif kind == "global" then
				note.Text = "🌍 The richest tycoons across every Dubai Sheikh Tycoon server"
			else
				note.Text = "🏙️ Tycoons in this server, live"
			end
			for i, e in ipairs(list) do
				local r = row(i)
				r.frame.Visible = true
				r.place.Text = MEDALS[i] or ("#" .. i)
				local rankText = ""
				if e.rankIndex then
					local rank = Ranks.get(e.rankIndex)
					rankText = rank.icon .. " "
					r.name.TextColor3 = rank.color
				else
					local rank = Ranks.get(Formulas.rankFor(e.netWorth))
					rankText = rank.icon .. " "
					r.name.TextColor3 = rank.color
				end
				r.name.Text = rankText .. e.name .. ((e.company and e.company ~= "") and (" [" .. e.company .. "]") or "")
				r.worth.Text = Format.money(e.netWorth)
				r.frame.BackgroundColor3 = e.userId == me and Color3.fromRGB(255, 205, 110) or Color3.new(1, 1, 1)
			end
			for i = #list + 1, #rows do
				rows[i].frame.Visible = false
			end
		end
	end
end

return {
	id = "leaderboard",
	title = "Richest Tycoons",
	icon = "🏆",
	tabs = {
		{ id = "global", label = "🌍 Global", build = buildBoard("global") },
		{ id = "server", label = "🏙️ This Server", build = buildBoard("server") },
	},
}
