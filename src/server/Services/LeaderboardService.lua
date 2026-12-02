-- Global richest-player leaderboard (OrderedDataStore, across all servers)
-- plus the live server leaderboard, shown in the UI and on the giant screen
-- in Downtown.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local Registry = require(script.Parent.Parent.Registry)

local LeaderboardService = {}

local STORE_NAME = "DST_NetWorth_v1"
local SCALE = 1000 -- stored in thousands to keep values small
local WRITE_INTERVAL = 120
local READ_INTERVAL = 120
local TOP = 50

local store
local nameCache = {}
local globalList = {}
local lastWrite = {} -- [userId] = os.clock()

local function nameFor(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	nameCache[userId] = ok and name or ("Player " .. userId)
	return nameCache[userId]
end

local function writeScore(profile)
	if not store then
		return
	end
	local value = math.floor(Formulas.netWorth(profile.data) / SCALE)
	pcall(function()
		store:SetAsync(tostring(profile.userId), value)
	end)
	lastWrite[profile.userId] = os.clock()
end

local function readGlobal()
	if not store then
		return
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, TOP)
	end)
	if not ok or not pages then
		return
	end
	local list = {}
	for i, entry in ipairs(pages:GetCurrentPage()) do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(list, { rank = i, userId = userId, name = nameFor(userId), netWorth = entry.value * SCALE })
		end
	end
	globalList = list
end

local function serverList()
	local list = {}
	for _, profile in ipairs(Registry.PlayerState.all()) do
		table.insert(list, {
			userId = profile.userId,
			name = profile.player.DisplayName,
			netWorth = Formulas.netWorth(profile.data),
			rankIndex = profile.data.rank,
			company = profile.player:GetAttribute("CompanyTag") or "",
		})
	end
	table.sort(list, function(a, b)
		return a.netWorth > b.netWorth
	end)
	return list
end

local function renderBoard(server)
	local refs = Registry.WorldService.refs
	local gui = refs and refs.leaderboardGui
	if not gui then
		return
	end
	gui:ClearAllChildren()
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 10, 16)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.13, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 205, 80)
	title.Text = #globalList > 0 and "🌍 RICHEST TYCOONS IN THE WORLD" or "🏙️ RICHEST TYCOONS IN THIS SERVER"
	title.Parent = bg
	local source = #globalList > 0 and globalList or server
	for i = 1, math.min(10, #source) do
		local e = source[i]
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(0.94, 0, 0.082, 0)
		row.Position = UDim2.new(0.03, 0, 0.14 + (i - 1) * 0.085, 0)
		row.BackgroundColor3 = i % 2 == 0 and Color3.fromRGB(22, 22, 32) or Color3.fromRGB(30, 30, 44)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.GothamBold
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = i == 1 and Color3.fromRGB(255, 215, 90) or Color3.new(1, 1, 1)
		row.Text = string.format("  #%d  %s  —  %s", i, e.name, Format.money(e.netWorth))
		row.Parent = bg
	end
end

function LeaderboardService.Start()
	if not Registry.DataService.usingMock then
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(STORE_NAME)
		end)
		store = ok and result or nil
	end
	Registry.PlayerState.ProfileReleasing:Connect(function(_player, profile)
		writeScore(profile)
	end)
	task.spawn(function()
		local lastRead = -math.huge
		while true do
			local server = serverList()
			Registry.GlobalState.set("leaderboard", { global = globalList, server = server, ranks = #Ranks.List })
			pcall(renderBoard, server)
			for _, profile in ipairs(Registry.PlayerState.all()) do
				local last = lastWrite[profile.userId]
				if not last or os.clock() - last >= WRITE_INTERVAL then
					task.spawn(writeScore, profile)
				end
			end
			if os.clock() - lastRead >= READ_INTERVAL then
				lastRead = os.clock()
				task.spawn(readGlobal)
			end
			task.wait(10)
		end
	end)
end

return LeaderboardService
