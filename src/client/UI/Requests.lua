-- Incoming requests (partnerships, trades, company invites) and the
-- welcome-back popup. Shows a popup with Accept / Decline and keeps a list
-- for the Social > Inbox tab.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local Theme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local Scale = require(script.Parent.Scale)
local State = require(script.Parent.Parent.State)

local Requests = {
	list = {},
	Changed = Util.Signal.new(),
}

local gui, popup, popupTitle, popupBody, acceptBtn, declineBtn
local queue = {}
local showing = nil
local seq = 0

local function describe(r)
	local d = r.data
	if r.kind == "partner" then
		return "🤝 Partnership proposal", d.name .. " wants to become your business partner. Partners earn +5% income while playing together."
	elseif r.kind == "trade" then
		return "💱 Trade offer from " .. d.name, "They give: " .. d.give .. "\nThey want: " .. d.want
	elseif r.kind == "company" then
		return "🏢 Company invitation", d.from .. " invited you to join " .. d.name .. " [" .. d.tag .. "]."
	end
	return "Request", ""
end
Requests.describe = describe

function Requests.respond(r, accept: boolean)
	local index = table.find(Requests.list, r)
	if index then
		table.remove(Requests.list, index)
	end
	if r.kind == "partner" then
		State.act("PartnerRespond", { userId = r.data.userId, accept = accept })
	elseif r.kind == "trade" then
		State.act("TradeRespond", { id = r.data.id, accept = accept })
	elseif r.kind == "company" then
		State.act("CompanyRespond", { id = r.data.id, accept = accept })
	end
	Requests.Changed:Fire()
end

local function showNext()
	if showing or #queue == 0 then
		return
	end
	local r = table.remove(queue, 1)
	if r.kind ~= "welcome" and not table.find(Requests.list, r) then
		showNext()
		return
	end
	showing = r
	if r.kind == "welcome" then
		popupTitle.Text = "🌅 Welcome back, Sheikh!"
		popupBody.Text = string.format(
			"While you were away for %s your empire earned <font color=\"#EEC454\"><b>%s</b></font> (%d%% offline efficiency, up to %s). Hire managers to earn more offline!",
			Format.time(r.data.away),
			Format.money(r.data.cash),
			math.floor(r.data.efficiency * 100),
			Format.time(r.data.seconds)
		)
		acceptBtn.Text = "Collect"
		declineBtn.Visible = false
	else
		local title, body = describe(r)
		popupTitle.Text = title
		popupBody.Text = body
		acceptBtn.Text = "Accept"
		declineBtn.Visible = true
	end
	popup.Visible = true
	if UserInputService:GetLastInputType().Name:sub(1, 7) == "Gamepad" then
		GuiService.SelectedObject = acceptBtn
	end
	if r.kind ~= "welcome" then
		task.delay(r.kind == "trade" and 55 or 60, function()
			if showing == r then
				popup.Visible = false
				showing = nil
				showNext()
			end
		end)
	end
end

local function close(accept: boolean)
	local r = showing
	showing = nil
	popup.Visible = false
	if GuiService.SelectedObject == acceptBtn or GuiService.SelectedObject == declineBtn then
		GuiService.SelectedObject = nil
	end
	if r and r.kind ~= "welcome" then
		Requests.respond(r, accept)
	end
	task.delay(0.3, showNext)
end

function Requests.init()
	gui = Kit.new("ScreenGui", {
		Name = "DSTRequests",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	popup = Kit.frame(gui, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.fromOffset(440, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.panel,
		Visible = false,
	})
	Scale.attach(popup)
	Kit.corner(popup, 14)
	Kit.stroke(popup, Theme.gold, 2)
	Kit.pad(popup, 14, 12)
	Kit.list(popup, 8)
	popupTitle = Kit.text(popup, "", 20, Theme.gold, Theme.black, { LayoutOrder = 1 })
	popupBody = Kit.text(popup, "", 15, Theme.text, Theme.font, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0) })
	local row = Kit.frame(popup, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 3 })
	Kit.list(row, 10, true, Enum.HorizontalAlignment.Right)
	declineBtn = Kit.button(row, "Decline", { color = Theme.red, size = UDim2.fromOffset(130, 38), layoutOrder = 1, onClick = function()
		close(false)
	end })
	acceptBtn = Kit.button(row, "Accept", { color = Theme.green, size = UDim2.fromOffset(130, 38), layoutOrder = 2, onClick = function()
		close(true)
	end })

	Remotes.event("Request").OnClientEvent:Connect(function(kind, data)
		seq += 1
		local r = { id = seq, kind = kind, data = data, receivedAt = os.clock() }
		if kind ~= "welcome" then
			table.insert(Requests.list, r)
			Requests.Changed:Fire()
			task.delay(kind == "trade" and 58 or 120, function()
				local i = table.find(Requests.list, r)
				if i then
					table.remove(Requests.list, i)
					Requests.Changed:Fire()
				end
			end)
		end
		table.insert(queue, r)
		showNext()
	end)
end

return Requests
