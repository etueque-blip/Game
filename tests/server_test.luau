--!nocheck
-- Headless integration test: boots the real server code in a mock Roblox
-- runtime, joins test players and exercises every gameplay action.
-- Run from the repo root:  lune run tests/server_test

local task = require("@lune/task")
local process = require("@lune/process")
local Runtime = require("./runtime")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local tree = Runtime.mountProject(".")
local game = Runtime.game

local function main()
	print("== Booting server ==")
	Runtime.run(tree.server.Main)
	task.wait(1)
	print("terrain fills:", Runtime.terrainFills)

	local Registry = Runtime.requireModule(tree.server.Registry)
	local Action = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Action")

	local failures = {}
	local function check(cond, label)
		if not cond then
			table.insert(failures, label)
			print("  ❌ " .. label)
		else
			print("  ✅ " .. label)
		end
	end

	local function act(player, name, payload, expectOk)
		task.wait(0.085) -- stay under the per-player action rate limit
		local result = Runtime.invokeHandlers.Action(player, name, payload or {})
		print(string.format("  [%s] %s -> %s %s", player.Name, name, tostring(result.ok), tostring(result.msg)))
		if expectOk ~= nil and result.ok ~= expectOk then
			table.insert(failures, name .. " expected ok=" .. tostring(expectOk) .. " got " .. tostring(result.msg))
		end
		return result
	end

	-- Validates a table can cross a RemoteEvent (no functions, no mixed tables)
	local function validateRemote(value, path, depth)
		depth = depth or 0
		local t = type(value)
		if t == "function" or t == "thread" then
			error("non-serialisable " .. t .. " at " .. path)
		end
		if t ~= "table" then
			if t == "number" and (value ~= value) then
				error("NaN at " .. path)
			end
			return
		end
		if depth > 20 then
			error("table too deep at " .. path)
		end
		local hasArray, hasHash = false, false
		local n = #value
		for k, v in pairs(value) do
			if type(k) == "number" and k >= 1 and k <= n and k % 1 == 0 then
				hasArray = true
			elseif type(k) == "string" then
				hasHash = true
			else
				error("bad key " .. tostring(k) .. " (" .. type(k) .. ") at " .. path)
			end
			validateRemote(v, path .. "." .. tostring(k), depth + 1)
		end
		if hasArray and hasHash then
			error("mixed table at " .. path)
		end
	end

	print("== Player joins ==")
	local p1 = Runtime.addPlayer(1001, "Tester")
	task.wait(2.5)
	local profile = Registry.PlayerState.get(p1)
	check(profile ~= nil, "profile loaded")
	check(profile.rt.plotIndex == 1, "plot assigned")
	check(profile.data.cash > 24000 and profile.data.cash <= 25000, "starting cash $25,000 (minus running costs)")
	check(profile.data.rigs[1].tier == 1, "starter pumpjack built")

	-- snapshot serialisation
	local states = Runtime.clientEvents.State or {}
	check(#states > 0, "state snapshot sent to client")
	local okSnap, snapErr = pcall(validateRemote, states[#states][1], "snapshot")
	check(okSnap, "snapshot is remote-serialisable " .. tostring(snapErr or ""))
	local globals = Runtime.clientEvents.Global or {}
	check(#globals > 0, "global state broadcast")
	for i, g in ipairs(globals) do
		local ok, err = pcall(validateRemote, g[1], "global" .. i)
		if not ok then
			check(false, "global state serialisable: " .. tostring(err))
		end
	end

	print("== Early game ==")
	act(p1, "CollectRig", { slot = 1 }, false) -- too far away
	local rigPos = Registry.PlotService.rigPosition(profile, 1)
	p1.Character.HumanoidRootPart.CFrame = CFrame.new(rigPos + Vector3.new(0, 3, 0))
	p1.Character.HumanoidRootPart.Position = rigPos + Vector3.new(0, 3, 0)
	task.wait(2)
	act(p1, "CollectRig", { slot = 1 }, true)
	check(profile.data.crude > 0, "oil collected into storage")
	act(p1, "BuildPipeline", { slot = 1 }, true)
	act(p1, "SurveySlot", { slot = 2 }, true)
	act(p1, "SurveySlot", { slot = 4 }, false) -- locked by rank
	act(p1, "BuildRig", { slot = 3 }, false) -- not surveyed
	act(p1, "SellNow", { product = "crude", fraction = 1 })
	act(p1, "SetAutoSell", { product = "crude", value = true }, true)
	act(p1, "Hire", { role = "workers" }, true)
	act(p1, "ClaimDaily", {}, true)
	act(p1, "ClaimDaily", {}, false)
	act(p1, "AcceptContract", { id = profile.data.contracts.offers[1].id }, true)
	print("  waiting for survey (12s)...")
	task.wait(13)
	check(profile.data.rigs[2].rarity ~= "", "survey discovered a reserve: " .. profile.data.rigs[2].rarity)
	act(p1, "BuildRig", { slot = 2 }, true)
	check(profile.data.stats.oilsold > 0 or profile.data.stats.extracted > 0, "oil flowing")

	print("== EXTRACT OIL clicker ==")
	local clickRemote = game:GetService("ReplicatedStorage").Remotes.Click
	local before = profile.data.cash
	local clicksBefore = profile.data.clicker.clicks
	for _ = 1, 40 do
		clickRemote.OnServerEvent:Fire(p1)
	end
	task.wait(0.3)
	local credited = profile.data.clicker.clicks - clicksBefore
	check(credited >= 10 and credited <= 16, "click burst rate-limited (" .. credited .. " of 40 credited)")
	check(profile.data.cash > before, "clicks earned money")
	profile.data.cash += 5_000_000
	act(p1, "ClickUpgrade", {}, true)
	check(profile.data.clicker.level == 2, "click level 2 ($25 per click)")
	act(p1, "BuyExtractor", { id = "basic" }, true)
	act(p1, "BuyExtractor", { id = "advanced" }, true)
	act(p1, "BuyExtractor", { id = "mega" }, false) -- rank locked
	act(p1, "BuyBoost", { id = "x2" }, true)
	act(p1, "ActivateBoost", { id = "x2" }, true)
	local Clicker = Runtime.requireModule(tree.shared.Config.Clicker)
	local mult = Registry.ClickerService.multiplier(profile)
	check(mult >= 2, "2x boost active (multiplier " .. mult .. ")")
	act(p1, "ActivateBoost", { id = "x10" }, false) -- none in inventory
	local cashBeforePayout = profile.data.cash
	task.wait(Clicker.PAYOUT_INTERVAL + 1)
	check(profile.data.cash > cashBeforePayout, "auto extractors paid out")
	check(profile.data.achievements.first_click == true, "achievement: First Drop")
	check(profile.data.achievements.earn_1k == true, "achievement: First $1,000")

	print("== Rich player: rank-ups and every purchase ==")
	profile.data.cash = 5e14
	task.wait(3)
	check(profile.data.rank == 7, "rank-ups reached Dubai Royalty (rank " .. profile.data.rank .. ")")
	check(profile.data.vehicles.royallimo == true, "royalty reward vehicle granted")
	check(profile.data.unlockedPaints.royalcrown == true, "royalty paint unlocked")

	for _ = 1, 8 do
		act(p1, "BuyTank")
	end
	for _ = 1, 4 do
		act(p1, "BuyRefinery")
	end
	act(p1, "BuyPortTerminal", {}, true)
	local Economy = Runtime.requireModule(tree.shared.Config.Economy)
	for _, t in ipairs(Economy.Tech) do
		for _ = 1, 3 do
			act(p1, "UpgradeTech", { id = t.id })
		end
	end
	for _, f in ipairs(Economy.Fleet) do
		act(p1, "BuyFleet", { id = f.id }, true)
	end
	for _, s in ipairs(Economy.Staff) do
		act(p1, "Hire", { role = s.id }, true)
	end
	act(p1, "Fire", { role = "workers" }, true)
	for slot = 3, 6 do
		act(p1, "SurveySlot", { slot = slot }, true)
	end
	for _ = 1, 6 do
		act(p1, "UpgradeRig", { slot = 1 })
	end
	check(profile.data.rigs[1].tier == 6, "rig upgraded to Sovereign Super Rig")

	local Businesses = Runtime.requireModule(tree.shared.Config.Businesses)
	for _, b in ipairs(Businesses.List) do
		act(p1, "BuyBusiness", { id = b.id }, true)
		act(p1, "UpgradeBusiness", { id = b.id, count = 10 }, true)
	end
	act(p1, "UpgradeBusiness", { id = "realestate", count = -1 }, true)
	check(profile.data.businesses.realestate == 50, "business maxed to level 50")

	local Vehicles = Runtime.requireModule(tree.shared.Config.Vehicles)
	local Properties = Runtime.requireModule(tree.shared.Config.Properties)
	for _, p in ipairs(Properties.List) do
		act(p1, "BuyProperty", { id = p.id }, true)
	end
	for _, v in ipairs(Vehicles.List) do
		if v.source == "shop" then
			act(p1, "BuyVehicle", { id = v.id }, true)
		end
	end
	-- seasonal & limited
	local calcShop = Registry.EventService
	for _, id in ipairs(calcShop.seasonalItems()) do
		act(p1, "BuyVehicle", { id = id }, true)
	end
	for _, id in ipairs((calcShop.limitedItems())) do
		act(p1, "BuyVehicle", { id = id })
	end
	act(p1, "BuyVehicle", { id = "prototypex" }, false) -- rare: not for sale

	print("== Vehicles ==")
	for _, id in ipairs({ "tempesta", "hornet", "gulffalcon", "azure88" }) do
		profile.rt.lastVehicleSpawn = nil
		act(p1, "SpawnVehicle", { id = id }, true)
		local active = Registry.VehicleService.active(p1)
		check(active ~= nil and active.model.Parent ~= nil, "spawned " .. id)
		check(active.root:FindFirstChild("Move") ~= nil and active.root:FindFirstChild("Align") ~= nil, id .. " has drive constraints")
		check(active.seat ~= nil, id .. " has a drive seat")
		task.wait(0.3)
	end
	act(p1, "SetPaint", { vehicle = "tempesta", paint = "gold" }, true)
	act(p1, "SetPaint", { vehicle = "tempesta", paint = "royalcrown" }, true)
	act(p1, "SellVehicle", { id = "buggy" }, true)
	act(p1, "SellVehicle", { id = "pickup" }, false)
	act(p1, "DespawnVehicle", {}, true)

	print("== Travel & properties ==")
	local Locations = Runtime.requireModule(tree.shared.Locations)
	for _, poi in ipairs(Locations.POIs) do
		profile.rt.lastTravel = nil
		act(p1, "Travel", { id = poi.id }, true)
	end
	act(p1, "SetActiveProperty", { id = "villa" }, true)
	act(p1, "ToggleBodyguards", {}, true)
	act(p1, "ToggleBodyguards", {}, true)
	act(p1, "SetSetting", { key = "spawnAt", value = "mansion" }, true)

	print("== Contracts & weekly ==")
	act(p1, "RefreshContracts", {}, true)
	act(p1, "AcceptContract", { id = profile.data.contracts.offers[1].id }, true)
	profile.data.crude += 5000
	profile.data.refined += 5000
	act(p1, "DeliverWeekly", { index = 1 }, true)
	act(p1, "AbandonContract", { id = profile.data.contracts.active[1].id }, true)

	print("== Company ==")
	act(p1, "CompanyCreate", { name = "Desert Kings", tag = "dk" }, true)
	check(profile.data.companyId ~= "", "company founded")
	act(p1, "CompanyDeposit", { amount = 1e9 }, true)
	act(p1, "CompanyUpgrade", { perk = "income" }, true)

	print("== Second player: social systems ==")
	local p2 = Runtime.addPlayer(2002, "Friend")
	task.wait(2.5)
	local profile2 = Registry.PlayerState.get(p2)
	check(profile2 ~= nil and profile2.rt.plotIndex == 2, "second player gets plot 2")
	profile2.data.cash = 5e6
	task.wait(2)
	check(profile2.data.rank >= 2, "friend ranked up")
	act(p1, "PartnerRequest", { userId = 2002 }, true)
	act(p2, "PartnerRespond", { userId = 1001, accept = true }, true)
	check(Registry.SocialService.partnerBonus(profile) > 0, "partner bonus active")
	act(p1, "TradeOffer", { userId = 2002, give = { cash = 1000, crude = 10, refined = 0 }, want = { cash = 0, crude = 0, refined = 0 } }, true)
	local tradeReq = Runtime.clientEvents.Request[#Runtime.clientEvents.Request]
	act(p2, "TradeRespond", { id = tradeReq[2].id, accept = true }, true)
	act(p1, "CompanyInvite", { userId = 2002 }, true)
	act(p2, "CompanyRespond", { id = profile.data.companyId, accept = true }, true)
	check(profile2.data.companyId == profile.data.companyId, "friend joined company")
	act(p1, "CompanyPromote", { userId = 2002 }, true)
	act(p1, "CompanyKick", { userId = 2002 }, true)
	act(p2, "VisitPlayer", { userId = 1001, kind = "mansion" }, true)
	act(p2, "StarMansion", { userId = 1001 }, true)
	act(p2, "StarMansion", { userId = 1001 }, false)
	act(p1, "HostEvent", { type = "carmeet" }, true)
	act(p1, "PartnerRemove", { userId = 2002 }, true)

	print("== Ticking for a while ==")
	task.wait(8)
	local missions = profile.data.missions.list
	check(#missions == 3, "3 daily missions generated")
	for i, m in ipairs(missions) do
		if m.progress >= m.target then
			act(p1, "ClaimMission", { index = i }, true)
		end
	end

	-- final snapshot validation
	states = Runtime.clientEvents.State or {}
	local okSnap2, snapErr2 = pcall(validateRemote, states[#states][1], "snapshot")
	check(okSnap2, "late-game snapshot is remote-serialisable " .. tostring(snapErr2 or ""))
	for i, g in ipairs(Runtime.clientEvents.Global or {}) do
		local ok, err = pcall(validateRemote, g[1], "global" .. i)
		if not ok then
			check(false, "global state serialisable: " .. tostring(err))
			break
		end
	end

	print("== Leave & rejoin (persistence) ==")
	local cashBefore = profile.data.cash
	local businessesBefore = profile.data.businesses.realestate
	Runtime.removePlayer(p1)
	task.wait(1)
	local saved = Runtime.datastores["DST_PlayerData_v1"]
	check(saved ~= nil and saved["u_1001"] ~= nil, "player data saved to DataStore")
	check(saved["u_1001"].lock == nil, "session lock released on leave")
	local p1b = Runtime.addPlayer(1001, "Tester")
	task.wait(2.5)
	local profileB = Registry.PlayerState.get(p1b)
	check(profileB ~= nil, "profile reloaded")
	check(math.abs(profileB.data.cash - cashBefore) / cashBefore < 0.01, "cash persisted")
	check(profileB.data.businesses.realestate == businessesBefore, "businesses persisted")
	check(profileB.data.vehicles.tempesta == true, "vehicles persisted")

	print("== Shutdown ==")
	for _, fn in ipairs(Runtime.closeHandlers or {}) do
		fn()
	end

	-- imported building models replace procedural ones (and lose their scripts)
	do
		local ServerStorage = Runtime.game:GetService("ServerStorage")
		local imports = roblox.Instance.new("Folder")
		imports.Name = "ImportedModels"
		local function fakeModel(name, height)
			local model = roblox.Instance.new("Model")
			model.Name = name
			local p = roblox.Instance.new("Part")
			p.Size = Vector3.new(10, height, 10)
			p.CFrame = CFrame.new(5000, height / 2, 5000)
			p.Parent = model
			local bad = roblox.Instance.new("Script")
			bad.Name = "Backdoor"
			bad.Parent = model
			return model
		end
		fakeModel("SailHotel", 50).Parent = imports
		local towers = roblox.Instance.new("Folder")
		towers.Name = "Towers"
		towers.Parent = imports
		fakeModel("ImportedTower", 100).Parent = towers
		imports.Parent = ServerStorage
		local world = Runtime.workspace:FindFirstChild("World")
		local hotelBefore = world:FindFirstChild("SailHotel", true)
		local _, sizeBefore = hotelBefore:GetBoundingBox()
		local ImportedModels = Runtime.requireModule(tree.server.World.ImportedModels)
		local replaced = ImportedModels.apply(world)
		local hotel = world:FindFirstChild("SailHotel", true)
		local _, sizeAfter = hotel:GetBoundingBox()
		local cityTowers, importedTowers = 0, 0
		for _, t in ipairs(world.City:GetChildren()) do
			if t.Name == "Tower" then
				cityTowers += 1
				if t:GetAttribute("ImportedFrom") == "ImportedTower" then
					importedTowers += 1
				end
			end
		end
		check(replaced > 1, "imported models replaced buildings (" .. replaced .. ")")
		check(hotel:GetAttribute("ImportedFrom") == "SailHotel", "Sail Hotel replaced by its import")
		check(math.abs(sizeAfter.Y - sizeBefore.Y) < 1 or sizeAfter.X <= math.max(sizeBefore.X, sizeBefore.Z) * 1.1 + 0.5, "import scaled to the original building")
		check(hotel:FindFirstChildWhichIsA("Script", true) == nil, "scripts stripped from imports")
		check(cityTowers > 0 and importedTowers == cityTowers, "every free-standing city tower replaced")
		check(world:FindFirstChild("OilExchange", true):FindFirstChild("Tower") ~= nil, "landmark towers with signs are kept")
		imports:Destroy()
	end

	print("")
	print("warnings: " .. #Runtime.warnings .. " · handler errors: " .. #Runtime.errors .. " · failed checks: " .. #failures)
	for _, w in ipairs(Runtime.warnings) do
		-- expected: the import test's fake backdoor scripts are reported when stripped
		if not string.find(w, "DataStores unavailable") and not string.find(w, "Studio Access") and not string.find(w, "%[ImportedModels%] removed") then
			table.insert(failures, "warning: " .. w)
		end
	end
	for _, e in ipairs(Runtime.errors) do
		table.insert(failures, "error: " .. e)
	end
	if #failures > 0 then
		print("FAILURES:")
		for _, f in ipairs(failures) do
			print(" - " .. f)
		end
		process.exit(1)
	end
	print("ALL SERVER CHECKS PASSED")
	process.exit(0)

end

local ok, err = xpcall(main, debug.traceback)
if not ok then
	print("TEST CRASHED: " .. tostring(err))
	process.exit(1)
end
