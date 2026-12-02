--!nocheck
-- Headless client test: boots server + client in one mock runtime, feeds the
-- client real server snapshots, opens every menu panel and tab and clicks
-- every enabled button. Run from the repo root:  lune run tests/client_test

local task = require("@lune/task")
local process = require("@lune/process")
local Runtime = require("./runtime")

local function main()
	local tree = Runtime.mountProject(".")
	local game = Runtime.game
	local Players = game:GetService("Players")

	print("== Booting server ==")
	Runtime.run(tree.server.Main)
	task.wait(1)
	local Registry = Runtime.requireModule(tree.server.Registry)

	local player = Runtime.addPlayer(3003, "ClientTester")
	Runtime.localPlayer = player
	pcall(function()
		Players.LocalPlayer = player
	end)
	task.wait(2.5)
	local profile = Registry.PlayerState.get(player)
	assert(profile, "profile did not load")
	profile.data.cash = 5e9 -- mid/late game so most UI paths are active
	task.wait(2)

	-- bridge server -> client remote events
	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
	Runtime.clientBridge = function(name, ...)
		local remote = remotes:FindFirstChild(name)
		if remote then
			remote.OnClientEvent:Fire(...)
		end
	end

	print("== Booting client ==")
	Runtime.isServer = false
	Runtime.run(tree.client.Main)
	task.wait(0.5)
	Registry.PlayerState.flush(profile)
	game:GetService("ReplicatedStorage").Remotes.Global.OnClientEvent:Fire(Registry.GlobalState.get and {
		market = Registry.GlobalState.get("market"),
		events = Registry.GlobalState.get("events"),
		challenge = Registry.GlobalState.get("challenge"),
		leaderboard = Registry.GlobalState.get("leaderboard"),
		social = Registry.GlobalState.get("social"),
	} or {}, true)
	task.wait(1)

	local Client = tree.client
	local Window = Runtime.requireModule(Client.UI.Window)
	local State = Runtime.requireModule(Client.State)
	assert(State.ready(), "client never received a state snapshot")
	print("client state ready, cash", State.data.cash)

	-- fire frame events so animations & vehicle code run
	local RunService = game:GetService("RunService")
	for _ = 1, 5 do
		RunService.RenderStepped:Fire(1 / 60)
		RunService.Heartbeat:Fire(1 / 60)
	end

	-- click the EXTRACT OIL button like a player
	local hudGui = player.PlayerGui:WaitForChild("DSTHud")
	local extract = hudGui:FindFirstChild("ExtractButton", true)
	assert(extract, "EXTRACT OIL button missing")
	local clicksBefore = profile.data.clicker.clicks
	for _ = 1, 8 do
		extract.Activated:Fire()
		task.wait(0.1)
	end
	task.wait(0.3)
	local got = profile.data.clicker.clicks - clicksBefore
	assert(got == 8, "EXTRACT OIL clicks did not reach the server: " .. got .. " of 8, State.ready=" .. tostring(State.ready()))
	print("EXTRACT OIL button: 8 clicks credited on the server")

	-- effects
	local Effect = remotes.Effect
	Effect.OnClientEvent:Fire("pump", { amount = 500 })
	Effect.OnClientEvent:Fire("achievement", { id = "earn_1m" })
	Effect.OnClientEvent:Fire("boost", { id = "x5" })
	Effect.OnClientEvent:Fire("cash", { amount = 12345, label = "Test sale" })
	Effect.OnClientEvent:Fire("rankup", { rank = 3 })
	Effect.OnClientEvent:Fire("discovery", { slot = 2, rarity = "legendary" })
	Effect.OnClientEvent:Fire("survey", { pos = Runtime.globals.Vector3.new(400, 4, -300), duration = 2 })
	remotes.Request.OnClientEvent:Fire("welcome", { away = 3600, seconds = 3600, cash = 1e6, efficiency = 0.35 })
	remotes.Request.OnClientEvent:Fire("partner", { userId = 1, name = "Someone" })
	remotes.Notify.OnClientEvent:Fire("Test toast", "success")
	task.wait(0.5)

	print("== Opening every panel & tab ==")
	local panelsFolder = Client.UI.Panels
	local clicked = 0
	for _, moduleScript in ipairs(panelsFolder:GetChildren()) do
		local panel = Runtime.requireModule(moduleScript)
		for _, tab in ipairs(panel.tabs) do
			Window.open(panel.id, tab.id)
			task.wait(0.05)
			Window.refresh()
			print(string.format("  opened %s / %s", panel.id, tab.id))
			-- click every enabled button inside the tab content
			local gui = player.PlayerGui:FindFirstChild("DSTWindow")
			local content = gui and gui:FindFirstChild("Content", true)
			local buttons = {}
			for _, d in ipairs(content and content:GetDescendants() or {}) do
				if d:IsA("TextButton") and d:GetAttribute("Enabled") then
					table.insert(buttons, d)
				end
			end
			for _, b in ipairs(buttons) do
				if b.Parent and Window.isOpen(panel.id) then
					b.Activated:Fire()
					clicked += 1
					task.wait(0.1)
				end
			end
			-- re-open in case a button closed the window
			Window.open(panel.id, tab.id)
			Window.refresh()
			task.wait(0.1)
		end
	end
	Window.close()
	print("clicked " .. clicked .. " buttons")

	-- menu grid buttons
	local hud = player.PlayerGui:FindFirstChild("DSTHud")
	local menu = hud and hud:FindFirstChild("Menu")
	for _, b in ipairs(menu and menu:GetChildren() or {}) do
		if b:IsA("TextButton") then
			b.Activated:Fire()
			task.wait(0.05)
			Window.close()
		end
	end

	-- drive a vehicle: spawn, sit, tick physics controller
	profile.rt.lastVehicleSpawn = nil
	State.call("SpawnVehicle", { id = "pickup" })
	task.wait(0.5)
	local active = Registry.VehicleService.active(player)
	assert(active, "vehicle did not spawn")
	for _ = 1, 10 do
		RunService.Heartbeat:Fire(1 / 60)
		task.wait()
	end
	profile.rt.lastVehicleSpawn = nil
	State.call("SpawnVehicle", { id = "hornet" })
	task.wait(0.5)
	for _ = 1, 10 do
		RunService.Heartbeat:Fire(1 / 60)
		RunService.RenderStepped:Fire(1 / 60)
		task.wait()
	end
	task.wait(1.5)

	print("")
	print("warnings: " .. #Runtime.warnings .. " · handler errors: " .. #Runtime.errors)
	local failures = {}
	for _, w in ipairs(Runtime.warnings) do
		table.insert(failures, "warning: " .. w)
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
	print("ALL CLIENT CHECKS PASSED")
	process.exit(0)
end

local ok, err = xpcall(main, debug.traceback)
if not ok then
	print("TEST CRASHED: " .. tostring(err))
	process.exit(1)
end
