-- Assigns oil field plots to players and keeps the physical plot (rigs,
-- pipelines, tanks, refineries, HQ, staff, fleet) in sync with their data.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Ranks = require(Shared.Config.Ranks)
local Locations = require(Shared.Locations)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local World = script.Parent.Parent.World
local Kit = require(Shared.Models.ModelKit)
local PlotModels = require(World.PlotModels)
local VehicleModels = require(Shared.Models.VehicleModels)

local Registry = require(script.Parent.Parent.Registry)

local PlotService = {}

local EffectEvent = Remotes.event("Effect")
local Layout = Locations.PlotLayout
local plots = {}

local PAD_COLOR = Color3.fromRGB(212, 186, 136)
local FENCE_COLOR = Color3.fromRGB(235, 230, 220)

local function companyTitle(profile): string
	local name = profile.player.DisplayName
	local rank = profile.data.rank
	if rank >= 6 then
		return name .. " Royal Group"
	elseif rank >= 4 then
		return name .. " Holdings"
	elseif rank >= 2 then
		return name .. " Petroleum"
	end
	return name .. " Oil Co."
end

-- Base plot (static) -----------------------------------------------------------------
local function buildBase(index: number, parent: Instance)
	local cf = Locations.plotCFrame(index)
	local m = Kit.model("Plot_" .. index, parent)
	local size = Locations.PLOT_SIZE
	local half = size / 2
	Kit.box(m, Vector3.new(size, 1, size), cf * CFrame.new(0, -0.4, 0), PAD_COLOR, Enum.Material.Sand)
	-- fence with a gate gap at the front (-Z)
	local fenceH = 4
	Kit.box(m, Vector3.new(size, fenceH, 1), cf * CFrame.new(0, fenceH / 2, half), FENCE_COLOR, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(1, fenceH, size), cf * CFrame.new(half, fenceH / 2, 0), FENCE_COLOR, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(1, fenceH, size), cf * CFrame.new(-half, fenceH / 2, 0), FENCE_COLOR, Enum.Material.Concrete)
	local sideLen = half - 20
	Kit.box(m, Vector3.new(sideLen, fenceH, 1), cf * CFrame.new(-(20 + sideLen / 2), fenceH / 2, -half), FENCE_COLOR, Enum.Material.Concrete)
	Kit.box(m, Vector3.new(sideLen, fenceH, 1), cf * CFrame.new(20 + sideLen / 2, fenceH / 2, -half), FENCE_COLOR, Enum.Material.Concrete)
	-- gate arch
	for _, x in ipairs({ -21, 21 }) do
		Kit.box(m, Vector3.new(3, 18, 3), cf * CFrame.new(x, 9, -half), Color3.fromRGB(60, 55, 50), Enum.Material.Metal)
	end
	local arch = Kit.box(m, Vector3.new(45, 6, 2), cf * CFrame.new(0, 19, -half), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic)
	local _, outer = Kit.sign(arch, Enum.NormalId.Front, "AVAILABLE OIL FIELD", { pps = 12, color = Color3.fromRGB(255, 210, 90) })
	local _, inner = Kit.sign(arch, Enum.NormalId.Back, "AVAILABLE OIL FIELD", { pps = 12, color = Color3.fromRGB(255, 210, 90) })
	-- internal roads
	Kit.box(m, Vector3.new(16, 0.3, 70), cf * CFrame.new(0, 0.25, -half + 35), Color3.fromRGB(60, 60, 66), Enum.Material.Asphalt, { CanCollide = false })
	Kit.box(m, Vector3.new(150, 0.3, 14), cf * CFrame.new(-35, 0.26, -112), Color3.fromRGB(60, 60, 66), Enum.Material.Asphalt, { CanCollide = false })
	-- floodlights
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local head = Kit.lamp(m, (cf * CFrame.new(sx * (half - 6), 0, sz * (half - 6))).Position, 22, -(cf.RightVector * sx + cf.LookVector * -sz).Unit)
			head.Color = Color3.fromRGB(255, 245, 220)
		end
	end

	local dynamic = Kit.model("Dynamic", m)

	-- slot anchors with prompts and info boards
	local slots = {}
	for slot = 1, Economy.RIG_SLOTS do
		local anchor = Kit.box(m, Vector3.new(2, 2, 2), cf * CFrame.new(Layout.rigs[slot] + Vector3.new(0, 4, -16)), Color3.new(1, 1, 1), nil, {
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Name = "Slot_" .. slot,
		})
		local prompt = Kit.prompt(anchor, "Survey", "Site " .. slot, { distance = 22, hold = 0.25 })
		prompt.Enabled = false
		local board, label = Kit.billboard(anchor, "", { size = UDim2.fromOffset(240, 70), offset = Vector3.new(0, 10, 0), maxDistance = 160 })
		board.Enabled = false
		slots[slot] = { anchor = anchor, prompt = prompt, board = board, label = label }
		prompt.Triggered:Connect(function(player)
			PlotService.onSlotPrompt(index, slot, player)
		end)
	end

	-- storage board
	local yard = Kit.box(m, Vector3.new(2, 2, 2), cf * CFrame.new(-110, 30, -30), Color3.new(1, 1, 1), nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Name = "StorageBoard",
	})
	local storageBoard, storageLabel = Kit.billboard(yard, "", { size = UDim2.fromOffset(260, 60), offset = Vector3.new(0, 0, 0), maxDistance = 220 })
	storageBoard.Enabled = false

	-- HQ door prompt (opens the Oil Empire panel on the client)
	local door = Kit.box(m, Vector3.new(8, 6, 1), cf * CFrame.new(Layout.hq + Vector3.new(0, 3.5, -17)), Color3.new(1, 1, 1), nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Name = "HQPrompt",
	})
	local hqPrompt = Kit.prompt(door, "Manage Oil Empire", "Corporate HQ", { attributes = { OpenPanel = "oil" }, distance = 16 })
	hqPrompt.Enabled = false

	plots[index] = {
		index = index,
		cf = cf,
		model = m,
		dynamic = dynamic,
		outerSign = outer,
		innerSign = inner,
		slots = slots,
		storageBoard = storageBoard,
		storageLabel = storageLabel,
		hqPrompt = hqPrompt,
		comps = {},
		owner = nil,
	}
