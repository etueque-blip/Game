-- Client-side visual & audio effects: pumpjack and rotor animation,
-- fleet trucks leaving plots, survey pulses, cash popups, rank-up and
-- discovery banners, fountains, fireworks and sandstorms.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Ranks = require(Shared.Config.Ranks)
local Locations = require(Shared.Locations)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Scale = require(UI.Scale)
local HUD = require(UI.HUD)
local State = require(script.Parent.Parent.State)

local Effects = {}

local player = Players.LocalPlayer
local fxFolder
local overlay

-- Sounds ---------------------------------------------------------------------------------
local sounds = {}
local function makeSound(name: string, id: string, volume: number)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = volume
	s.Parent = SoundService
	sounds[name] = s
end

local function play(name: string)
	if State.data and State.data.settings and State.data.settings.sfx == false then
		return
	end
	local s = sounds[name]
	if s then
		SoundService:PlayLocalSound(s)
	end
end

-- Animated parts ----------------------------------------------------------------------------
local function animate()
	local camera = Workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position or Vector3.zero
	local t = os.clock()
	for _, part in ipairs(CollectionService:GetTagged("Pumpjack")) do
		local pivot = part:GetAttribute("Pivot")
		local offset = part:GetAttribute("Offset")
		if pivot and offset and (pivot.Position - camPos).Magnitude < 450 then
			local angle = math.sin(t * (part:GetAttribute("Speed") or 1.5) + (part:GetAttribute("Phase") or 0)) * 0.3
			part.CFrame = pivot * CFrame.Angles(angle, 0, 0) * offset
		end
	end
	for _, part in ipairs(CollectionService:GetTagged("Rotor")) do
		local hubRef = part:FindFirstChild("Hub")
		local hub = hubRef and hubRef.Value
		local offset = part:GetAttribute("Offset")
		if hub and hub.Parent and offset then
			part.CFrame = hub.CFrame * offset * CFrame.Angles(0, t * 22, 0)
		end
	end
end

local fountainJets = {}
local function animateFountains()
	local t = os.clock()
	for i, jet in ipairs(fountainJets) do
		if jet.part.Parent then
			local h = 8 + 10 * (0.5 + 0.5 * math.sin(t * 1.6 + i * 0.7))
			jet.part.Size = Vector3.new(h, jet.part.Size.Y, jet.part.Size.Z)
			jet.part.CFrame = CFrame.new(jet.base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end
end

-- Fleet trucks ----------------------------------------------------------------------------------
local function buildTruck(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Truck"
	local function part(size, cf, c, material, shape)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = c
		p.Material = material or Enum.Material.SmoothPlastic
		if shape then
			p.Shape = shape
		end
		p.Parent = m
		return p
	end
	local root = part(Vector3.new(7, 1, 26), CFrame.new(0, 2.2, 0), Color3.fromRGB(25, 25, 28), Enum.Material.Metal)
	part(Vector3.new(7.4, 6, 6), CFrame.new(0, 5, -10), color)
	part(Vector3.new(18, 7, 7), CFrame.new(0, 6.3, 3) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(225, 225, 230), Enum.Material.Metal, Enum.PartType.Cylinder)
	for _, z in ipairs({ -10, 4, 10 }) do
		for _, x in ipairs({ -3.3, 3.3 }) do
			part(Vector3.new(1.2, 3.4, 3.4), CFrame.new(x, 1.7, z), Color3.fromRGB(20, 20, 22), nil, Enum.PartType.Cylinder)
		end
	end
	m.PrimaryPart = root
	return m
end

local activeTrucks = 0
local function sendTruck(info)
	if activeTrucks >= 10 then
		return
	end
	local plotCF = Locations.plotCFrame(info.plot)
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - plotCF.Position).Magnitude > 900 then
		return
	end
	local layout = Locations.PlotLayout
	local depot = (plotCF * CFrame.new(layout.depot)).Position
	local gate = (plotCF * CFrame.new(layout.gate)).Position
	local highwayZ = gate.Z < 0 and -14 or 14
	local points = {
		depot,
		Vector3.new(gate.X, depot.Y, gate.Z),
		Vector3.new(gate.X, depot.Y, highwayZ),
		Vector3.new(gate.X - 420, depot.Y, highwayZ),
	}
	local truck = buildTruck(info.color or Color3.fromRGB(230, 200, 140))
	truck.Parent = fxFolder
	activeTrucks += 1
	local total = 0
	local lengths = {}
	for i = 1, #points - 1 do
		lengths[i] = (points[i + 1] - points[i]).Magnitude
		total += lengths[i]
	end
	local duration = math.clamp((info.duration or 30) / 2, 8, 30)
	local start = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local alpha = (os.clock() - start) / duration
		if alpha >= 1 or not truck.Parent then
			conn:Disconnect()
			truck:Destroy()
			activeTrucks -= 1
			return
		end
		local d = alpha * total
		for i = 1, #lengths do
			if d <= lengths[i] or i == #lengths then
				local a, b = points[i], points[i + 1]
				local t = math.clamp(d / lengths[i], 0, 1)
				local pos = a:Lerp(b, t)
				truck:PivotTo(CFrame.lookAt(pos + Vector3.new(0, 0.2, 0), b + Vector3.new(0, 0.2, 0)))
				break
			end
			d -= lengths[i]
		end
	end)
