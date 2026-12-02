-- Spawns the player's owned vehicles (cars, helicopters, jets, yachts),
-- hands physics ownership to the driver and tracks distance driven.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Vehicles = require(Shared.Config.Vehicles)
local Locations = require(Shared.Locations)

local VehicleModels = require(Shared.Models.VehicleModels)
local Registry = require(script.Parent.Parent.Registry)

local VehicleService = {}

local active = {} -- [Player] = { model, id, def, root, seat, lastPos, idleSince }
local folder

local function ps()
	return Registry.PlayerState
end

function VehicleService.buildDisplay(id: string, paintId: string?): Model
	return VehicleModels.build(id, paintId, true, "lite")
end

function VehicleService.placeDisplay(id: string, groundCF: CFrame, parent: Instance, paintId: string?, detail: string?): Model
	local m = VehicleModels.build(id, paintId, true, detail)
	VehicleModels.placeOn(m, groundCF)
	m.Parent = parent
	return m
end

function VehicleService.active(player: Player)
	return active[player]
end

function VehicleService.despawn(player: Player)
	local a = active[player]
	if a then
		active[player] = nil
		if a.model then
			a.model:Destroy()
		end
	end
end

local function raycastDown(origin: Vector3, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = false
	return Workspace:Raycast(origin, Vector3.new(0, -300, 0), params)
end

-- Ground CFrame for a land vehicle in front of the player, or nil
local function groundInFront(character: Model): CFrame?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	look = look.Unit
	local ignore = { character, folder }
	for _, distance in ipairs({ 14, 9, -12 }) do
		local probe = root.Position + look * distance + Vector3.new(0, 12, 0)
		local hit = raycastDown(probe, ignore)
		if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.8 then
			-- make sure there is head room
			local pos = hit.Position
			return CFrame.lookAt(pos, pos + look)
		end
	end
	return nil
end

local function openSky(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, folder }
	return Workspace:Raycast(root.Position, Vector3.new(0, 120, 0), params) == nil
end

local function nearest(list, pos: Vector3)
	local best, bestDist = nil, math.huge
	for _, item in ipairs(list) do
		local p = typeof(item) == "CFrame" and item.Position or item
		local d = (p - pos).Magnitude
		if d < bestDist then
			best, bestDist = item, d
		end
	end
	return best
end

local function spawnCFrame(player: Player, def): CFrame
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = root and root.Position or Locations.CarSpawnDefault.Position
	if def.class == "car" then
		local cf = character and groundInFront(character)
		return cf or (Locations.CarSpawnDefault - Vector3.new(0, 3, 0))
	elseif def.class == "heli" then
		if character and openSky(character) then
			local cf = groundInFront(character)
			if cf then
				return cf * CFrame.new(0, 0, -12)
			end
		end
		local pad = nearest(Locations.HeliPads, pos)
		return CFrame.new(pad)
	elseif def.class == "jet" then
		return Locations.JetSpawn - Vector3.new(0, 6, 0)
	else
		local spawn = nearest(Locations.BoatSpawns, pos)
		-- boats rest on the invisible water plane (top at y = -1)
		return CFrame.new(spawn.Position.X, -1, spawn.Position.Z) * spawn.Rotation
	end
end

local function setupDrive(model: Model, def)
	local root = model.PrimaryPart :: BasePart
	local att = Instance.new("Attachment")
	att.Name = "DriveAttachment"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "Move"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	local mass = root.AssemblyMass
	if def.class == "car" or def.class == "yacht" then
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.xAxis
		lv.SecondaryTangentAxis = Vector3.zAxis
		lv.PlaneVelocity = Vector2.zero
		lv.MaxForce = mass * 120
		lv.Enabled = true -- parking brake until someone drives
	else
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.VectorVelocity = Vector3.zero
		lv.MaxForce = mass * 800
		lv.Enabled = false
	end
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Name = "Align"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = mass * 4000
	ao.MaxAngularVelocity = 6
	ao.Responsiveness = 25
	ao.CFrame = root.CFrame.Rotation
	ao.Enabled = true
	ao.Parent = root
end

function VehicleService.spawn(player: Player, profile, id: string)
	local def = Vehicles.ById[id]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false, "Respawn first"
	end
	VehicleService.despawn(player)
	if humanoid.SeatPart then
		humanoid.Sit = false
		task.wait(0.1)
	end
	local model = VehicleModels.build(id, profile.data.paints[id], false)
	local groundCF = spawnCFrame(player, def)
	pcall(function()
		player:RequestStreamAroundAsync(groundCF.Position, 5)
	end)
	VehicleModels.placeOn(model, groundCF * CFrame.new(0, 0.4, 0))
	model.Name = player.Name .. "_" .. def.name
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("Speed", def.speed)
	model:SetAttribute("Accel", def.accel)
	model:SetAttribute("Turn", def.turn)
	model.Parent = folder
	setupDrive(model, def)
	local root = model.PrimaryPart :: BasePart
	pcall(function()
		root:SetNetworkOwner(player)
	end)

	local seat = model:FindFirstChild("DriveSeat") :: VehicleSeat

	-- doors: the owner can open / close them (clients animate the hinges)
	if model:FindFirstChild("DoorL") then
		local doorPrompt = Instance.new("ProximityPrompt")
		doorPrompt.ActionText = "Open doors"
		doorPrompt.ObjectText = def.name
		doorPrompt.KeyboardKeyCode = Enum.KeyCode.F
		doorPrompt.MaxActivationDistance = 12
		doorPrompt.RequiresLineOfSight = false
		doorPrompt.Parent = root
		doorPrompt.Triggered:Connect(function(who)
			if who == player then
				local open = not model:GetAttribute("DoorsOpen")
				model:SetAttribute("DoorsOpen", open)
				doorPrompt.ActionText = open and "Close doors" or "Open doors"
			end
		end)
	end
	local entry = { model = model, id = id, def = def, root = root, seat = seat, lastPos = root.Position, idleSince = os.clock() }
	active[player] = entry

	-- only the owner may drive; passengers can use the other seats
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		if occupant then
			local who = Players:GetPlayerFromCharacter(occupant.Parent)
			if who ~= player then
				task.defer(function()
					occupant.Sit = false
					local weld = seat:FindFirstChild("SeatWeld")
					if weld then
						weld:Destroy()
					end
				end)
				if who then
					ps().notify(who, "Only the owner can drive this vehicle. Use a passenger seat!", "error")
				end
			end
		end
	end)

	task.delay(0.2, function()
		if active[player] == entry and humanoid.Parent then
			seat:Sit(humanoid)
		end
	end)
	return true
