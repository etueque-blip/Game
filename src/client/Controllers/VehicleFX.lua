-- Client-side vehicle detail for nearby vehicles: spinning & steering wheels
-- with raycast suspension, brake lights, turn indicators, opening doors and
-- engine sounds. Only the closest vehicles are animated (quality-scaled).

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Audio = require(Shared.Config.Audio)

local Graphics = require(script.Parent.Graphics)
local State = require(script.Parent.Parent.State)

local VehicleFX = {}

local MAX_ANIMATED = 10
local AMBER_ON = Color3.fromRGB(255, 170, 40)
local AMBER_OFF = Color3.fromRGB(80, 50, 10)
local BRAKE_ON = Color3.fromRGB(255, 40, 40)
local BRAKE_OFF = Color3.fromRGB(150, 10, 10)

local cache = {} -- [Model] = state

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function stateFor(model: Model)
	local st = cache[model]
	if st then
		return st
	end
	st = { wheels = {}, doors = {}, tails = {}, left = {}, right = {}, spin = 0, door = 0, lastSpeed = 0 }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") and d.Name == "Joint" and d.Part1 then
			local p = d.Part1
			if p:GetAttribute("Joint") == "wheel" then
				table.insert(st.wheels, { joint = d, front = p:GetAttribute("Front") == true, radius = p.Size.Y / 2 })
			elseif p:GetAttribute("Joint") == "door" then
				table.insert(st.doors, { joint = d, side = p:GetAttribute("Side") or 1 })
			end
		elseif d:IsA("BasePart") then
			if d.Name == "TailLight" then
				table.insert(st.tails, d)
			elseif d.Name == "IndicatorL" then
				table.insert(st.left, d)
			elseif d.Name == "IndicatorR" then
				table.insert(st.right, d)
			end
		end
	end
	local root = model.PrimaryPart
	local class = model:GetAttribute("Class")
	local def = Audio.Engine[class or "car"]
	if root and def then
		local sound = Instance.new("Sound")
		sound.Name = "EngineFX"
		sound.SoundId = def.id
		sound.Looped = true
		sound.Volume = 0
		sound.RollOffMinDistance = 12
		sound.RollOffMaxDistance = Audio.HEAR_DISTANCE
		sound.Parent = root
		st.sound = sound
		st.soundDef = def
	end
	cache[model] = st
	return st
end

local function release(model: Model)
	local st = cache[model]
	if st and st.sound then
		st.sound:Destroy()
	end
	cache[model] = nil
end

local function animate(model: Model, st, dt: number, t: number)
	local root = model.PrimaryPart
	local seat = model:FindFirstChild("DriveSeat") :: VehicleSeat?
	if not root then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local forward = root.CFrame.LookVector
	local speed = velocity:Dot(forward)
	local steer = seat and seat.SteerFloat or 0
	local throttle = seat and seat.ThrottleFloat or 0
	local occupied = seat and seat.Occupant ~= nil

	-- wheels: spin, steer and suspension
	if #st.wheels > 0 then
		rayParams.FilterDescendantsInstances = { model }
		for _, w in ipairs(st.wheels) do
			local radius = math.max(w.radius, 0.5)
			local rest = root.CFrame * w.joint.C0
			local hit = Workspace:Raycast(rest.Position + Vector3.new(0, 1.5, 0), Vector3.new(0, -(radius + 2.5), 0), rayParams)
			local offset = 0
			if hit then
				offset = math.clamp((hit.Position.Y + radius) - rest.Position.Y, -0.45, 0.45)
			end
			local steerAngle = w.front and (-steer * 0.5) or 0
			w.joint.Transform = CFrame.new(0, offset, 0) * CFrame.Angles(0, steerAngle, 0) * CFrame.Angles(-st.spin / radius, 0, 0)
		end
		st.spin += speed * dt
	end

	-- brake lights: braking = throttle against the direction of travel, or slowing down
	local braking = (math.abs(speed) > 2 and math.sign(throttle) ~= 0 and math.sign(throttle) ~= math.sign(speed)) or (st.lastSpeed - math.abs(speed) > 8 * dt)
	st.lastSpeed = math.abs(speed)
	for _, tail in ipairs(st.tails) do
		tail.Color = braking and BRAKE_ON or BRAKE_OFF
	end

	-- indicators blink while turning at city speeds
	local blink = (t % 0.8) < 0.4
	local leftOn = occupied and steer < -0.3 and math.abs(speed) < 70 and blink
	local rightOn = occupied and steer > 0.3 and math.abs(speed) < 70 and blink
	for _, p in ipairs(st.left) do
		p.Color = leftOn and AMBER_ON or AMBER_OFF
	end
	for _, p in ipairs(st.right) do
		p.Color = rightOn and AMBER_ON or AMBER_OFF
	end

	-- doors swing smoothly on their hinges
	local target = model:GetAttribute("DoorsOpen") and 1 or 0
	st.door += (target - st.door) * math.min(1, dt * 5)
	for _, door in ipairs(st.doors) do
		door.joint.Transform = CFrame.Angles(0, door.side * math.rad(68) * st.door, 0)
	end

	-- engine sound follows speed & throttle
	if st.sound then
		local def = st.soundDef
		local maxSpeed = model:GetAttribute("Speed") or 100
		local frac = math.clamp(math.abs(speed) / maxSpeed, 0, 1)
		local sfx = not (State.data and State.data.settings and State.data.settings.sfx == false)
		if occupied and sfx then
			if not st.sound.IsPlaying then
				st.sound:Play()
			end
			st.sound.PlaybackSpeed = def.basePitch + (def.maxPitch - def.basePitch) * (frac * 0.8 + math.abs(throttle) * 0.2)
			st.sound.Volume = def.volume * (0.4 + 0.6 * math.max(frac, math.abs(throttle)))
		elseif st.sound.IsPlaying then
			st.sound:Stop()
		end
	end
end

local function step(dt: number)
	local folder = Workspace:FindFirstChild("Vehicles")
	local camera = Workspace.CurrentCamera
	if not folder or not camera then
		return
	end
	local camPos = camera.CFrame.Position
	local range = Graphics.config().vehicleDetailDistance
	local nearby = {}
	for _, model in ipairs(folder:GetChildren()) do
		if model:IsA("Model") and model.PrimaryPart then
			local dist = (model.PrimaryPart.Position - camPos).Magnitude
			if dist < range then
				table.insert(nearby, { model = model, dist = dist })
			end
		end
	end
	table.sort(nearby, function(a, b)
		return a.dist < b.dist
	end)
	local active = {}
	local t = os.clock()
	for i = 1, math.min(MAX_ANIMATED, #nearby) do
		local model = nearby[i].model
		active[model] = true
		animate(model, stateFor(model), dt, t)
	end
	for model in pairs(cache) do
		if not active[model] or not model.Parent then
			release(model)
		end
	end
end

function VehicleFX.init()
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[VehicleFX]", err)
		end
	end)
end

return VehicleFX
