-- Graphics quality (Low / Medium / High / Ultra), time-of-day lighting
-- (day, sunset, night), night lights with distance culling, lit windows,
-- particle budgets and weather. Everything here is client-side only.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)

local State = require(script.Parent.Parent.State)

local Graphics = {
	Changed = Util.Signal.new(),
}

-- Quality presets ---------------------------------------------------------------------
Graphics.LEVELS = {
	low = {
		shadows = false,
		bloom = false,
		sunRays = false,
		dof = false,
		lightRadius = 140,
		maxLights = 10,
		windowLights = 0.35, -- fraction of window bands lit at night
		traffic = 4,
		ambientAir = false,
		boats = 1,
		particleMult = 0.3,
		effectDistance = 260,
		waterReflect = 0.25,
		atmosphere = 0.85,
		vehicleDetailDistance = 90,
	},
	medium = {
		shadows = false,
		bloom = true,
		sunRays = false,
		dof = false,
		lightRadius = 220,
		maxLights = 22,
		windowLights = 0.55,
		traffic = 8,
		ambientAir = true,
		boats = 2,
		particleMult = 0.6,
		effectDistance = 400,
		waterReflect = 0.45,
		atmosphere = 1,
		vehicleDetailDistance = 150,
	},
	high = {
		shadows = true,
		bloom = true,
		sunRays = true,
		dof = false,
		lightRadius = 360,
		maxLights = 44,
		windowLights = 0.7,
		traffic = 14,
		ambientAir = true,
		boats = 3,
		particleMult = 1,
		effectDistance = 600,
		waterReflect = 0.6,
		atmosphere = 1,
		vehicleDetailDistance = 240,
	},
	ultra = {
		shadows = true,
		bloom = true,
		sunRays = true,
		dof = true,
		lightRadius = 600,
		maxLights = 90,
		windowLights = 0.8,
		traffic = 22,
		ambientAir = true,
		boats = 4,
		particleMult = 1.4,
		effectDistance = 900,
		waterReflect = 0.75,
		atmosphere = 1,
		vehicleDetailDistance = 400,
	},
}

local preferenceOverride = nil
local currentLevel = "high"

