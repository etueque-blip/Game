--!nocheck
-- Builds a populated game scene headlessly (two rich players with oil
-- fields, estates and cars) and exports every part + terrain fill to JSON
-- for offline rendering (tests/render/blender_render.py).
-- Run from the repo root:  lune run tests/scene_dump > scene.json

local serde = require("@lune/serde")
local process = require("@lune/process")
local task = require("@lune/task")
local roblox = require("@lune/roblox")
local Runtime = require("./runtime")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local function main()
	local tree = Runtime.mountProject(".")
	Runtime.run(tree.server.Main)
	task.wait(1)
	local Registry = Runtime.requireModule(tree.server.Registry)
	local act = function(player, name, payload)
		task.wait(0.09)
		return Runtime.invokeHandlers.Action(player, name, payload or {})
	end

	local p1 = Runtime.addPlayer(5001, "Sheikh")
	local p2 = Runtime.addPlayer(5002, "Tycoon")
	task.wait(2.5)
	local a, b = Registry.PlayerState.get(p1), Registry.PlayerState.get(p2)
	a.data.cash = 1e15
	b.data.cash = 3e9
	task.wait(2.5)

	for _, profile in ipairs({ a, b }) do
		local player = profile.player
		for slot = 2, 6 do
			act(player, "SurveySlot", { slot = slot })
		end
		for _ = 1, 6 do
			act(player, "BuyTank")
		end
		for _ = 1, (profile == a) and 4 or 2 do
			act(player, "BuyRefinery")
		end
		for _, role in ipairs({ "workers", "workers", "workers", "engineers", "engineers", "security", "security" }) do
			act(player, "Hire", { role = role })
		end
		for _, id in ipairs({ "basic", "basic", "advanced", "industrial", "mega", "super" }) do
			act(player, "BuyExtractor", { id = id })
		end
		act(player, "BuildPipeline", { slot = 1 })
	end
	act(p1, "BuyProperty", { id = "villa" })
	act(p1, "BuyProperty", { id = "hills" })
	act(p1, "BuyProperty", { id = "palmsig" })
	act(p1, "BuyProperty", { id = "palace" })
	act(p1, "BuyProperty", { id = "privgarage" })
	act(p1, "BuyProperty", { id = "pearlisle" })
	act(p1, "BuyProperty", { id = "archipelago" })
	act(p2, "BuyProperty", { id = "villa" })
	act(p2, "BuyProperty", { id = "hills" })
	act(p2, "BuyProperty", { id = "palmsig" })
	act(p2, "BuyProperty", { id = "pearlisle" })
	for _, id in ipairs({ "tempesta", "veloce", "phantom", "commander", "falcon", "hyperion" }) do
		act(p1, "BuyVehicle", { id = id })
	end
	task.wait(13) -- surveys resolve
	for _, profile in ipairs({ a, b }) do
		local player = profile.player
		local tiers = profile == a and { 6, 5, 4, 5, 3, 6 } or { 2, 3, 4, 3, 1, 2 }
		for slot = 1, 6 do
			act(player, "BuildRig", { slot = slot })
			for _ = 2, tiers[slot] do
				act(player, "UpgradeRig", { slot = slot })
			end
			act(player, "BuildPipeline", { slot = slot })
		end
	end
	act(p1, "SetActiveProperty", { id = "palmsig" })
	task.wait(1)

	-- a lineup of supercars at Car Meet Plaza
	local Locations = Runtime.requireModule(tree.shared.Locations)
	local meet = Locations.CAR_MEET
	local showcase = Runtime.Instance and nil
	local folder = Runtime.workspace:FindFirstChild("World")
	local lineup = { "hyperion", "tempesta", "veloce", "phantom", "commander", "goldfalcon", "falcon", "royallimo" }
	for i, id in ipairs(lineup) do
		local x = meet.X - 81 + (i - 1) * 18
		Registry.VehicleService.placeDisplay(id, CFrame.new(x, Locations.LAND_Y + 0.4, meet.Z - 38) * CFrame.Angles(0, math.pi, 0), folder, nil, "full")
	end
	for i, id in ipairs({ "buggy", "pickup", "goldveloce", "prototypex" }) do
		local x = meet.X - 81 + (i - 1) * 18
		Registry.VehicleService.placeDisplay(id, CFrame.new(x, Locations.LAND_Y + 0.4, meet.Z + 38), folder, nil, "full")
	end
	-- a yacht and a helicopter near the Palm mansion
	Registry.VehicleService.placeDisplay("sovereign140", CFrame.new(-1180, -1, 210) * CFrame.Angles(0, math.rad(60), 0), folder, nil, "full")
	Registry.VehicleService.placeDisplay("majesty", CFrame.new(-430, Locations.LAND_Y + 0.4, 150), folder, nil, "full")
	_ = showcase

	-- export
	local out = { parts = {}, terrain = {} }
	for _, d in ipairs(Runtime.workspace:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsA("Terrain") then
			local cf = d.CFrame
			local comps = { cf:GetComponents() }
			local c = d.Color
			local shape = "Block"
			if d:IsA("WedgePart") then
				shape = "Wedge"
			elseif d:IsA("Part") then
				shape = d.Shape.Name
			end
			local tagList = Runtime.tagsOf(d)
			table.insert(out.parts, {
				cf = comps,
				size = { d.Size.X, d.Size.Y, d.Size.Z },
				shape = shape,
				color = { c.R, c.G, c.B },
				material = d.Material.Name,
				t = d.Transparency,
				refl = d.Reflectance,
				name = d.Name,
				tags = #tagList > 0 and table.concat(tagList, ",") or nil,
				path = d:GetFullName(),
			})
		end
	end
	for _, e in ipairs(Runtime.terrainLog) do
		local args = e.args
		local entry = { kind = e.kind, material = args[#args].Name }
		if e.kind == "FillBlock" then
			entry.cf = { args[1]:GetComponents() }
			entry.size = { args[2].X, args[2].Y, args[2].Z }
		elseif e.kind == "FillBall" then
			entry.center = { args[1].X, args[1].Y, args[1].Z }
			entry.r = args[2]
		elseif e.kind == "FillCylinder" then
			entry.cf = { args[1]:GetComponents() }
			entry.h = args[2]
			entry.r = args[3]
		end
		table.insert(out.terrain, entry)
	end
	print("@@JSON@@" .. serde.encode("json", out))
	_ = Vector3
	process.exit(0)
end

local ok, err = xpcall(main, debug.traceback)
if not ok then
	print("SCENE DUMP FAILED: " .. tostring(err))
	process.exit(1)
end
