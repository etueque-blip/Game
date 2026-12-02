-- Arcade vehicle physics for the local driver. The server hands network
-- ownership of the vehicle to its owner; this controller drives the
-- vehicle's LinearVelocity / AlignOrientation from VehicleSeat input, which
-- works with keyboard, touch thumbstick and gamepad. Aircraft add
-- climb / descend actions (E/Q, R1/L1, or on-screen buttons).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Scale = require(UI.Scale)

local VehicleController = {}

local player = Players.LocalPlayer
local current = nil
local hud, speedLabel, hintLabel
local vertical = { up = 0, down = 0 }

local function approach(value: number, target: number, step: number): number
	if value < target then
		return math.min(target, value + step)
	end
	return math.max(target, value - step)
end

local function yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function forwardOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function bindAircraftControls()
	local function handler(name, inputState)
		local value = inputState == Enum.UserInputState.Begin and 1 or 0
		if inputState == Enum.UserInputState.Change then
			return Enum.ContextActionResult.Sink
		end
		if name == "DSTAscend" then
			vertical.up = value
		else
			vertical.down = value
		end
		return Enum.ContextActionResult.Sink
	end
	ContextActionService:BindActionAtPriority("DSTAscend", handler, true, 2500, Enum.KeyCode.E, Enum.KeyCode.ButtonR1)
	ContextActionService:BindActionAtPriority("DSTDescend", handler, true, 2500, Enum.KeyCode.Q, Enum.KeyCode.ButtonL1)
	ContextActionService:SetTitle("DSTAscend", "▲")
	ContextActionService:SetTitle("DSTDescend", "▼")
	ContextActionService:SetPosition("DSTAscend", UDim2.new(1, -160, 1, -190))
	ContextActionService:SetPosition("DSTDescend", UDim2.new(1, -160, 1, -120))
end

local function unbindAircraftControls()
	ContextActionService:UnbindAction("DSTAscend")
	ContextActionService:UnbindAction("DSTDescend")
	vertical.up, vertical.down = 0, 0
end

