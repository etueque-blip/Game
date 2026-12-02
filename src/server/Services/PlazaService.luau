--!strict
-- Spawn plaza features:
--   * Daily Reward chest (physical collect, 7-day streak)
--   * Taxi fast travel between stands and every landmark (paid, validated)
--   * Live leaderboard board + Roblox player-list stats (leaderstats)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Remote = require(script.Parent.Parent.Core.Remote)

local PlazaService = {}

local State: any
local Economy: any
local Progression: any
local Collect: any

local DAILY_COOLDOWN = 20 * 3600
local STREAK_RESET = 48 * 3600

function PlazaService:Init(services: any)
	State = services.StateService
	Economy = services.EconomyService
	Progression = services.ProgressionService
	Collect = services.CollectService
end

-- Daily reward ------------------------------------------------------------------
function PlazaService.dailyReward(level: number, streak: number): number
	return math.floor((300 + 120 * level) * (1 + 0.25 * (math.clamp(streak, 1, 7) - 1)))
end

local function claimDaily(player: Player): (number, string?)
	local d = State:Data(player)
	local now = os.time()
	local since = now - d.daily.last
	if d.daily.last > 0 and since < DAILY_COOLDOWN then
		return 0, "Daily reward ready again in " .. Format.time(DAILY_COOLDOWN - since)
	end
	local streak = if d.daily.last > 0 and since < STREAK_RESET then d.daily.streak + 1 else 1
	streak = math.min(streak, 7)
	d.daily.last = now
	d.daily.streak = streak
	State:Mark(player, "daily")
	local amount = PlazaService.dailyReward(d.level, streak)
	Progression:AddXp(player, 40 * streak, "daily")
	return amount, string.format("Daily reward! Day %d streak: %s", streak, Format.money(amount))
end

-- Taxi ------------------------------------------------------------------------------
function PlazaService.fare(from: Vector3, to: Vector3): number
	return 25 + math.floor((from - to).Magnitude * 0.06)
end

local function nearStand(player: Player): any?
	for _, stand in ipairs(Layout.TaxiStands) do
		if Remote.near(player, stand.pos, 14) then
			return stand
		end
	end
	return nil
end

local function taxi(player: Player, payload: any): (boolean, string?)
	local p = Remote.V.table(payload)
	local dest = p and Remote.V.str(p.dest, 32)
	if not dest then
		return false, "Pick a destination"
	end
	local drop = Layout.dropoff(dest)
	local loc = Layout.findLocation(dest)
	if not drop or not loc then
		return false, "Unknown destination"
	end
	local stand = nearStand(player)
	if not stand then
		return false, "Walk to a TAXI stand first."
	end
	local session = State:Session(player)
	if session and session.jailed then
		return false, "Not from a jail cell."
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Sit then
		return false, "Get out of your seat first."
	end
	local fare = PlazaService.fare(stand.pos, loc.pos)
	if not Economy:Spend(player, fare, true, "taxi") then
		return false, "The ride costs " .. Format.money(fare) .. "."
	end
	local d = State:Data(player)
	d.stats.taxis += 1
	State:Mark(player, "stats")
	task.delay(0.9, function()
		if player.Character == char and char.Parent then
			char:PivotTo(drop)
		end
	end)
	return true, string.format("Taxi to %s (%s)", loc.name, Format.money(fare))
end

-- Leaderboard ------------------------------------------------------------------------
local boardRows: { TextLabel } = {}

local function setupBoard(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 140
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.16, 0)
	title.Font = Enum.Font.Garamond
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(245, 215, 120)
	title.Text = "RICHEST IN THE CITY"
	title.Parent = gui
	for i = 1, 8 do
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromScale(0.04, 0.17 + (i - 1) * 0.1)
		row.Size = UDim2.new(0.92, 0, 0.09, 0)
		row.Font = Enum.Font.GothamBold
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if i == 1 then Color3.fromRGB(255, 215, 90) else Color3.fromRGB(235, 230, 220)
		row.Text = ""
		row.Parent = gui
		table.insert(boardRows, row)
	end
	gui.Parent = part
end

local function updateBoard()
	local list = {}
	for player, s in pairs(State:Each()) do
		table.insert(list, { name = player.DisplayName, worth = s.data.cash + s.data.bank, rank = s.data.rank, level = s.data.level })
	end
	table.sort(list, function(a, b)
		return a.worth > b.worth
	end)
	for i, row in ipairs(boardRows) do
		local e = list[((i - 1) % 8) + 1]
		if i <= #list and e then
			row.Text = string.format("%d. %s  •  %s  •  %s", i, e.name, Ranks[e.rank].name, Format.money(e.worth))
		else
			row.Text = if i == 1 and #list == 0 then "No one yet..." else ""
		end
	end
end

local function setupLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Parent = folder
	local rank = Instance.new("StringValue")
	rank.Name = "Rank"
	rank.Parent = folder
	local cash = Instance.new("StringValue")
	cash.Name = "Cash"
	cash.Parent = folder
	folder.Parent = player :: any
end

local function updateLeaderstats()
	for player, s in pairs(State:Each()) do
		local folder = (player :: any):FindFirstChild("leaderstats")
		if folder then
			local level = folder:FindFirstChild("Level") :: IntValue?
			local rank = folder:FindFirstChild("Rank") :: StringValue?
			local cash = folder:FindFirstChild("Cash") :: StringValue?
			if level then
				level.Value = s.data.level
			end
			if rank then
				rank.Value = Ranks[s.data.rank].name
			end
			if cash then
				cash.Value = Format.money(s.data.cash + s.data.bank)
			end
		end
	end
end

function PlazaService:Start()
	Collect:Register("daily", function(player)
		local amount, msg = claimDaily(player)
		return amount, msg
	end)
	Remote.on("Taxi", taxi, { rate = 1, burst = 3 })

	for _, part in ipairs(CollectionService:GetTagged("Leaderboard")) do
		setupBoard(part)
	end
	State.PlayerReady:Connect(function(player)
		pcall(setupLeaderstats, player)
	end)
	task.spawn(function()
		while true do
			pcall(updateLeaderstats)
			pcall(updateBoard)
			task.wait(5)
		end
	end)
	local _ = Players
end

return PlazaService