end

-- Dynamic components ------------------------------------------------------------------
local function component(plot, key: string)
	local comp = plot.comps[key]
	if not comp then
		comp = { sig = nil, folder = Kit.model(key, plot.dynamic) }
		plot.comps[key] = comp
	end
	return comp
end

local function clearComponent(comp)
	comp.folder:ClearAllChildren()
end

local function toWorld(plot, x: number, y: number, z: number): Vector3
	return (plot.cf * CFrame.new(x, y, z)).Position
end

local function buildRigComponent(plot, profile, slot: number)
	local rig = profile.data.rigs[slot]
	local now = os.time()
	local broken = (rig.brokenUntil or 0) > now
	local leaking = (rig.leakUntil or 0) > now
	local sig = table.concat({ rig.rarity, rig.tier, tostring(rig.pipeline), tostring(broken), tostring(leaking) }, "|")
	local comp = component(plot, "Rig" .. slot)
	if comp.sig == sig then
		return
	end
	comp.sig = sig
	clearComponent(comp)
	local folder = comp.folder
	local localPos = Layout.rigs[slot]
	local cf = plot.cf * CFrame.new(localPos)
	if rig.rarity == "" then
		PlotModels.surveySite(folder, cf)
		return
	end
	local rarity = Economy.Rarities[Economy.RarityIndex[rig.rarity] or 1]
	PlotModels.rarityRing(folder, cf, rarity.color, rig.tier >= 5 and 24 or 16)
	if rig.tier == 0 then
		Kit.vcyl(folder, 3, 2.2, cf * CFrame.new(0, 1.5, 0), Color3.fromRGB(45, 45, 50), Enum.Material.Metal)
		Kit.ball(folder, 4, cf * CFrame.new(0, 0.2, 0), Color3.fromRGB(15, 12, 10), Enum.Material.SmoothPlastic, { CanCollide = false })
	else
		PlotModels.rig(folder, cf, rig.tier)
	end
	if rig.pipeline then
		local rowZ = localPos.Z - 22
		local manifold = Layout.manifold
		PlotModels.pipe(folder, toWorld(plot, localPos.X, 0.7, localPos.Z - 12), toWorld(plot, localPos.X, 0.7, rowZ))
		PlotModels.pipe(folder, toWorld(plot, localPos.X, 0.7, rowZ), toWorld(plot, manifold.X, 0.7, rowZ))
		PlotModels.pipe(folder, toWorld(plot, manifold.X, 0.7, rowZ), toWorld(plot, manifold.X, 0.7, manifold.Z))
		PlotModels.pipe(folder, toWorld(plot, manifold.X, 0.7, manifold.Z), toWorld(plot, -88, 0.7, manifold.Z))
	end
	if broken then
		local p = Kit.box(folder, Vector3.new(4, 4, 4), cf * CFrame.new(0, 6, 0), Color3.new(1, 0, 0), Enum.Material.Neon, {
			Transparency = 0.7,
			CanCollide = false,
			CanQuery = false,
		})
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(40, 40, 40)
		smoke.Opacity = 0.5
		smoke.RiseVelocity = 8
		smoke.Size = 8
		smoke.Parent = p
		Kit.light(p, Color3.fromRGB(255, 40, 40), 24, 3)
	end
	if leaking then
		Kit.cyl(folder, 0.2, 18, cf * CFrame.new(-6, 0.15, -10) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(10, 8, 6), Enum.Material.Glass, {
			CanCollide = false,
			Reflectance = 0.4,
		})
	end
