-- Rank progression (Oil Worker -> Dubai Royalty), rank rewards and the
-- overhead name tags showing rank, company and VIP status.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Vehicles = require(Shared.Config.Vehicles)
local Paints = require(Shared.Config.Paints)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local Registry = require(script.Parent.Parent.Registry)

local RankService = {}

local EffectEvent = Remotes.event("Effect")

local function ps()
	return Registry.PlayerState
end

-- Name tag ----------------------------------------------------------------------------
local function buildTag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local existing = head:FindFirstChild("DSTNameTag")
	if existing then
		existing:Destroy()
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "DSTNameTag"
	gui.Size = UDim2.fromOffset(220, 64)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 110
	gui.LightInfluence = 0
	gui.Adornee = head
	gui.Parent = head

	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = gui

	local function line(name: string, order: number, height: number, font: Enum.Font)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.LayoutOrder = order
		l.Size = UDim2.new(1, 0, 0, height)
		l.BackgroundTransparency = 1
		l.TextScaled = true
		l.Font = font
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextStrokeTransparency = 0.4
		l.RichText = true
		l.Parent = gui
		return l
	end
	line("Company", 1, 14, Enum.Font.GothamBold)
	line("Name", 2, 24, Enum.Font.GothamBlack)
	line("Rank", 3, 18, Enum.Font.GothamBold)
	RankService.updateTag(player)
end

function RankService.updateTag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local gui = head and head:FindFirstChild("DSTNameTag")
	if not gui then
		return
	end
	local index = player:GetAttribute("RankIndex") or 1
	local rank = Ranks.get(index)
	local tag = player:GetAttribute("CompanyTag")
	local vip = player:GetAttribute("VIP")
	local nameLabel = gui:FindFirstChild("Name") :: TextLabel
	local rankLabel = gui:FindFirstChild("Rank") :: TextLabel
	local companyLabel = gui:FindFirstChild("Company") :: TextLabel
	local crown = index >= 7 and "👑 " or (index >= 6 and "🦅 " or "")
	nameLabel.Text = crown .. player.DisplayName
	nameLabel.TextColor3 = index >= 6 and Color3.fromRGB(255, 215, 90) or Color3.new(1, 1, 1)
	rankLabel.Text = rank.icon .. " " .. rank.name .. (vip and "  🕶️ VIP" or "")
	rankLabel.TextColor3 = rank.color
	companyLabel.Text = (tag and tag ~= "") and ("[" .. tag .. "]") or ""
	companyLabel.TextColor3 = Color3.fromRGB(150, 220, 255)
end

-- Rank ups ------------------------------------------------------------------------------
local function grantRewards(profile, rankIndex: number)
	local data = profile.data
	local key = tostring(rankIndex)
	if data.rewardsClaimed[key] then
		return
	end
	data.rewardsClaimed[key] = true
	local rank = Ranks.get(rankIndex)
	local reward = rank.reward or {}
	local parts = {}
	if reward.cash and reward.cash > 0 then
		ps().addCash(profile, reward.cash, "rank rewards", false)
		table.insert(parts, Format.money(reward.cash))
	end
	for _, paintId in ipairs(reward.paints or {}) do
		data.unlockedPaints[paintId] = true
		table.insert(parts, Paints.ById[paintId].name .. " paint")
	end
	for _, vehicleId in ipairs(reward.vehicles or {}) do
		local ok = Registry.ShopService.grantVehicle(profile, vehicleId, false)
		if ok then
			table.insert(parts, Vehicles.ById[vehicleId].name)
		end
	end
	return table.concat(parts, ", ")
end

function RankService.check(profile)
	local data = profile.data
	local target = Formulas.rankFor(Formulas.netWorth(data))
	if target <= data.rank then
		return
	end
	local player = profile.player
	for r = data.rank + 1, target do
		data.rank = r
		local rewards = grantRewards(profile, r)
		local rank = Ranks.get(r)
		ps().notify(player, rank.icon .. " RANK UP! You are now " .. rank.name .. "!" .. ((rewards and rewards ~= "") and (" Rewards: " .. rewards) or ""), "rank")
		ps().notifyAll("🎉 " .. player.DisplayName .. " is now " .. rank.name .. "!", "event")
		EffectEvent:FireClient(player, "rankup", { rank = r })
		if r >= 5 and Registry.SocialService then
			Registry.SocialService.crossServerAnnounce(player.DisplayName .. " became " .. rank.name .. "!")
		end
	end
	ps().invalidateMods(profile)
	ps().updateLeaderstats(profile)
	RankService.updateTag(player)
	Registry.PlotService.refresh(profile)
	ps().flush(profile)
end

function RankService.Start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			task.wait(0.2)
			buildTag(player)
		end)
		if player.Character then
			task.spawn(buildTag, player)
		end
		player:GetAttributeChangedSignal("RankIndex"):Connect(function()
			RankService.updateTag(player)
		end)
		player:GetAttributeChangedSignal("CompanyTag"):Connect(function()
			RankService.updateTag(player)
		end)
		player:GetAttributeChangedSignal("VIP"):Connect(function()
			RankService.updateTag(player)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	Registry.PlayerState.ProfileLoaded:Connect(function(_player, profile)
		-- grant any rewards missed (e.g. rank reached while offline)
		for r = 2, profile.data.rank do
			grantRewards(profile, r)
		end
		RankService.check(profile)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, profile in ipairs(Registry.PlayerState.all()) do
				local ok, err = pcall(RankService.check, profile)
				if not ok then
					warn("[RankService] check error:", err)
				end
			end
		end
	end)
end

return RankService