local function groundRay(model: Model, origin: Vector3, length: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { model }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return Workspace:Raycast(origin, Vector3.new(0, -length, 0), params)
end

local function stop()
	local c = current
	current = nil
	if not c then
		return
	end
	if c.conn then
		c.conn:Disconnect()
	end
	unbindAircraftControls()
	hud.Visible = false
	if c.lv and c.lv.Parent then
		if c.class == "car" or c.class == "yacht" then
			-- parking brake
			c.lv.PlaneVelocity = Vector2.zero
			c.lv.MaxForce = c.root.AssemblyMass * 120
			c.lv.Enabled = true
		else
			c.lv.VectorVelocity = Vector3.zero
			c.lv.Enabled = false
		end
		c.ao.CFrame = CFrame.Angles(0, c.yaw, 0)
	end
end

local function update(dt: number)
	local c = current
	if not c then
		return
	end
	if not c.model.Parent or not c.root.Parent or c.seat.Occupant == nil then
		stop()
		return
	end
	local seat = c.seat
	local throttle = seat.ThrottleFloat
	local steer = seat.SteerFloat
	local mass = c.root.AssemblyMass
	local maxSpeed = c.maxSpeed

	if c.class == "car" or c.class == "yacht" then
		local isBoat = c.class == "yacht"
		local reverseMax = maxSpeed * (isBoat and 0.3 or 0.4)
		local target = throttle > 0 and throttle * maxSpeed or throttle * reverseMax
		local accel = c.accel
		if throttle == 0 then
			c.speed = approach(c.speed, 0, accel * 0.7 * dt)
		elseif math.sign(target) ~= math.sign(c.speed) and math.abs(c.speed) > 1 then
			c.speed = approach(c.speed, target, accel * 2.2 * dt) -- braking
		else
			c.speed = approach(c.speed, target, accel * dt)
		end
		local grounded = true
		local up = Vector3.yAxis
		if not isBoat then
			local hit = groundRay(c.model, c.root.Position, c.rideHeight + 3)
			grounded = hit ~= nil
			if hit and hit.Normal.Y > 0.6 then
				up = up:Lerp(hit.Normal, 0.6).Unit
			end
		end
		local speedFactor = math.clamp(math.abs(c.speed) / 18, 0, 1)
		if isBoat then
			speedFactor = math.clamp(0.35 + math.abs(c.speed) / 30, 0, 1)
		end
		local turnRate = c.turn * speedFactor * (1 - 0.35 * math.clamp(math.abs(c.speed) / maxSpeed, 0, 1))
		local dir = c.speed >= 0 and 1 or -1
		if grounded then
			c.yaw -= steer * turnRate * dt * dir
		end
		local forward = forwardOf(c.yaw)
		if grounded then
			c.lv.Enabled = true
			c.lv.MaxForce = mass * (isBoat and 60 or 140)
			c.lv.PlaneVelocity = Vector2.new(forward.X * c.speed, forward.Z * c.speed)
		else
			c.lv.Enabled = false
		end
		local look = (forward - up * forward:Dot(up))
		look = look.Magnitude > 0.01 and look.Unit or forward
		local cf = CFrame.lookAt(Vector3.zero, look, up)
		if isBoat then
			local t = os.clock()
			cf = cf * CFrame.Angles(math.sin(t * 1.3) * 0.015, 0, math.sin(t * 0.9) * 0.02 + steer * 0.06 * speedFactor)
		end
		c.ao.CFrame = cf
		local real = c.root.AssemblyLinearVelocity
		speedLabel.Text = string.format("%d km/h", math.floor(Vector3.new(real.X, 0, real.Z).Magnitude * 1.2))
	else
		local isJet = c.class == "jet"
		local target = throttle * maxSpeed
		if isJet then
			-- jets keep momentum; S slows down
			if throttle > 0 then
				c.speed = approach(c.speed, maxSpeed * throttle, c.accel * dt)
			elseif throttle < 0 then
				c.speed = approach(c.speed, 0, c.accel * 1.5 * dt)
			end
		else
			c.speed = approach(c.speed, target, c.accel * dt * (throttle == 0 and 0.8 or 1))
		end
		local climbInput = vertical.up - vertical.down
		local climbSpeed = isJet and maxSpeed * 0.35 or 45
		local hit = groundRay(c.model, c.root.Position, c.rideHeight + 4)
		local onGround = hit ~= nil
		if isJet and onGround and c.speed < maxSpeed * 0.35 and climbInput > 0 then
			climbInput = 0 -- need takeoff speed
		end
		if c.root.Position.Y > 1500 and climbInput > 0 then
			climbInput = 0
		end
		local turnRate = c.turn * (isJet and math.clamp(c.speed / (maxSpeed * 0.3), 0.2, 1) or 1)
		c.yaw -= steer * turnRate * dt
		local forward = forwardOf(c.yaw)
		local velocity = forward * c.speed + Vector3.new(0, climbInput * climbSpeed, 0)
		if not isJet and climbInput == 0 and onGround and math.abs(c.speed) < 2 then
			-- resting on the ground: let gravity hold it
			c.lv.Enabled = false
		else
			c.lv.Enabled = true
			c.lv.MaxForce = mass * 900
			c.lv.VectorVelocity = velocity
		end
		local speedFrac = math.clamp(c.speed / maxSpeed, -1, 1)
		local pitch = isJet and (climbInput * 0.35) or (-speedFrac * 0.22 + climbInput * 0.05)
		local roll = steer * (isJet and 0.6 or 0.25) * math.clamp(math.abs(speedFrac) + 0.2, 0, 1)
		c.ao.CFrame = CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(pitch, 0, -roll)
		local altitude = math.floor(math.max(0, c.root.Position.Y - 4) * 0.3)
		speedLabel.Text = string.format("%d km/h · ALT %d m", math.floor(math.abs(c.speed) * 1.2), altitude)
	end
end

local function start(seat: VehicleSeat)
	local model = seat:FindFirstAncestorOfClass("Model")
	if not model or model:GetAttribute("OwnerUserId") ~= player.UserId then
		return
	end
	local root = model.PrimaryPart
	if not root then
		return
	end
	local lv = root:WaitForChild("Move", 3) :: LinearVelocity?
	local ao = root:WaitForChild("Align", 3) :: AlignOrientation?
	if not lv or not ao then
		return
	end
	stop()
	local class = model:GetAttribute("Class")
	-- ride height: distance from the root to the lowest collider
	local minY = math.huge
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide and not d:IsA("Seat") and not d:IsA("VehicleSeat") then
			minY = math.min(minY, d.Position.Y - d.Size.Y / 2)
		end
	end
	current = {
		model = model,
		seat = seat,
		root = root,
		lv = lv,
		ao = ao,
		class = class,
		maxSpeed = model:GetAttribute("Speed") or 80,
		accel = model:GetAttribute("Accel") or 40,
		turn = model:GetAttribute("Turn") or 1.8,
		yaw = yawOf(root.CFrame),
		speed = 0,
		rideHeight = minY < math.huge and (root.Position.Y - minY) or 3,
	}
	ao.Enabled = true
	if class == "heli" or class == "jet" then
		bindAircraftControls()
		hintLabel.Text = "W/S speed · A/D turn · E climb · Q descend · Space exit\n(Gamepad: RT/LT · stick · R1/L1 · Mobile: ▲ ▼ buttons)"
	elseif class == "yacht" then
		hintLabel.Text = "W/S throttle · A/D steer · Space to leave the helm"
	else
		hintLabel.Text = "W/S drive · A/D steer · Space to exit"
	end
	hud.Visible = true
	current.conn = RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(update, dt)
		if not ok then
			warn("[VehicleController]", err)
		end
	end)
end

local function hookCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(function(active, seatPart)
		if active and seatPart and seatPart:IsA("VehicleSeat") and seatPart.Name == "DriveSeat" then
			start(seatPart)
		else
			stop()
		end
	end)
	humanoid.Died:Connect(stop)
end

function VehicleController.init()
	local gui = Kit.new("ScreenGui", {
		Name = "DSTVehicle",
		ResetOnSpawn = false,
		DisplayOrder = 4,
		Parent = player:WaitForChild("PlayerGui"),
	})
	hud = Kit.frame(gui, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(420, 74),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.15,
		Visible = false,
	})
	Scale.attach(hud)
	Kit.corner(hud, 12)
	Kit.stroke(hud, Theme.gold, 1, 0.4)
	Kit.pad(hud, 10, 6)
	speedLabel = Kit.text(hud, "0 km/h", 24, Theme.gold, Theme.black, { Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Center })
	hintLabel = Kit.text(hud, "", 12, Theme.muted, Theme.bold, {
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	if player.Character then
		task.spawn(hookCharacter, player.Character)
	end
	player.CharacterAdded:Connect(hookCharacter)
end

return VehicleController