end

local function buildTanks(plot, profile)
	local count = profile.data.tanks
	local comp = component(plot, "Tanks")
	local sig = tostring(count)
	if comp.sig == sig then
		return
	end
	comp.sig = sig
	clearComponent(comp)
	for i = 1, math.min(count, #Layout.tanks) do
		PlotModels.tank(comp.folder, plot.cf * CFrame.new(Layout.tanks[i]), i)
	end
end

local function buildRefineries(plot, profile)
	local count = profile.data.refineries
	local comp = component(plot, "Refineries")
	local sig = tostring(count)
	if comp.sig == sig then
		return
	end
	comp.sig = sig
	clearComponent(comp)
	for i = 1, math.min(count, #Layout.refineries) do
		PlotModels.refinery(comp.folder, plot.cf * CFrame.new(Layout.refineries[i]), i)
	end
end

local function buildHQ(plot, profile)
	local data = profile.data
	local owned = 0
	for _, level in pairs(data.businesses) do
		if level > 0 then
			owned += 1
		end
	end
	local floors = 2 + data.rank + owned
	local title = companyTitle(profile)
	local sig = floors .. "|" .. title
	local comp = component(plot, "HQ")
	if comp.sig == sig then
		return
	end
	comp.sig = sig
	clearComponent(comp)
	PlotModels.hq(comp.folder, plot.cf * CFrame.new(Layout.hq), floors, title, data.rank >= 4)
end

local function buildStaff(plot, profile)
	local staff = profile.data.staff
	local w = math.min(staff.workers, 6)
	local e = math.min(staff.engineers, 4)
	local s = math.min(staff.security, 3)
	local comp = component(plot, "Staff")
	local sig = w .. "|" .. e .. "|" .. s
	if comp.sig == sig then
		return
	end
	comp.sig = sig
	clearComponent(comp)
	for i = 1, w do
		local p = Layout.rigs[((i - 1) % 6) + 1] + Vector3.new(-14, 0, -22)
		PlotModels.figure(comp.folder, plot.cf * CFrame.new(p) * CFrame.Angles(0, math.rad(30), 0), "worker")
	end
	for i = 1, e do
		local p = Layout.refineries[((i - 1) % 4) + 1] + Vector3.new(-22, 0, -12)
		PlotModels.figure(comp.folder, plot.cf * CFrame.new(p), "engineer")
	end
	for i = 1, s do
		local x = ({ -28, 28, -34 })[i]
		PlotModels.figure(comp.folder, plot.cf * CFrame.new(x, 0, -132) * CFrame.Angles(0, math.pi, 0), "security")
	end
end

local function buildExtractors(plot, profile)
	local counts = profile.data.clicker and profile.data.clicker.extractors or {}
	local list = {}
	for _, id in ipairs({ "super", "mega", "industrial", "advanced", "basic" }) do
		for _ = 1, counts[id] or 0 do
			if #list < 10 then
				table.insert(list, id)
			end
		end
	end
	local comp = component(plot, "Extractors")
	local sig = table.concat(list, ",")
	if comp.sig == sig then
		return
	end
	comp.sig = sig
	clearComponent(comp)
	for i, id in ipairs(list) do
		local x = -117 + (i - 1) * 26
		PlotModels.extractor(comp.folder, plot.cf * CFrame.new(x, 0, 133) * CFrame.Angles(0, math.pi, 0), id)
	end
end

local function buildDepot(plot, profile)
	local land = Formulas.fleetCounts(profile.data)
	local count = math.min(land, 3)
	local comp = component(plot, "Depot")
	local sig = tostring(count)
	if comp.sig == sig then
		return
	end
	comp.sig = sig
	clearComponent(comp)
	for i = 1, count do
		local truck = VehicleModels.truck(Color3.fromRGB(230, 200, 140))
		truck:PivotTo(plot.cf * CFrame.new(Layout.depot + Vector3.new(-30 + i * 14, 0, 0)) * CFrame.Angles(0, math.pi, 0))
		truck.Parent = comp.folder
	end
end

local function updateBoards(plot, profile)
	local data = profile.data
	local mods = Registry.PlayerState.mods(profile)
	local now = os.time()
	for slot, s in ipairs(plot.slots) do
		local rig = data.rigs[slot]
		local def = Economy.Slots[slot]
		local surveying = profile.rt.surveying and profile.rt.surveying[slot]
		local prompt = s.prompt
		local label = s.label
		s.board.Enabled = true
		prompt.Enabled = true
		local broken = (rig.brokenUntil or 0) > now
		local leaking = (rig.leakUntil or 0) > now
		if data.rank < def.rank then
			prompt.Enabled = false
			label.Text = "🔒 Site " .. slot .. "\nUnlocks at " .. Ranks.get(def.rank).name
			label.TextColor3 = Color3.fromRGB(200, 200, 200)
		elseif surveying then
			prompt.Enabled = false
			label.Text = "📡 Site " .. slot .. "\nSeismic survey in progress..."
			label.TextColor3 = Color3.fromRGB(120, 220, 255)
		elseif broken or leaking then
			prompt.ActionText = "Repair (free)"
			label.Text = "⚠️ Site " .. slot .. " - " .. (broken and "BROKEN DOWN" or "PIPELINE LEAK") .. "\nRepairing in " .. Format.time(math.max(rig.brokenUntil, rig.leakUntil) - now)
			label.TextColor3 = Color3.fromRGB(255, 90, 80)
		elseif rig.rarity == "" then
			prompt.ActionText = "Survey (" .. Format.money(Formulas.surveyCost(slot, rig.surveys)) .. ")"
			label.Text = "🚩 Site " .. slot .. "\nUnexplored - survey to find oil"
			label.TextColor3 = Color3.fromRGB(255, 170, 60)
		else
			local rarity = Economy.Rarities[Economy.RarityIndex[rig.rarity] or 1]
			label.TextColor3 = rarity.color
			if rig.tier == 0 then
				prompt.ActionText = "Build Rig (" .. Format.money(Economy.RigTiers[1].cost) .. ")"
				label.Text = rarity.name .. "\n" .. Format.barrels(rig.reserve) .. " reserve - build a rig!"
			elseif rig.reserve <= 0 then
				prompt.ActionText = "Survey again (" .. Format.money(Formulas.surveyCost(slot, rig.surveys)) .. ")"
				label.Text = "Site " .. slot .. " · DEPLETED\nSurvey to find a new reserve"
				label.TextColor3 = Color3.fromRGB(200, 200, 200)
			else
				local cap = Formulas.rigBuffer(rig)
				local rate = Formulas.rigRate(data, slot, mods, now)
				prompt.ActionText = rig.pipeline and "Collect (pipeline auto)" or ("Collect " .. Format.barrels(rig.buffer))
				local gusher = (rig.gusherUntil or 0) > now and " 🔥GUSHER" or ""
				label.Text = string.format(
					"%s · %s%s\n%s/s · %s left · %s/%s%s",
					Economy.RigTiers[rig.tier].name,
					rarity.name,
					gusher,
					Format.short(rate),
					Format.barrels(rig.reserve),
					Format.short(rig.buffer),
					Format.short(cap),
					rig.buffer >= cap - 0.5 and " FULL" or ""
				)
			end
		end
	end
	local cap = Formulas.storageCapacity(data, mods)
	plot.storageBoard.Enabled = true
	plot.storageLabel.Text = string.format(
		"🛢️ Storage %s / %s\nCrude %s · Refined %s",
		Format.short(data.crude + data.refined),
		Format.short(cap),
		Format.short(data.crude),
		Format.short(data.refined)
	)
end

function PlotService.refresh(profile)
	local plot = profile.rt.plotIndex and plots[profile.rt.plotIndex]
	if not plot or plot.owner ~= profile then
		return
	end
	for slot = 1, Economy.RIG_SLOTS do
		buildRigComponent(plot, profile, slot)
	end
	buildTanks(plot, profile)
	buildRefineries(plot, profile)
	buildHQ(plot, profile)
	buildStaff(plot, profile)
	buildDepot(plot, profile)
	buildExtractors(plot, profile)
	updateBoards(plot, profile)
	local title = string.upper(companyTitle(profile))
	plot.outerSign.Text = title
	plot.innerSign.Text = title
end

-- Prompt handling -----------------------------------------------------------------------
function PlotService.onSlotPrompt(index: number, slot: number, player: Player)
	local plot = plots[index]
	if not plot or not plot.owner or plot.owner.player ~= player then
		Registry.PlayerState.notify(player, "This oil field belongs to someone else.", "error")
		return
	end
	local profile = plot.owner
	local rig = profile.data.rigs[slot]
	local now = os.time()
	local Actions = Registry.Actions
	if (rig.brokenUntil or 0) > now or (rig.leakUntil or 0) > now then
		Actions.run(player, "RepairRig", { slot = slot })
	elseif rig.rarity == "" or (rig.tier > 0 and rig.reserve <= 0) then
		Actions.run(player, "SurveySlot", { slot = slot })
	elseif rig.tier == 0 then
		Actions.run(player, "BuildRig", { slot = slot })
	else
		Actions.run(player, "CollectRig", { slot = slot })
	end
end

-- Public helpers ---------------------------------------------------------------------------
function PlotService.rigPosition(profile, slot: number): Vector3?
	local plot = profile.rt.plotIndex and plots[profile.rt.plotIndex]
	if not plot then
		return nil
	end
	return (plot.cf * CFrame.new(Layout.rigs[slot])).Position
end

function PlotService.spawnCFrame(profile): CFrame?
	local index = profile.rt.plotIndex
	if not index then
		return nil
	end
	local cf = plots[index].cf * CFrame.new(Layout.spawn)
	-- face into the plot
	return CFrame.lookAt(cf.Position + Vector3.new(0, 3, 0), cf.Position + Vector3.new(0, 3, 0) - plots[index].cf.LookVector)
end

function PlotService.ownerOf(index: number)
	local plot = plots[index]
	return plot and plot.owner
end

function PlotService.sendTruck(profile, fleetId: string, trip: number)
	local index = profile.rt.plotIndex
	if not index then
		return
	end
	local def = Economy.Fleet[Economy.FleetIndex[fleetId]]
	EffectEvent:FireAllClients("truck", { plot = index, color = def.color, duration = trip })
end

function PlotService.surveyEffect(profile, slot: number, duration: number)
	local pos = PlotService.rigPosition(profile, slot)
	if pos then
		EffectEvent:FireAllClients("survey", { pos = pos, duration = duration })
	end
	PlotService.refresh(profile)
end

-- Assignment ------------------------------------------------------------------------------
local function assign(profile)
	for i = 1, Locations.MAX_PLOTS do
		local plot = plots[i]
		if not plot.owner then
			plot.owner = profile
			profile.rt.plotIndex = i
			plot.hqPrompt.Enabled = true
			plot.model:SetAttribute("OwnerUserId", profile.userId)
			profile.player:SetAttribute("PlotIndex", i)
			PlotService.refresh(profile)
			return i
		end
	end
	Registry.PlayerState.notify(profile.player, "All oil fields on this server are taken. Your oil still flows through pipelines!", "warning")
	return nil
end

local function release(profile)
	local index = profile.rt.plotIndex
	local plot = index and plots[index]
	if not plot or plot.owner ~= profile then
		return
	end
	plot.owner = nil
	profile.rt.plotIndex = nil
	plot.dynamic:ClearAllChildren()
	plot.comps = {}
	plot.hqPrompt.Enabled = false
	plot.model:SetAttribute("OwnerUserId", nil)
	plot.outerSign.Text = "AVAILABLE OIL FIELD"
	plot.innerSign.Text = "AVAILABLE OIL FIELD"
	plot.storageBoard.Enabled = false
	for _, s in ipairs(plot.slots) do
		s.prompt.Enabled = false
		s.board.Enabled = false
	end
end

function PlotService.Start()
	local folder = Kit.folder("Plots", Workspace:WaitForChild("World"))
	for i = 1, Locations.MAX_PLOTS do
		buildBase(i, folder)
	end
	Registry.PlayerState.ProfileLoaded:Connect(function(_player, profile)
		assign(profile)
	end)
	Registry.PlayerState.ProfileReleasing:Connect(function(player, profile)
		if not player.Parent or profile.released then
			release(profile)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		for _, plot in pairs(plots) do
			if plot.owner and plot.owner.player == player then
				release(plot.owner)
			end
		end
	end)
	-- live boards + incident visuals
	task.spawn(function()
		while true do
			task.wait(1)
			for _, plot in pairs(plots) do
				if plot.owner and not plot.owner.released then
					local ok, err = pcall(PlotService.refresh, plot.owner)
					if not ok then
						warn("[PlotService] refresh error:", err)
					end
				end
			end
		end
	end)
end

PlotService._plots = plots

return PlotService
