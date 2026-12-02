--!strict
-- Lighting / post-processing, the day & night cycle, night lights and rain.
-- Clients read Workspace attributes "Night" and "Weather" for local effects.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EnvironmentService = {}

local DAY_MINUTES = 24 -- real minutes per in-game day
local rng = Random.new()

local atmosphere: Atmosphere
local colorCorrection: ColorCorrectionEffect
local bloom: BloomEffect

local function getOrCreate(className: string, name: string): any
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

local function setupLighting()
	Lighting.Brightness = 2.4
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GeographicLatitude = 32
	Lighting.ExposureCompensation = 0.1
	Lighting.ClockTime = 17.4 -- start at golden hour: sunset sky, lights switching on

	atmosphere = getOrCreate("Atmosphere", "CityAtmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.15
	atmosphere.Color = Color3.fromRGB(199, 196, 210)
	atmosphere.Decay = Color3.fromRGB(110, 112, 128)
	atmosphere.Glare = 0.25
	atmosphere.Haze = 1.4

	local sky = getOrCreate("Sky", "CitySky")
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9
	sky.StarCount = 4000
	sky.CelestialBodiesShown = true

	bloom = getOrCreate("BloomEffect", "CityBloom")
	bloom.Intensity = 0.8
	bloom.Size = 30
	bloom.Threshold = 1.25

	colorCorrection = getOrCreate("ColorCorrectionEffect", "CityGrade")
	colorCorrection.Brightness = 0.02
	colorCorrection.Contrast = 0.12
	colorCorrection.Saturation = 0.06
	colorCorrection.TintColor = Color3.fromRGB(255, 249, 240)

	local rays = getOrCreate("SunRaysEffect", "CitySunRays")
	rays.Intensity = 0.04
	rays.Spread = 0.6
end

local isNight: boolean? = nil
local raining = false

local function setNight(night: boolean)
	if isNight == night then
		return
	end
	isNight = night
	Workspace:SetAttribute("Night", night)
	for _, l in ipairs(CollectionService:GetTagged("NightLight")) do
		if l:IsA("Light") then
			l.Enabled = night
		end
	end
	for _, p in ipairs(CollectionService:GetTagged("NightWindow")) do
		if p:IsA("BasePart") then
			p.Transparency = if night then 0.05 else 1
		end
	end
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- 0 = full day, 1 = full night (smooth around dusk/dawn)
local function nightFactor(clock: number): number
	if clock >= 7 and clock <= 17 then
		return 0
	elseif clock >= 19.5 or clock <= 4.5 then
		return 1
	elseif clock > 17 then
		return (clock - 17) / 2.5
	end
	return 1 - (clock - 4.5) / 2.5
end

local lastGrade = -1
local function applyGrade(force: boolean?)
	local n = math.floor(nightFactor(Lighting.ClockTime) * 25 + 0.5) / 25
	local r = if raining then 1 else 0
	local key = n * 10 + r
	if key == lastGrade and not force then
		return -- nothing changed; avoid re-lighting every tick (big win on mobile)
	end
	lastGrade = key
	Lighting.OutdoorAmbient = Color3.fromRGB(lerp(128, 52, n), lerp(126, 58, n), lerp(132, 86, n))
	Lighting.Ambient = Color3.fromRGB(lerp(40, 22, n), lerp(40, 24, n), lerp(46, 36, n))
	atmosphere.Density = lerp(0.28, 0.36, n) + 0.12 * r
	atmosphere.Haze = lerp(1.3, 2.2, n) + 1.5 * r
	atmosphere.Color = Color3.fromRGB(lerp(199, 120, r), lerp(196, 124, r), lerp(210, 134, r)):Lerp(Color3.fromRGB(70, 80, 120), n * 0.6)
	colorCorrection.TintColor = Color3.fromRGB(lerp(255, 215, n), lerp(249, 225, n), lerp(240, 255, n))
	colorCorrection.Saturation = lerp(0.06, 0.12, n) - 0.12 * r
	bloom.Intensity = lerp(0.6, 1.1, n)
	Lighting.Brightness = lerp(2.4, 1.2, n) - 0.8 * r
end

function EnvironmentService:SetRain(on: boolean)
	raining = on
	Workspace:SetAttribute("Weather", if on then "rain" else "clear")
	applyGrade(true)
end

function EnvironmentService:IsNight(): boolean
	return isNight == true
end

local function setupTerrain()
	local terrain = Workspace.Terrain
	terrain.Decoration = true -- animated grass blades
	terrain.WaterColor = Color3.fromRGB(28, 86, 108)
	terrain.WaterReflectance = 0.7
	terrain.WaterTransparency = 0.35
	terrain.WaterWaveSize = 0.15
	terrain.WaterWaveSpeed = 8
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.65
	clouds.Color = Color3.fromRGB(255, 244, 236)
	clouds.Parent = terrain
	-- real grass terrain around the city (the city itself sits on parts)
	local y, h = -1.8, 4.4
	for _, r in ipairs({
		{ 0, -820, 2000, 360 }, -- north
		{ -820, 0, 360, 1284 }, -- west
		{ 820, 0, 360, 1284 }, -- east
	}) do
		terrain:FillBlock(CFrame.new(r[1], y, r[2]), Vector3.new(r[3], h, r[4]), Enum.Material.Grass)
	end
end

function EnvironmentService:Start()
	setupLighting()
	local okTerrain, terrErr = pcall(setupTerrain)
	if not okTerrain then
		warn("[Environment] terrain setup skipped: " .. tostring(terrErr))
	end
	Workspace:SetAttribute("Weather", "clear")
	setNight(false)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		Lighting.ClockTime = (Lighting.ClockTime + step * 24 / (DAY_MINUTES * 60)) % 24
		local c = Lighting.ClockTime
		setNight(c >= 17.6 or c < 6.4)
		applyGrade()
	end)

	-- weather loop: occasional rain showers
	task.spawn(function()
		while true do
			task.wait(rng:NextNumber(420, 840))
			if rng:NextNumber() < 0.45 then
				self:SetRain(true)
				task.wait(rng:NextNumber(150, 330))
				self:SetRain(false)
			end
		end
	end)
end

return EnvironmentService