end

local function registerActions()
	local Actions = Registry.Actions
	Actions.register("SpawnVehicle", function(player, profile, payload)
		local id = Actions.str(payload.id, 30)
		local def = id and Vehicles.ById[id]
		if not def then
			return false, "Unknown vehicle"
		end
		if not profile.data.vehicles[id] then
			return false, "You don't own this vehicle"
		end
		local rt = profile.rt
		if rt.lastVehicleSpawn and os.clock() - rt.lastVehicleSpawn < Vehicles.SPAWN_COOLDOWN then
			return false, "Wait a moment before spawning again"
		end
		rt.lastVehicleSpawn = os.clock()
		local ok, err = VehicleService.spawn(player, profile, id)
		if not ok then
			return false, err
		end
		local hint = ""
		if def.class == "heli" or def.class == "jet" then
			hint = " Fly with W/S + A/D, climb with E, descend with Q (R1/L1 on gamepad)."
		end
		return true, def.name .. " is ready!" .. hint
	end)
	Actions.register("DespawnVehicle", function(player)
		if not active[player] then
			return false, "No vehicle out"
		end
		VehicleService.despawn(player)
		return true, "Vehicle returned to your garage"
	end)
end

local function tick()
	for player, a in pairs(active) do
		if not a.model.Parent or not a.root.Parent then
			active[player] = nil
		else
			local pos = a.root.Position
			if pos.Y < -120 then
				VehicleService.despawn(player)
				ps().notify(player, "Your vehicle was lost and returned to the garage.", "warning")
			else
				local occupant = a.seat and a.seat.Occupant
				local driving = occupant and Players:GetPlayerFromCharacter(occupant.Parent) == player
				if driving then
					a.idleSince = os.clock()
					local moved = (pos - a.lastPos).Magnitude
					if moved > 1 and moved < 500 then
						local profile = ps().get(player)
						if profile then
							ps().progress(profile, "distance", moved)
						end
					end
				elseif os.clock() - a.idleSince > 600 then
					VehicleService.despawn(player)
				end
				a.lastPos = pos
			end
		end
	end
end

function VehicleService.Start()
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = Workspace
	registerActions()
	Players.PlayerRemoving:Connect(VehicleService.despawn)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn("[VehicleService] tick error:", err)
			end
		end
	end)
end

return VehicleService