end

-- Survey pulses ----------------------------------------------------------------------------------
local function surveyPulse(info)
	local pos = info.pos
	local duration = info.duration or 10
	local start = os.clock()
	task.spawn(function()
		while os.clock() - start < duration do
			local ring = Instance.new("Part")
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CastShadow = false
			ring.Shape = Enum.PartType.Cylinder
			ring.Material = Enum.Material.Neon
			ring.Color = Color3.fromRGB(80, 200, 255)
			ring.Transparency = 0.3
			ring.Size = Vector3.new(0.3, 4, 4)
			ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			ring.Parent = fxFolder
			TweenService:Create(ring, TweenInfo.new(1.4, Enum.EasingStyle.Quad), {
				Size = Vector3.new(0.3, 60, 60),
				Transparency = 1,
			}):Play()
			task.delay(1.5, function()
				ring:Destroy()
			end)
			task.wait(1.2)
		end
	end)
end

-- UI effects --------------------------------------------------------------------------------------
local function cashPopup(info)
	if not HUD.gui then
		return
	end
	local label = Kit.text(HUD.gui, "+" .. Format.money(info.amount) .. "  " .. (info.label or ""), 18, Theme.green, Theme.black, {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(20 * Scale.value, 118 * Scale.value),
		Size = UDim2.fromOffset(360, 24),
		TextStrokeTransparency = 0.4,
	})
	Scale.attach(label)
	TweenService:Create(label, TweenInfo.new(1.6), {
		Position = UDim2.fromOffset(20 * Scale.value, 150 * Scale.value),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(1.7, function()
		label:Destroy()
	end)
	play("cash")
end

local function banner(title: string, subtitle: string, color: Color3)
	local frame = Kit.frame(overlay, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(620, 150),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.05,
	})
	Kit.corner(frame, 18)
	Kit.stroke(frame, color, 3)
	local ui = Scale.attach(frame)
	Kit.text(frame, title, 40, color, Theme.black, {
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 0, 56),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Kit.text(frame, subtitle, 20, Theme.text, Theme.bold, {
		Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 0, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local base = ui.Scale
	ui.Scale = base * 0.5
	TweenService:Create(ui, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = base }):Play()
	-- confetti
	for _ = 1, 40 do
		local c = Kit.frame(overlay, {
			Size = UDim2.fromOffset(math.random(8, 14), math.random(8, 14)),
			Position = UDim2.new(math.random(), 0, -0.05, 0),
			BackgroundColor3 = Color3.fromHSV(math.random(), 0.8, 1),
			Rotation = math.random(0, 360),
		})
		TweenService:Create(c, TweenInfo.new(math.random(18, 32) / 10, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(c.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.1, 0),
			Rotation = c.Rotation + math.random(-360, 360),
		}):Play()
		task.delay(3.4, function()
			c:Destroy()
		end)
	end
	task.delay(4, function()
		TweenService:Create(frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		task.wait(0.4)
		frame:Destroy()
	end)
	play("fanfare")
end

local function onEffect(kind: string, info)
	if kind == "truck" then
		sendTruck(info)
	elseif kind == "survey" then
		surveyPulse(info)
	elseif kind == "cash" then
		cashPopup(info)
	elseif kind == "rankup" then
		local rank = Ranks.get(info.rank)
		banner(rank.icon .. " RANK UP!", "You are now " .. rank.name, rank.color)
	elseif kind == "discovery" then
		local index = Economy.RarityIndex[info.rarity] or 1
		local rarity = Economy.Rarities[index]
		if index >= 3 then
			banner("🛢️ " .. string.upper(rarity.name) .. "!", string.format("Site %d · x%.1f oil output", info.slot, rarity.mult), rarity.color)
		else
			play("cash")
		end
	end
end

-- Fireworks & weather ---------------------------------------------------------------------------
local function firework()
	local center = Locations.BURJ + Vector3.new(math.random(-260, 260), math.random(220, 520), math.random(-200, 260))
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(center)
	p.Parent = fxFolder
	local color = Color3.fromHSV(math.random(), 0.85, 1)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(1.2, 2)
	emitter.Speed = NumberRange.new(60, 90)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 2
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Rate = 0
	emitter.Parent = p
	emitter:Emit(90)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 60
	light.Brightness = 4
	light.Parent = p
	TweenService:Create(light, TweenInfo.new(1.2), { Brightness = 0 }):Play()
	task.delay(3, function()
		p:Destroy()
	end)
end

local atmosphereBase = nil
local function weather()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		return
	end
	if not atmosphereBase then
		atmosphereBase = { density = atmosphere.Density, haze = atmosphere.Haze, color = atmosphere.Color }
	end
	local market = State.global.market
	local sandstorm = market and market.event and market.event.id == "sandstorm"
	local target = sandstorm and { density = 0.62, haze = 3, color = Color3.fromRGB(210, 160, 100) } or atmosphereBase
	atmosphere.Density += (target.density - atmosphere.Density) * 0.05
	atmosphere.Haze += (target.haze - atmosphere.Haze) * 0.05
	atmosphere.Color = atmosphere.Color:Lerp(target.color, 0.05)
end

function Effects.init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientFX"
	fxFolder.Parent = Workspace
	overlay = Kit.new("ScreenGui", {
		Name = "DSTOverlay",
		ResetOnSpawn = false,
		DisplayOrder = 30,
		IgnoreGuiInset = true,
		Parent = player:WaitForChild("PlayerGui"),
	})

	makeSound("click", "rbxasset://sounds/clickfast.wav", 0.4)
	makeSound("cash", "rbxasset://sounds/electronicpingshort.wav", 0.35)
	makeSound("notify", "rbxasset://sounds/electronicpingshort.wav", 0.25)
	makeSound("fanfare", "rbxasset://sounds/electronicpingshort.wav", 0.6)
	Kit.clickSound = function()
		play("click")
	end
	HUD.notifySound = function(kind)
		if kind ~= "info" then
			play("notify")
		end
	end

	Remotes.event("Effect").OnClientEvent:Connect(onEffect)

	task.spawn(function()
		local world = Workspace:WaitForChild("World", 30)
		if world then
			for _, d in ipairs(world:GetDescendants()) do
				if d:IsA("BasePart") and d.Name == "FountainJet" then
					table.insert(fountainJets, { part = d, base = d.Position - Vector3.new(0, d.Size.X / 2, 0) })
				end
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		animate()
		animateFountains()
	end)

	task.spawn(function()
		while true do
			task.wait(0.8)
			local events = State.global.events
			local clock = Lighting.ClockTime
			local night = clock >= 18.7 or clock < 5.3
			local weekendNight = events and events.weekend and night and math.random() < 0.25
			if (events and events.season and events.season.fireworks and night) or weekendNight then
				firework()
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			weather()
		end
	end)
end

return Effects