function Graphics.isMobile(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Graphics.isConsole(): boolean
	local ok, result = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	return ok and result == true
end

function Graphics.deviceName(): string
	if Graphics.isConsole() then
		return "console"
	elseif Graphics.isMobile() then
		return "phone / tablet"
	end
	return "computer"
end

local function autoLevel(): string
	local saved = 0
	pcall(function()
		saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if Graphics.isMobile() then
		return (saved >= 7) and "medium" or "low"
	elseif Graphics.isConsole() then
		return "high"
	end
	if saved == 0 or saved >= 6 then
		return "high"
	elseif saved <= 3 then
		return "low"
	end
	return "medium"
end

function Graphics.preference(): string
	if preferenceOverride then
		return preferenceOverride
	end
	local data = State.data
	return (data and data.settings and data.settings.graphics) or "auto"
end

function Graphics.level(): string
	return currentLevel
end

function Graphics.config()
	return Graphics.LEVELS[currentLevel]
end

function Graphics.setPreference(pref: string)
	preferenceOverride = pref
	Graphics.apply()
end

-- Lighting keyframes over the 24h clock --------------------------------------------------
local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local NIGHT = {
	ambient = c(34, 38, 60),
	outdoor = c(52, 60, 92),
	brightness = 1.2,
	shift = c(30, 40, 80),
	atmo = c(50, 60, 100),
	decay = c(28, 32, 64),
	density = 0.36,
	haze = 1.0,
	tint = c(205, 212, 255),
	exposure = 0.25,
	bloom = 1.2,
}
local DAWN = {
	ambient = c(72, 56, 54),
	outdoor = c(170, 122, 100),
	brightness = 2.0,
	shift = c(255, 170, 110),
	atmo = c(255, 190, 150),
	decay = c(230, 122, 90),
	density = 0.33,
	haze = 1.7,
	tint = c(255, 230, 212),
	exposure = 0.05,
	bloom = 0.8,
}
local DAY = {
	ambient = c(70, 62, 54),
	outdoor = c(160, 142, 122),
	brightness = 3.0,
	shift = c(255, 246, 228),
	atmo = c(236, 216, 186),
	decay = c(190, 150, 110),
	density = 0.3,
	haze = 1.4,
	tint = c(255, 249, 236),
	exposure = 0,
	bloom = 0.55,
}
local SUNSET = {
	ambient = c(84, 52, 46),
	outdoor = c(204, 120, 88),
	brightness = 2.2,
	shift = c(255, 138, 78),
	atmo = c(255, 160, 108),
	decay = c(222, 88, 58),
	density = 0.35,
	haze = 2.1,
	tint = c(255, 218, 192),
	exposure = 0.08,
	bloom = 0.95,
}
local KEYFRAMES = {
	{ 0, NIGHT },
	{ 4.8, NIGHT },
	{ 6.2, DAWN },
	{ 8.0, DAY },
	{ 16.4, DAY },
	{ 18.2, SUNSET },
	{ 19.6, NIGHT },
	{ 24, NIGHT },
}
local SANDSTORM = { atmo = c(210, 160, 100), decay = c(190, 130, 80), density = 0.62, haze = 3 }

local function lerpPreset(a, b, t)
	local out = {}
	for k, v in pairs(a) do
		local w = b[k]
		if typeof(v) == "Color3" then
			out[k] = v:Lerp(w, t)
		else
			out[k] = v + (w - v) * t
		end
	end
	return out
end

local function presetAt(clock: number)
	for i = 1, #KEYFRAMES - 1 do
		local a, b = KEYFRAMES[i], KEYFRAMES[i + 1]
		if clock >= a[1] and clock <= b[1] then
			local t = (clock - a[1]) / math.max(0.001, b[1] - a[1])
			t = t * t * (3 - 2 * t) -- smoothstep
			return lerpPreset(a[2], b[2], t)
		end
	end
	return DAY
end

function Graphics.isNight(): boolean
	local t = Lighting.ClockTime
	return t >= 18.6 or t < 5.6
end

-- Applies quality-dependent effects once
function Graphics.apply()
	local pref = Graphics.preference()
	local level = pref == "auto" and autoLevel() or pref
	if not Graphics.LEVELS[level] then
		level = "medium"
	end
	local changed = level ~= currentLevel
	currentLevel = level
	local cfg = Graphics.LEVELS[level]
	Lighting.GlobalShadows = cfg.shadows
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled = cfg.bloom
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = cfg.sunRays
	end
	local dof = Lighting:FindFirstChild("ClientDOF")
	if cfg.dof and not dof then
		dof = Instance.new("DepthOfFieldEffect")
		dof.Name = "ClientDOF"
		dof.FarIntensity = 0.12
		dof.FocusDistance = 260
		dof.InFocusRadius = 220
		dof.NearIntensity = 0
		dof.Parent = Lighting
	elseif dof then
		dof.Enabled = cfg.dof
	end
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		terrain.WaterReflectance = cfg.waterReflect
	end
	for _, emitter in ipairs(CollectionService:GetTagged("QualityParticle")) do
		local base = emitter:GetAttribute("BaseRate") or emitter.Rate
		emitter:SetAttribute("BaseRate", base)
		emitter.Rate = base * cfg.particleMult
	end
	if changed then
		Graphics.Changed:Fire(level)
	end
end

-- Time-of-day lighting -----------------------------------------------------------------
local function updateLighting()
	local cfg = Graphics.config()
	local p = presetAt(Lighting.ClockTime)
	local market = State.global.market
	if market and market.event and market.event.id == "sandstorm" then
		local storm = table.clone(p)
		for k, v in pairs(SANDSTORM) do
			storm[k] = v
		end
		p = lerpPreset(p, storm, 0.85)
	end
	Lighting.Ambient = p.ambient
	Lighting.OutdoorAmbient = p.outdoor
	Lighting.Brightness = p.brightness
	Lighting.ColorShift_Top = p.shift
	Lighting.ExposureCompensation = p.exposure
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = p.atmo
		atmosphere.Decay = p.decay
		atmosphere.Density = p.density * cfg.atmosphere
		atmosphere.Haze = p.haze
	end
	local grade = Lighting:FindFirstChild("Grade")
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.TintColor = p.tint
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity = p.bloom
	end
end

-- Night lights ------------------------------------------------------------------------------
local WINDOW_DAY = Color3.fromRGB(48, 58, 70)
local WINDOW_NIGHT = Color3.fromRGB(255, 214, 150)
local lastNight = nil
local lastLevel = nil

local function updateNightParts(night: boolean)
	local cfg = Graphics.config()
	for _, part in ipairs(CollectionService:GetTagged("WindowBand")) do
		local lit = night and (part:GetAttribute("Seed") or 0.5) < cfg.windowLights
		part.Material = lit and Enum.Material.Neon or Enum.Material.Glass
		part.Color = lit and WINDOW_NIGHT or WINDOW_DAY
		part.Transparency = lit and 0.15 or 0
	end
	for _, part in ipairs(CollectionService:GetTagged("NightGlow")) do
		part.Material = night and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
end

local function updateLights()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cfg = Graphics.config()
	local night = Graphics.isNight()
	if night ~= lastNight or currentLevel ~= lastLevel then
		lastNight = night
		lastLevel = currentLevel
		updateNightParts(night)
	end
	local camPos = camera.CFrame.Position
	-- street lights: nearest N within radius are real lights at night
	local candidates = {}
	for _, head in ipairs(CollectionService:GetTagged("StreetLight")) do
		local light = head:FindFirstChildOfClass("PointLight")
		if light then
			local dist = (head.Position - camPos).Magnitude
			if night and dist < cfg.lightRadius then
				table.insert(candidates, { light = light, dist = dist })
			else
				light.Enabled = false
			end
			head.Material = night and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end
	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)
	for i, entry in ipairs(candidates) do
		entry.light.Enabled = i <= cfg.maxLights
	end
	-- vehicle headlights
	for _, light in ipairs(CollectionService:GetTagged("Headlight")) do
		local part = light.Parent
		if part and part:IsA("BasePart") then
			light.Enabled = night and (part.Position - camPos).Magnitude < cfg.lightRadius
		end
	end
	-- particle culling by distance
	for _, emitter in ipairs(CollectionService:GetTagged("QualityParticle")) do
		local part = emitter.Parent
		if part and part:IsA("BasePart") then
			emitter.Enabled = (part.Position - camPos).Magnitude < cfg.effectDistance
		end
	end
end

function Graphics.init()
	Graphics.apply()
	-- parts that stream in later pick up the current day/night look
	for _, tag in ipairs({ "WindowBand", "NightGlow" }) do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function()
			lastNight = nil
		end)
	end
	CollectionService:GetInstanceAddedSignal("QualityParticle"):Connect(function(emitter)
		local base = emitter:GetAttribute("BaseRate") or emitter.Rate
		emitter:SetAttribute("BaseRate", base)
		emitter.Rate = base * Graphics.config().particleMult
	end)
	State.Changed:Connect(function()
		if not preferenceOverride then
			Graphics.apply()
		end
	end)
	task.spawn(function()
		while true do
			pcall(updateLighting)
			task.wait(0.25)
		end
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(updateLights)
			if not ok then
				warn("[Graphics]", err)
			end
			task.wait(0.5)
		end
	end)
	Players.LocalPlayer:SetAttribute("GraphicsLevel", currentLevel)
	Graphics.Changed:Connect(function(level)
		Players.LocalPlayer:SetAttribute("GraphicsLevel", level)
	end)
end

return Graphics
